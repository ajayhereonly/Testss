-- Live GIF + MP3 library and teacher-managed reaction sounds.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('live-gifts', 'live-gifts', true, 15728640, ARRAY['image/gif', 'audio/mpeg'])
ON CONFLICT (id) DO UPDATE
SET public = true, file_size_limit = 15728640,
    allowed_mime_types = ARRAY['image/gif', 'audio/mpeg'];

CREATE TABLE IF NOT EXISTS public.live_gift_assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 80),
  emoji text NOT NULL DEFAULT '🎁',
  gif_path text NOT NULL,
  sound_path text,
  is_active boolean NOT NULL DEFAULT true,
  sort_order integer NOT NULL DEFAULT 0,
  created_by uuid NOT NULL REFERENCES auth.users(id),
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.live_gift_assets ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS live_gift_assets_students_read ON public.live_gift_assets;
CREATE POLICY live_gift_assets_students_read ON public.live_gift_assets
FOR SELECT TO authenticated USING (is_active = true OR created_by = auth.uid());
DROP POLICY IF EXISTS live_gift_assets_teachers_insert ON public.live_gift_assets;
CREATE POLICY live_gift_assets_teachers_insert ON public.live_gift_assets
FOR INSERT TO authenticated WITH CHECK (
  created_by = auth.uid() AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
);
DROP POLICY IF EXISTS live_gift_assets_teachers_update ON public.live_gift_assets;
CREATE POLICY live_gift_assets_teachers_update ON public.live_gift_assets
FOR UPDATE TO authenticated USING (
  created_by = auth.uid() AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
) WITH CHECK (
  created_by = auth.uid() AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
);
DROP POLICY IF EXISTS live_gift_assets_teachers_delete ON public.live_gift_assets;
CREATE POLICY live_gift_assets_teachers_delete ON public.live_gift_assets
FOR DELETE TO authenticated USING (
  created_by = auth.uid() AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
);

CREATE TABLE IF NOT EXISTS public.live_reaction_sounds (
  reaction_key text PRIMARY KEY CHECK (reaction_key IN (
    'clap', 'fire', 'cool', 'explosion', 'death_meme', 'loud_laughter', 'thumbs_up'
  )),
  sound_path text NOT NULL,
  updated_by uuid NOT NULL REFERENCES auth.users(id),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.live_reaction_sounds ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS live_reaction_sounds_students_read ON public.live_reaction_sounds;
CREATE POLICY live_reaction_sounds_students_read ON public.live_reaction_sounds
FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS live_reaction_sounds_teachers_manage ON public.live_reaction_sounds;
CREATE POLICY live_reaction_sounds_teachers_manage ON public.live_reaction_sounds
FOR ALL TO authenticated USING (
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
) WITH CHECK (
  updated_by = auth.uid() AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
);

DROP POLICY IF EXISTS live_gifts_public_read ON storage.objects;
CREATE POLICY live_gifts_public_read ON storage.objects
FOR SELECT TO authenticated USING (bucket_id = 'live-gifts');
DROP POLICY IF EXISTS live_gifts_teacher_insert ON storage.objects;
CREATE POLICY live_gifts_teacher_insert ON storage.objects
FOR INSERT TO authenticated WITH CHECK (
  bucket_id = 'live-gifts' AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
);
DROP POLICY IF EXISTS live_gifts_teacher_update ON storage.objects;
CREATE POLICY live_gifts_teacher_update ON storage.objects
FOR UPDATE TO authenticated USING (
  bucket_id = 'live-gifts' AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
) WITH CHECK (
  bucket_id = 'live-gifts' AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
);
DROP POLICY IF EXISTS live_gifts_teacher_delete ON storage.objects;
CREATE POLICY live_gifts_teacher_delete ON storage.objects
FOR DELETE TO authenticated USING (
  bucket_id = 'live-gifts' AND
  COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
);

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime')
     AND NOT EXISTS (
       SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime'
       AND schemaname = 'public' AND tablename = 'live_gift_assets'
     ) THEN
    EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.live_gift_assets';
  END IF;
END $$;

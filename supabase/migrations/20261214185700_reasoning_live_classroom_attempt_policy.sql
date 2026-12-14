-- Reasoning app: two-attempt practice papers, one-shot live tests,
-- per-test first-attempt/best-score leaderboards, and live classroom events.
-- Applied to Supabase project fvocbaawmqmypctdvbla on 2026-12-14.

ALTER TABLE public.academy_tests
  ADD COLUMN IF NOT EXISTS is_live boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS max_attempts smallint NOT NULL DEFAULT 2,
  ADD COLUMN IF NOT EXISTS reactions_enabled boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS gifts_enabled boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS chat_enabled boolean NOT NULL DEFAULT true;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_tests_max_attempts_check') THEN
    ALTER TABLE public.academy_tests
      ADD CONSTRAINT academy_tests_max_attempts_check CHECK (max_attempts BETWEEN 1 AND 2);
  END IF;
END $$;

UPDATE public.academy_tests
SET max_attempts = CASE WHEN is_live THEN 1 ELSE 2 END
WHERE max_attempts NOT IN (1, 2) OR (is_live AND max_attempts <> 1);

ALTER TABLE public.test_attempts
  ADD COLUMN IF NOT EXISTS attempt_number integer;

WITH ranked AS (
  SELECT id, row_number() OVER (
    PARTITION BY test_id, student_id ORDER BY started_at, created_at, id
  )::integer AS attempt_no
  FROM public.test_attempts
)
UPDATE public.test_attempts a
SET attempt_number = ranked.attempt_no
FROM ranked
WHERE a.id = ranked.id AND a.attempt_number IS NULL;

ALTER TABLE public.test_attempts
  ALTER COLUMN attempt_number SET DEFAULT 1,
  ALTER COLUMN attempt_number SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS test_attempts_test_student_attempt_number_uidx
  ON public.test_attempts(test_id, student_id, attempt_number);
CREATE INDEX IF NOT EXISTS test_attempts_test_submitted_score_idx
  ON public.test_attempts(test_id, submitted_at, score DESC)
  WHERE submitted_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.enforce_test_attempt_policy()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND (
    NEW.is_live IS DISTINCT FROM OLD.is_live OR
    NEW.max_attempts IS DISTINCT FROM OLD.max_attempts
  ) AND EXISTS (SELECT 1 FROM public.test_attempts a WHERE a.test_id = OLD.id) THEN
    RAISE EXCEPTION 'Test mode and attempt limit cannot change after a student has started the test';
  END IF;
  IF NEW.is_live THEN NEW.max_attempts := 1; ELSE NEW.max_attempts := 2; END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS academy_tests_attempt_policy_guard ON public.academy_tests;
CREATE TRIGGER academy_tests_attempt_policy_guard
BEFORE INSERT OR UPDATE OF is_live, max_attempts ON public.academy_tests
FOR EACH ROW EXECUTE FUNCTION public.enforce_test_attempt_policy();

CREATE OR REPLACE FUNCTION public.start_test_attempt(p_test_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_test public.academy_tests%ROWTYPE;
  v_attempt public.test_attempts%ROWTYPE;
  v_count integer;
  v_limit integer;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_test FROM public.academy_tests WHERE id = p_test_id FOR UPDATE;
  IF NOT FOUND OR v_test.status <> 'published' OR v_test.archived_at IS NOT NULL THEN
    RAISE EXCEPTION 'This test is not available';
  END IF;
  IF v_test.scheduled_at IS NOT NULL AND now() < v_test.scheduled_at THEN
    RAISE EXCEPTION 'This test has not started yet';
  END IF;
  IF v_test.is_live THEN
    IF v_test.scheduled_at IS NULL THEN RAISE EXCEPTION 'A live test must have a scheduled start time'; END IF;
    IF now() >= v_test.scheduled_at + make_interval(mins => v_test.duration_minutes) THEN
      RAISE EXCEPTION 'The live test window has ended';
    END IF;
  END IF;

  SELECT * INTO v_attempt
  FROM public.test_attempts
  WHERE test_id = p_test_id AND student_id = v_user AND submitted_at IS NULL
  ORDER BY started_at DESC LIMIT 1 FOR UPDATE;
  IF FOUND THEN RETURN to_jsonb(v_attempt) || jsonb_build_object('resumed', true); END IF;

  SELECT count(*)::integer INTO v_count
  FROM public.test_attempts WHERE test_id = p_test_id AND student_id = v_user;
  v_limit := CASE WHEN v_test.is_live THEN 1 ELSE 2 END;
  IF v_count >= v_limit THEN
    RAISE EXCEPTION 'Attempt limit reached. This test allows % attempt(s).', v_limit;
  END IF;

  INSERT INTO public.test_attempts (
    test_id, student_id, attempt_number, started_at, answers, marked_for_review
  ) VALUES (
    p_test_id, v_user, v_count + 1,
    CASE WHEN v_test.is_live THEN v_test.scheduled_at ELSE now() END,
    '{}'::jsonb, '[]'::jsonb
  ) RETURNING * INTO v_attempt;
  RETURN to_jsonb(v_attempt) || jsonb_build_object('resumed', false);
END;
$$;
REVOKE ALL ON FUNCTION public.start_test_attempt(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_test_attempt(uuid) TO authenticated;
DROP POLICY IF EXISTS "Students start attempts for published tests" ON public.test_attempts;

CREATE OR REPLACE FUNCTION public.get_test_leaderboards(p_test_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_is_teacher boolean;
  v_has_attempt boolean;
  v_first jsonb;
  v_best jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT (
    COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher'
    AND EXISTS (SELECT 1 FROM public.academy_tests t WHERE t.id = p_test_id AND t.created_by = v_user)
  ) INTO v_is_teacher;
  SELECT EXISTS (SELECT 1 FROM public.test_attempts a WHERE a.test_id = p_test_id AND a.student_id = v_user)
  INTO v_has_attempt;
  IF NOT coalesce(v_is_teacher, false) AND NOT v_has_attempt THEN
    RAISE EXCEPTION 'You must participate in this test to view its leaderboard';
  END IF;

  WITH attempts AS (
    SELECT a.student_id, a.attempt_number, a.score, a.correct_count, a.wrong_count,
           a.unanswered_count, a.submitted_at,
           COALESCE(NULLIF(split_part(btrim(p.full_name), ' ', 1), ''), 'Student') AS first_name
    FROM public.test_attempts a
    LEFT JOIN public."Students" p ON p.user_id = a.student_id
    WHERE a.test_id = p_test_id AND a.submitted_at IS NOT NULL
  ),
  first_ranked AS (
    SELECT rank() OVER (ORDER BY score DESC, correct_count DESC, submitted_at ASC) AS rank,
           first_name, score, correct_count, wrong_count, unanswered_count, attempt_number, submitted_at
    FROM attempts WHERE attempt_number = 1
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'rank', rank, 'first_name', first_name, 'score', score,
    'correct_count', correct_count, 'wrong_count', wrong_count,
    'unanswered_count', unanswered_count, 'attempt_number', attempt_number,
    'submitted_at', submitted_at
  ) ORDER BY rank, first_name), '[]'::jsonb)
  INTO v_first FROM first_ranked;

  WITH attempts AS (
    SELECT a.student_id, a.attempt_number, a.score, a.correct_count, a.wrong_count,
           a.unanswered_count, a.submitted_at,
           COALESCE(NULLIF(split_part(btrim(p.full_name), ' ', 1), ''), 'Student') AS first_name
    FROM public.test_attempts a
    LEFT JOIN public."Students" p ON p.user_id = a.student_id
    WHERE a.test_id = p_test_id AND a.submitted_at IS NOT NULL
  ),
  best_per_student AS (
    SELECT DISTINCT ON (student_id) *
    FROM attempts
    ORDER BY student_id, score DESC, correct_count DESC, submitted_at ASC, attempt_number ASC
  ),
  best_ranked AS (
    SELECT rank() OVER (ORDER BY score DESC, correct_count DESC, submitted_at ASC) AS rank,
           first_name, score, correct_count, wrong_count, unanswered_count, attempt_number, submitted_at
    FROM best_per_student
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'rank', rank, 'first_name', first_name, 'score', score,
    'correct_count', correct_count, 'wrong_count', wrong_count,
    'unanswered_count', unanswered_count, 'attempt_number', attempt_number,
    'submitted_at', submitted_at
  ) ORDER BY rank, first_name), '[]'::jsonb)
  INTO v_best FROM best_ranked;

  RETURN jsonb_build_object('first_attempt', v_first, 'best_attempt', v_best);
END;
$$;
REVOKE ALL ON FUNCTION public.get_test_leaderboards(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_test_leaderboards(uuid) TO authenticated;

CREATE TABLE IF NOT EXISTS public.live_test_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  test_id uuid NOT NULL REFERENCES public.academy_tests(id) ON DELETE CASCADE,
  question_id uuid REFERENCES public.test_questions(id) ON DELETE SET NULL,
  student_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_first_name text NOT NULL DEFAULT 'Student',
  event_type text NOT NULL CHECK (event_type IN ('reaction', 'gift', 'chat')),
  event_key text,
  message text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT live_test_events_payload_check CHECK (
    (event_type = 'chat' AND message IS NOT NULL AND length(btrim(message)) BETWEEN 1 AND 240)
    OR
    (event_type IN ('reaction', 'gift') AND event_key IS NOT NULL AND length(btrim(event_key)) BETWEEN 1 AND 80)
  )
);
CREATE INDEX IF NOT EXISTS live_test_events_test_question_created_idx
  ON public.live_test_events(test_id, question_id, created_at DESC);
CREATE INDEX IF NOT EXISTS live_test_events_student_created_idx
  ON public.live_test_events(student_id, created_at DESC);
ALTER TABLE public.live_test_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS live_test_events_participants_read ON public.live_test_events;
CREATE POLICY live_test_events_participants_read
ON public.live_test_events FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.test_attempts a
          WHERE a.test_id = live_test_events.test_id AND a.student_id = auth.uid())
  OR EXISTS (SELECT 1 FROM public.academy_tests t
             WHERE t.id = live_test_events.test_id AND t.created_by = auth.uid()
             AND COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'app_role', '') = 'teacher')
);

DROP POLICY IF EXISTS live_test_events_student_send ON public.live_test_events;
CREATE POLICY live_test_events_student_send
ON public.live_test_events FOR INSERT TO authenticated
WITH CHECK (
  student_id = auth.uid()
  AND EXISTS (
    SELECT 1 FROM public.test_attempts a
    JOIN public.academy_tests t ON t.id = a.test_id
    WHERE a.test_id = live_test_events.test_id
      AND a.student_id = auth.uid()
      AND a.submitted_at IS NULL
      AND t.status = 'published'
      AND t.is_live = true
      AND (t.scheduled_at IS NULL OR t.scheduled_at <= now())
      AND (t.scheduled_at IS NULL OR now() < t.scheduled_at + make_interval(mins => t.duration_minutes))
  )
);

CREATE OR REPLACE FUNCTION public.prepare_live_test_event()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_name text;
  v_test public.academy_tests%ROWTYPE;
  v_count integer;
BEGIN
  SELECT * INTO v_test FROM public.academy_tests WHERE id = NEW.test_id;
  IF NOT FOUND OR NOT v_test.is_live THEN RAISE EXCEPTION 'Live events are only available inside a live test'; END IF;
  IF NEW.event_type = 'reaction' AND NOT v_test.reactions_enabled THEN RAISE EXCEPTION 'Reactions are disabled for this test'; END IF;
  IF NEW.event_type = 'gift' AND NOT v_test.gifts_enabled THEN RAISE EXCEPTION 'Gifts are disabled for this test'; END IF;
  IF NEW.event_type = 'chat' AND NOT v_test.chat_enabled THEN RAISE EXCEPTION 'Chat is disabled for this test'; END IF;
  NEW.created_at := now();
  SELECT COALESCE(NULLIF(split_part(btrim(full_name), ' ', 1), ''), 'Student')
  INTO v_name FROM public."Students" WHERE user_id = NEW.student_id;
  NEW.sender_first_name := COALESCE(v_name, 'Student');
  IF NEW.event_type = 'chat' THEN
    SELECT count(*)::integer INTO v_count
    FROM public.live_test_events e
    WHERE e.test_id = NEW.test_id AND e.student_id = NEW.student_id
      AND e.event_type = 'chat' AND e.created_at >= now() - interval '1 minute';
    IF v_count >= 50 THEN RAISE EXCEPTION 'Chat limit reached: maximum 50 messages per minute'; END IF;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS live_test_events_prepare ON public.live_test_events;
CREATE TRIGGER live_test_events_prepare
BEFORE INSERT ON public.live_test_events
FOR EACH ROW EXECUTE FUNCTION public.prepare_live_test_event();

ALTER TABLE public.test_attempts REPLICA IDENTITY FULL;
ALTER TABLE public.live_test_events REPLICA IDENTITY FULL;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'test_attempts') THEN
      EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.test_attempts';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'live_test_events') THEN
      EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.live_test_events';
    END IF;
  END IF;
END $$;

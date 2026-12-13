-- Send Android push notifications when academy announcements are published.
CREATE OR REPLACE FUNCTION public.notify_android_announcement_published()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  internal_token text;
  should_send boolean := false;
BEGIN
  IF TG_OP = 'INSERT' THEN
    should_send := NEW.status = 'published';
  ELSE
    should_send := NEW.status = 'published' AND OLD.status IS DISTINCT FROM NEW.status;
  END IF;

  IF should_send THEN
    SELECT ds.decrypted_secret
      INTO internal_token
    FROM vault.decrypted_secrets ds
    WHERE ds.name = 'trishakti_android_push_trigger_secret'
    LIMIT 1;

    IF internal_token IS NOT NULL THEN
      PERFORM net.http_post(
        url := 'https://fvocbaawmqmypctdvbla.supabase.co/functions/v1/send-android-announcement-push',
        body := jsonb_build_object('announcement_id', NEW.id::text),
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'apikey', 'sb_publishable_MdiOyZeAycYQnDN7lk903w_3d5xNkt2',
          'x-internal-notify-secret', internal_token
        ),
        timeout_milliseconds := 10000
      );
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_android_announcement_published() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS academy_announcements_android_push_published ON public.academy_announcements;
CREATE TRIGGER academy_announcements_android_push_published
AFTER INSERT OR UPDATE OF status ON public.academy_announcements
FOR EACH ROW
EXECUTE FUNCTION public.notify_android_announcement_published();

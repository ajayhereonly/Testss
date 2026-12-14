-- Allow existing live-test attempts to resume after the shared deadline.
-- New attempts remain blocked once the live window ends.
CREATE OR REPLACE FUNCTION public.start_test_attempt(p_test_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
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
  IF v_test.is_live AND v_test.scheduled_at IS NULL THEN
    RAISE EXCEPTION 'A live test must have a scheduled start time';
  END IF;

  SELECT * INTO v_attempt
  FROM public.test_attempts
  WHERE test_id = p_test_id AND student_id = v_user AND submitted_at IS NULL
  ORDER BY started_at DESC LIMIT 1 FOR UPDATE;
  IF FOUND THEN RETURN to_jsonb(v_attempt) || jsonb_build_object('resumed', true); END IF;

  IF v_test.is_live AND now() >= v_test.scheduled_at + make_interval(mins => v_test.duration_minutes) THEN
    RAISE EXCEPTION 'The live test window has ended';
  END IF;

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

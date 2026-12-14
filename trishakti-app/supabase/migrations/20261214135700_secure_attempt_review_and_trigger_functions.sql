-- Restrict answer-sheet review to the test owner (teacher) or the student whose attempt is requested.
CREATE OR REPLACE FUNCTION public.get_test_attempt_review(
  p_test_id uuid,
  p_student_id uuid,
  p_attempt_number integer
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_test public.academy_tests%ROWTYPE;
  v_attempt public.test_attempts%ROWTYPE;
  v_is_teacher boolean;
  v_has_submitted boolean;
  v_first_name text;
  v_questions jsonb;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_test
  FROM public.academy_tests
  WHERE id = p_test_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Test not found';
  END IF;

  SELECT (
    COALESCE(
      auth.jwt() -> 'app_metadata' ->> 'role',
      auth.jwt() -> 'app_metadata' ->> 'app_role',
      ''
    ) = 'teacher'
    AND v_test.created_by = v_user
  ) INTO v_is_teacher;

  SELECT EXISTS (
    SELECT 1
    FROM public.test_attempts a
    WHERE a.test_id = p_test_id
      AND a.student_id = v_user
      AND a.submitted_at IS NOT NULL
  ) INTO v_has_submitted;

  IF NOT coalesce(v_is_teacher, false) THEN
    IF NOT v_has_submitted THEN
      RAISE EXCEPTION 'Submit your test before viewing answer sheets';
    END IF;

    IF p_student_id IS DISTINCT FROM v_user THEN
      RAISE EXCEPTION 'Students may only view their own answer sheets';
    END IF;
  END IF;

  IF v_test.is_live
     AND NOT coalesce(v_is_teacher, false)
     AND v_test.scheduled_at IS NOT NULL
     AND now() < v_test.scheduled_at + make_interval(mins => v_test.duration_minutes) THEN
    RAISE EXCEPTION 'Live answer sheets are available after the scheduled test window ends';
  END IF;

  SELECT * INTO v_attempt
  FROM public.test_attempts a
  WHERE a.test_id = p_test_id
    AND a.student_id = p_student_id
    AND a.attempt_number = p_attempt_number
    AND a.submitted_at IS NOT NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Submitted attempt not found';
  END IF;

  SELECT COALESCE(NULLIF(split_part(btrim(p.full_name), ' ', 1), ''), 'Student')
  INTO v_first_name
  FROM public."Students" p
  WHERE p.user_id = p_student_id;

  v_first_name := COALESCE(v_first_name, 'Student');

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'question_number', q.question_number,
        'prompt', q.prompt,
        'options', q.options,
        'selected_option', NULLIF(v_attempt.answers ->> q.id::text, '')::integer,
        'correct_option', k.correct_option,
        'status', CASE
          WHEN NULLIF(v_attempt.answers ->> q.id::text, '') IS NULL THEN 'unanswered'
          WHEN k.correct_option IS NULL THEN 'unverified'
          WHEN (v_attempt.answers ->> q.id::text)::integer = k.correct_option THEN 'correct'
          ELSE 'wrong'
        END,
        'explanation', COALESCE(k.explanation, '')
      )
      ORDER BY q.question_number
    ),
    '[]'::jsonb
  )
  INTO v_questions
  FROM public.test_questions q
  LEFT JOIN public.test_answer_keys k ON k.question_id = q.id
  WHERE q.test_id = p_test_id;

  RETURN jsonb_build_object(
    'student_first_name', v_first_name,
    'attempt_number', v_attempt.attempt_number,
    'score', v_attempt.score,
    'correct_count', v_attempt.correct_count,
    'wrong_count', v_attempt.wrong_count,
    'unanswered_count', v_attempt.unanswered_count,
    'submitted_at', v_attempt.submitted_at,
    'questions', v_questions
  );
END;
$function$;

-- Trigger functions are invoked by their table triggers; they do not need to be callable as REST RPCs.
REVOKE ALL ON FUNCTION public.enforce_test_attempt_policy() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prepare_live_test_event() FROM PUBLIC, anon, authenticated;

-- Answer-sheet RPC remains available to signed-in students and teachers only.
REVOKE ALL ON FUNCTION public.get_test_attempt_review(uuid, uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_test_attempt_review(uuid, uuid, integer) TO authenticated;

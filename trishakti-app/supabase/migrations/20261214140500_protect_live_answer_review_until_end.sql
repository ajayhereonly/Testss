CREATE OR REPLACE FUNCTION public.get_attempt_review(p_attempt_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_test public.academy_tests%ROWTYPE;
  v_review jsonb;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.test_attempts a
    WHERE a.id = p_attempt_id
      AND a.student_id = v_user
      AND a.submitted_at IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'Submitted attempt not found or access denied';
  END IF;

  SELECT t.* INTO v_test
  FROM public.academy_tests t
  JOIN public.test_attempts a ON a.test_id = t.id
  WHERE a.id = p_attempt_id
    AND a.student_id = v_user
    AND a.submitted_at IS NOT NULL;

  IF v_test.is_live
     AND v_test.scheduled_at IS NOT NULL
     AND now() < v_test.scheduled_at + make_interval(mins => v_test.duration_minutes) THEN
    RAISE EXCEPTION 'Live answer sheets are available after the scheduled test window ends';
  END IF;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'question_number', q.question_number,
        'prompt', q.prompt,
        'options', q.options,
        'image_url', q.image_url,
        'selected_option',
          CASE
            WHEN a.answers ? q.id::text
              AND (a.answers ->> q.id::text) ~ '^[0-3]$'
            THEN (a.answers ->> q.id::text)::integer
            ELSE NULL
          END,
        'correct_option', k.correct_option,
        'explanation', k.explanation,
        'is_correct',
          CASE
            WHEN a.answers ? q.id::text
              AND (a.answers ->> q.id::text) ~ '^[0-3]$'
            THEN (a.answers ->> q.id::text)::integer = k.correct_option
            ELSE false
          END
      )
      ORDER BY q.question_number
    ),
    '[]'::jsonb
  )
  INTO v_review
  FROM public.test_attempts a
  JOIN public.test_questions q ON q.test_id = a.test_id
  JOIN public.test_answer_keys k ON k.question_id = q.id
  WHERE a.id = p_attempt_id
    AND a.student_id = v_user
    AND a.submitted_at IS NOT NULL;

  RETURN v_review;
END;
$function$;

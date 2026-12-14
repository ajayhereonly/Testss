-- Show upcoming published tests in the student catalogue, without exposing questions before their start time.
DROP POLICY IF EXISTS "Students read published tests" ON public.academy_tests;
CREATE POLICY "Students read published tests"
ON public.academy_tests
FOR SELECT TO authenticated
USING (status = 'published' AND archived_at IS NULL);

DROP POLICY IF EXISTS "Students read published test questions" ON public.test_questions;
CREATE POLICY "Students read published test questions"
ON public.test_questions
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.academy_tests t
    WHERE t.id = test_questions.test_id
      AND t.status = 'published'
      AND t.archived_at IS NULL
      AND (t.scheduled_at IS NULL OR t.scheduled_at <= now())
  )
);

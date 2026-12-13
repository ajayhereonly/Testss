-- Trishakti Academy student leaderboard, batch membership policy fix, indexes and policy tuning.

DROP POLICY IF EXISTS academy_batches_student_read ON public.academy_batches;
CREATE POLICY academy_batches_student_read
ON public.academy_batches
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.academy_batch_students bs
    WHERE bs.batch_id = academy_batches.id
      AND bs.student_id = (SELECT auth.uid())
  )
);

CREATE OR REPLACE FUNCTION public.get_student_leaderboard(p_limit integer DEFAULT 20)
RETURNS TABLE (
  rank bigint,
  display_name text,
  avg_score numeric,
  completed_tests bigint,
  accuracy_percent numeric
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH student_stats AS (
    SELECT
      a.student_id,
      AVG(a.score)::numeric(12,2) AS average_score,
      COUNT(*)::bigint AS attempts,
      SUM(COALESCE(a.correct_count, 0))::bigint AS correct_total,
      SUM(COALESCE(a.wrong_count, 0))::bigint AS wrong_total
    FROM public.test_attempts a
    WHERE a.submitted_at IS NOT NULL
    GROUP BY a.student_id
  ),
  ranked AS (
    SELECT
      s.student_id,
      COALESCE(NULLIF(SPLIT_PART(BTRIM(p.full_name), ' ', 1), ''), 'Student') AS first_name,
      s.average_score,
      s.attempts,
      CASE
        WHEN s.correct_total + s.wrong_total = 0 THEN 0::numeric
        ELSE ROUND(
          (s.correct_total::numeric * 100) /
          (s.correct_total + s.wrong_total)::numeric,
          1
        )
      END AS accuracy
    FROM student_stats s
    LEFT JOIN public."Students" p ON p.user_id = s.student_id
  )
  SELECT
    ROW_NUMBER() OVER (
      ORDER BY r.average_score DESC, r.accuracy DESC, r.attempts DESC, r.student_id
    )::bigint,
    r.first_name,
    r.average_score,
    r.attempts,
    r.accuracy
  FROM ranked r
  ORDER BY r.average_score DESC, r.accuracy DESC, r.attempts DESC, r.student_id
  LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 20), 100));
$function$;

REVOKE ALL ON FUNCTION public.get_student_leaderboard(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_student_leaderboard(integer) TO authenticated;

DO $indexes$
DECLARE
  fk RECORD;
  index_name text;
BEGIN
  FOR fk IN
    SELECT
      c.conrelid,
      c.conname,
      c.conkey,
      string_agg(format('%I', a.attname), ', ' ORDER BY keys.ordinality) AS columns_sql,
      string_agg(a.attname, '_' ORDER BY keys.ordinality) AS columns_name
    FROM pg_constraint c
    CROSS JOIN LATERAL unnest(c.conkey) WITH ORDINALITY AS keys(attnum, ordinality)
    JOIN pg_attribute a
      ON a.attrelid = c.conrelid
     AND a.attnum = keys.attnum
    WHERE c.contype = 'f'
      AND c.connamespace = 'public'::regnamespace
    GROUP BY c.conrelid, c.conname, c.conkey
    HAVING NOT EXISTS (
      SELECT 1
      FROM pg_index i
      WHERE i.indrelid = c.conrelid
        AND i.indisvalid
        AND (
          SELECT array_agg(k::smallint ORDER BY ord)
          FROM unnest(i.indkey::smallint[]) WITH ORDINALITY AS idx(k, ord)
          WHERE ord <= cardinality(c.conkey)
        ) = c.conkey
    )
  LOOP
    index_name := left(
      'idx_fk_' || replace(fk.conrelid::regclass::text, '.', '_') || '_' || fk.columns_name,
      62
    );
    EXECUTE format('CREATE INDEX IF NOT EXISTS %I ON %s (%s)',
      index_name, fk.conrelid::regclass, fk.columns_sql);
  END LOOP;
END;
$indexes$;

DO $policies$
DECLARE
  policy_row RECORD;
  new_qual text;
  new_check text;
  statement text;
BEGIN
  FOR policy_row IN
    SELECT schemaname, tablename, policyname, qual, with_check
    FROM pg_policies
    WHERE schemaname = 'public'
  LOOP
    new_qual := policy_row.qual;
    new_check := policy_row.with_check;

    IF new_qual IS NOT NULL THEN
      new_qual := replace(new_qual, 'auth.uid()', '(select auth.uid())');
      new_qual := replace(new_qual, 'auth.jwt()', '(select auth.jwt())');
    END IF;
    IF new_check IS NOT NULL THEN
      new_check := replace(new_check, 'auth.uid()', '(select auth.uid())');
      new_check := replace(new_check, 'auth.jwt()', '(select auth.jwt())');
    END IF;

    IF new_qual IS DISTINCT FROM policy_row.qual
       OR new_check IS DISTINCT FROM policy_row.with_check THEN
      statement := format('ALTER POLICY %I ON %I.%I',
        policy_row.policyname, policy_row.schemaname, policy_row.tablename);
      IF new_qual IS NOT NULL THEN
        statement := statement || format(' USING (%s)', new_qual);
      END IF;
      IF new_check IS NOT NULL THEN
        statement := statement || format(' WITH CHECK (%s)', new_check);
      END IF;
      EXECUTE statement;
    END IF;
  END LOOP;
END;
$policies$;

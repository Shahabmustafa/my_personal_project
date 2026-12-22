-- admin_dashboard_charts: p_counter_id (optional). Counter par assign manager ke
-- dashboard graphs sirf us counter ka data dikhayen (invoices, returns,
-- exchanges, cash in/out, claims). NULL => pehle jaisa (poori branch / sab).
-- Counter khali document branch ke default counter ka maana jata hai.
-- Live function ki definition ko patch karta hai, is liye pehle ki saari
-- tabdeeliyan (soft delete wagairah) barqarar rehti hain.
-- branch_counters_migration.sql ke BAAD chalayein.
DO $mig$
DECLARE
  v text;
  r record;
  pairs text[][] := ARRAY[
    ARRAY['p_to date DEFAULT NULL::date)',
          'p_to date DEFAULT NULL::date, p_counter_id uuid DEFAULT NULL::uuid)'],
    ARRAY['(p_branch_id IS NULL OR si.branch_id = p_branch_id)',
          '(p_branch_id IS NULL OR si.branch_id = p_branch_id) AND (p_counter_id IS NULL OR COALESCE(si.counter_id, public.default_counter_id(si.branch_id)) = p_counter_id)'],
    ARRAY['(p_branch_id IS NULL OR sr.branch_id = p_branch_id)',
          '(p_branch_id IS NULL OR sr.branch_id = p_branch_id) AND (p_counter_id IS NULL OR COALESCE(sr.counter_id, public.default_counter_id(sr.branch_id)) = p_counter_id)'],
    ARRAY['(p_branch_id IS NULL OR se.branch_id = p_branch_id)',
          '(p_branch_id IS NULL OR se.branch_id = p_branch_id) AND (p_counter_id IS NULL OR COALESCE(se.counter_id, public.default_counter_id(se.branch_id)) = p_counter_id)'],
    ARRAY['(p_branch_id IS NULL OR c.branch_id = p_branch_id)',
          '(p_branch_id IS NULL OR c.branch_id = p_branch_id) AND (p_counter_id IS NULL OR EXISTS (SELECT 1 FROM public.sale_invoices ci WHERE ci.id = c.sale_invoice_id AND COALESCE(ci.counter_id, public.default_counter_id(ci.branch_id)) = p_counter_id))'],
    ARRAY['(p_branch_id IS NULL OR p.branch_id = p_branch_id)',
          '(p_branch_id IS NULL OR p.branch_id = p_branch_id) AND (p_counter_id IS NULL OR COALESCE(p.counter_id, public.default_counter_id(p.branch_id)) = p_counter_id)'],
    ARRAY['(p_branch_id IS NULL OR x.branch_id = p_branch_id)',
          '(p_branch_id IS NULL OR x.branch_id = p_branch_id) AND (p_counter_id IS NULL OR EXISTS (SELECT 1 FROM public.branch_cash_counter xc WHERE xc.id = x.branch_cash_counter_id AND xc.counter_id = p_counter_id))']
  ];
  i int;
BEGIN
  -- Already patched? (idempotent)
  IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'admin_dashboard_charts'
             AND pronamespace = 'public'::regnamespace
             AND pg_get_function_identity_arguments(oid) LIKE '%p_counter_id%') THEN
    RETURN;
  END IF;

  v := pg_get_functiondef('public.admin_dashboard_charts(uuid,integer,date,date)'::regprocedure);
  FOR i IN 1 .. array_length(pairs, 1) LOOP
    IF (length(v) - length(replace(v, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 THEN
      RAISE EXCEPTION 'admin_dashboard_charts patch: pattern % not found exactly once', pairs[i][1];
    END IF;
    v := replace(v, pairs[i][1], pairs[i][2]);
  END LOOP;

  DROP FUNCTION public.admin_dashboard_charts(uuid, integer, date, date);
  EXECUTE v;
  GRANT EXECUTE ON FUNCTION public.admin_dashboard_charts(uuid, integer, date, date, uuid) TO authenticated;
END
$mig$;

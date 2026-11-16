-- Sale Summary: type filter (All / Sale / Return / Exchange).
--   p_type null = teeno; 'sale' | 'return' | 'exchange' = sirf wahi table.
--   Purana 5-arg version DROP karna zaroori hai warna defaults ki wajah se
--   PostgREST "could not choose best candidate function" deta hai.
--   Supabase SQL editor mein ek baar run karein.

DROP FUNCTION IF EXISTS public.sale_summary_page(timestamptz, timestamptz, uuid, int, int);

CREATE OR REPLACE FUNCTION public.sale_summary_page(
  p_start  timestamptz DEFAULT NULL,
  p_end    timestamptz DEFAULT NULL,
  p_branch uuid        DEFAULT NULL,
  p_limit  int         DEFAULT 20,
  p_offset int         DEFAULT 0,
  p_type   text        DEFAULT NULL
) RETURNS json
LANGUAGE sql STABLE
SET search_path = public
AS $$
  SELECT COALESCE(json_agg(t ORDER BY t.created_at DESC, t.id), '[]'::json)
  FROM (
    SELECT u.type, u.id, u.number, u.created_at, u.amount,
           b.branch_name, c.name AS customer_name
    FROM (
      (SELECT 'sale'::text AS type, i.id, i.invoice_number AS number, i.created_at,
              i.total_amount AS amount, i.branch_id, i.customer_id
       FROM sale_invoices i
       WHERE (p_start IS NULL OR i.created_at >= p_start)
         AND (p_end IS NULL OR i.created_at < p_end)
         AND (p_branch IS NULL OR i.branch_id = p_branch)
         AND (p_type IS NULL OR p_type = 'sale')
       ORDER BY i.created_at DESC, i.id LIMIT p_offset + p_limit)
      UNION ALL
      (SELECT 'return'::text, r.id, r.return_number, r.created_at,
              -r.total_amount, r.branch_id, r.customer_id
       FROM sale_returns r
       WHERE (p_start IS NULL OR r.created_at >= p_start)
         AND (p_end IS NULL OR r.created_at < p_end)
         AND (p_branch IS NULL OR r.branch_id = p_branch)
         AND (p_type IS NULL OR p_type = 'return')
       ORDER BY r.created_at DESC, r.id LIMIT p_offset + p_limit)
      UNION ALL
      (SELECT 'exchange'::text, x.id, x.exchange_number, x.created_at,
              x.difference_amount, x.branch_id, x.customer_id
       FROM sale_exchanges x
       WHERE (p_start IS NULL OR x.created_at >= p_start)
         AND (p_end IS NULL OR x.created_at < p_end)
         AND (p_branch IS NULL OR x.branch_id = p_branch)
         AND (p_type IS NULL OR p_type = 'exchange')
       ORDER BY x.created_at DESC, x.id LIMIT p_offset + p_limit)
    ) u
    LEFT JOIN branches  b ON b.id = u.branch_id
    LEFT JOIN customers c ON c.id = u.customer_id
    ORDER BY u.created_at DESC, u.id
    LIMIT p_limit OFFSET p_offset
  ) t;
$$;

GRANT EXECUTE ON FUNCTION public.sale_summary_totals(timestamptz, timestamptz, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sale_summary_page(timestamptz, timestamptz, uuid, int, int, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

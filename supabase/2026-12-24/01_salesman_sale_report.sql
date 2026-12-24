-- Salesman-wise sale report (admin: saari branches, branch: apni branch).
-- Har salesman (employee_salary) ka: invoices, pairs, sale, return,
-- exchange difference aur net. salesman_id employee_salary ki id hai.
CREATE OR REPLACE FUNCTION public.salesman_sale_report(
  p_start  timestamptz DEFAULT NULL,
  p_end    timestamptz DEFAULT NULL,
  p_branch uuid        DEFAULT NULL
) RETURNS TABLE (
  salesman_id uuid, salesman_name text, branch_id uuid, branch_name text,
  invoices int, pairs bigint, sale_amount numeric,
  return_count int, return_amount numeric, exchange_amount numeric,
  net_amount numeric)
LANGUAGE sql STABLE
SET search_path TO 'public'
AS $$
  WITH inv AS (
    SELECT i.salesman_id, i.branch_id, count(*)::int AS invoices,
           sum(i.total_amount) AS sale_amount,
           COALESCE(sum((SELECT sum(it.quantity) FROM sale_invoice_items it
                         WHERE it.sale_invoice_id = i.id)), 0) AS pairs
    FROM sale_invoices i
    WHERE (p_start IS NULL OR i.created_at >= p_start)
      AND (p_end IS NULL OR i.created_at < p_end)
      AND (p_branch IS NULL OR i.branch_id = p_branch)
    GROUP BY i.salesman_id, i.branch_id
  ), ret AS (
    SELECT r.salesman_id, r.branch_id, count(*)::int AS cnt,
           sum(r.total_amount) AS amount
    FROM sale_returns r
    WHERE (p_start IS NULL OR r.created_at >= p_start)
      AND (p_end IS NULL OR r.created_at < p_end)
      AND (p_branch IS NULL OR r.branch_id = p_branch)
    GROUP BY r.salesman_id, r.branch_id
  ), exc AS (
    SELECT x.salesman_id, x.branch_id, sum(x.difference_amount) AS amount
    FROM sale_exchanges x
    WHERE (p_start IS NULL OR x.created_at >= p_start)
      AND (p_end IS NULL OR x.created_at < p_end)
      AND (p_branch IS NULL OR x.branch_id = p_branch)
    GROUP BY x.salesman_id, x.branch_id
  ), keys AS (
    SELECT salesman_id, branch_id FROM inv
    UNION SELECT salesman_id, branch_id FROM ret
    UNION SELECT salesman_id, branch_id FROM exc
  )
  SELECT k.salesman_id, COALESCE(u.username, 'No salesman'), k.branch_id,
         b.branch_name,
         COALESCE(inv.invoices, 0), COALESCE(inv.pairs, 0)::bigint,
         COALESCE(inv.sale_amount, 0),
         COALESCE(ret.cnt, 0), COALESCE(ret.amount, 0),
         COALESCE(exc.amount, 0),
         COALESCE(inv.sale_amount, 0) - COALESCE(ret.amount, 0)
           + COALESCE(exc.amount, 0)
  FROM keys k
  LEFT JOIN inv ON inv.salesman_id IS NOT DISTINCT FROM k.salesman_id AND inv.branch_id = k.branch_id
  LEFT JOIN ret ON ret.salesman_id IS NOT DISTINCT FROM k.salesman_id AND ret.branch_id = k.branch_id
  LEFT JOIN exc ON exc.salesman_id IS NOT DISTINCT FROM k.salesman_id AND exc.branch_id = k.branch_id
  LEFT JOIN employee_salary es ON es.id = k.salesman_id
  LEFT JOIN users u ON u.id = es.user_id
  LEFT JOIN branches b ON b.id = k.branch_id
  ORDER BY 11 DESC, 2;
$$;
GRANT EXECUTE ON FUNCTION public.salesman_sale_report(timestamptz, timestamptz, uuid) TO authenticated;
NOTIFY pgrst, 'reload schema';

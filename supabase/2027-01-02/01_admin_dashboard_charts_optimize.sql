-- admin_dashboard_charts — faster, same JSON output.
--
-- NOT applied to production. DO NOT APPLY TO PRODUCTION YET.
--
-- Production check (2027-01-02): the old function takes ~9.5 s there
-- (30 days, all branches, 50k invoices) which explains the statement
-- timeouts. An atomic swap attempt on production compared old vs new output
-- and found a MISMATCH for "today, all branches", so it rolled back and
-- nothing changed. The cause is not found yet (Testing data is too small to
-- show it). Find the difference with read-only queries first, fix this file,
-- and only then apply it.
--
-- On Testing only (2027-01-02, 48 invoices): function created under a temporary name,
-- compared with the old one, then dropped:
--  * identical jsonb output for 7 parameter sets (all branches / one branch /
--    counter-scoped, weekly / monthly / today, 2020-2030 and calendar 2026);
--  * timing with ~19k synthetic invoices (rolled back afterwards):
--      today, all branches : 89 ms -> 10 ms
--      30 days, one branch : 95 ms -> 22 ms
--      30 days, all branches: 409 ms -> 293 ms
--    Testing is tiny compared to production, so the gap there should be
--    larger (old version scans whole tables). Re-run EXPLAIN (ANALYZE, BUFFERS)
--    on production-sized data before relying on these numbers.
--
-- Why the old version timed out (statement timeout, HTTP 500):
--  1. Every filter was `(created_at AT TIME ZONE 'Asia/Karachi')::date
--     BETWEEN s AND e`. Wrapping the column in an expression makes the existing
--     indexes (branch_id, created_at) unusable -> full scan of sale_invoices,
--     sale_returns, sale_exchanges, sale_claims, payments, expenses.
--  2. `daily` ran ~14 correlated sub-selects PER DAY (each re-scanning a CTE);
--     `branch_wise` ran 5 per branch; `hourly` 24 more.
--
-- What changed (no business rule changed):
--  * The date range is converted ONCE to a timestamptz range
--    [t0, t1) (Asia/Karachi has no DST, so it is exactly the same set of
--    rows) and filtered with plain `created_at >= t0 AND created_at < t1`,
--    so the (branch_id, created_at) indexes are used.
--  * Every per-day / per-hour / per-branch figure is computed with ONE
--    GROUP BY and LEFT JOINed onto the day / hour / branch list.
--  * CTEs carry only the columns that are used.
--  * branch_wise still lists ALL active branches (the dashboard branch
--    dropdown depends on it), exactly as before.
--
-- No new index is needed: idx_sale_invoices_branch_created,
-- idx_sale_returns_branch_created, idx_sale_exchanges_branch_created,
-- idx_sale_claims_branch and idx_expense_entries_branch_created already
-- exist. Payments are filtered by created_at only when p_branch_id is null
-- or via branch_id; add the optional index at the bottom if EXPLAIN shows a
-- scan of sale_invoice_payments on production-sized data.

CREATE OR REPLACE FUNCTION public.admin_dashboard_charts(
  p_branch_id uuid DEFAULT NULL::uuid,
  p_days integer DEFAULT 7,
  p_from date DEFAULT NULL::date,
  p_to date DEFAULT NULL::date,
  p_counter_id uuid DEFAULT NULL::uuid
)
RETURNS json
LANGUAGE sql
STABLE
SET search_path TO 'public'
AS $function$
  WITH rng AS (
    SELECT x.s, x.e,
           (x.s::timestamp AT TIME ZONE 'Asia/Karachi')       AS t0,
           ((x.e + 1)::timestamp AT TIME ZONE 'Asia/Karachi') AS t1
    FROM (
      SELECT COALESCE(p_from, t.e - (GREATEST(p_days, 1) - 1)) AS s, t.e
      FROM (SELECT COALESCE(p_to, (now() AT TIME ZONE 'Asia/Karachi')::date) AS e) t
    ) x
  ),
  days AS (
    SELECT gs::date AS d FROM rng, generate_series(rng.s, rng.e, INTERVAL '1 day') gs
  ),
  inv AS (
    SELECT si.id, si.total_amount, si.total_discount, si.invoice_discount,
           si.cashier_id, si.customer_id,
           (si.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_invoices si, rng
    WHERE (p_branch_id IS NULL OR si.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR COALESCE(si.counter_id, public.default_counter_id(si.branch_id)) = p_counter_id)
      AND si.created_at >= rng.t0 AND si.created_at < rng.t1
  ),
  ret AS (
    SELECT sr.id, sr.total_amount,
           (sr.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_returns sr, rng
    WHERE (p_branch_id IS NULL OR sr.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR COALESCE(sr.counter_id, public.default_counter_id(sr.branch_id)) = p_counter_id)
      AND sr.created_at >= rng.t0 AND sr.created_at < rng.t1
  ),
  exc AS (
    SELECT se.id, se.difference_amount,
           (se.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_exchanges se, rng
    WHERE (p_branch_id IS NULL OR se.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR COALESCE(se.counter_id, public.default_counter_id(se.branch_id)) = p_counter_id)
      AND se.created_at >= rng.t0 AND se.created_at < rng.t1
  ),
  items AS (
    SELECT sii.product_id, sii.category_id, sii.brand_id, sii.size_id, sii.quantity,
           sii.b1g1_free_qty, sii.total_price,
           (sii.total_price - sii.purchase_price * sii.quantity) AS profit,
           i.ts
    FROM public.sale_invoice_items sii JOIN inv i ON i.id = sii.sale_invoice_id
  ),
  ritems AS (
    SELECT (x.total_price - x.purchase_price * x.quantity) AS profit, r.ts
    FROM public.sale_return_items x JOIN ret r ON r.id = x.sale_return_id
  ),
  xnew AS (
    SELECT (x.total_price - x.purchase_price * x.quantity) AS profit, e.ts
    FROM public.sale_exchange_new_items x JOIN exc e ON e.id = x.sale_exchange_id
  ),
  xret AS (
    SELECT (x.total_price - x.purchase_price * x.quantity) AS profit, e.ts
    FROM public.sale_exchange_return_items x JOIN exc e ON e.id = x.sale_exchange_id
  ),
  -- One GROUP BY per figure instead of one correlated sub-select per day.
  inv_d AS (
    SELECT ts::date AS d, SUM(total_amount) AS amt,
           SUM(total_discount + COALESCE(invoice_discount, 0)) AS disc,
           COUNT(*) AS n
    FROM inv GROUP BY 1
  ),
  ret_d AS (
    SELECT ts::date AS d, SUM(total_amount) AS amt, COUNT(*) AS n FROM ret GROUP BY 1
  ),
  exc_d AS (
    SELECT ts::date AS d, SUM(difference_amount) AS amt, COUNT(*) AS n FROM exc GROUP BY 1
  ),
  items_d AS (
    SELECT ts::date AS d, SUM(profit) AS profit, SUM(quantity) AS qty,
           SUM(b1g1_free_qty) AS b1g1
    FROM items GROUP BY 1
  ),
  ritems_d AS (SELECT ts::date AS d, SUM(profit) AS profit FROM ritems GROUP BY 1),
  xnew_d   AS (SELECT ts::date AS d, SUM(profit) AS profit FROM xnew   GROUP BY 1),
  xret_d   AS (SELECT ts::date AS d, SUM(profit) AS profit FROM xret   GROUP BY 1),
  claims_d AS (
    SELECT (c.created_at AT TIME ZONE 'Asia/Karachi')::date AS d, COUNT(*) AS n
    FROM public.sale_claims c, rng
    WHERE (p_branch_id IS NULL OR c.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR EXISTS (
            SELECT 1 FROM public.sale_invoices ci
            WHERE ci.id = c.sale_invoice_id
              AND COALESCE(ci.counter_id, public.default_counter_id(ci.branch_id)) = p_counter_id))
      AND c.created_at >= rng.t0 AND c.created_at < rng.t1
    GROUP BY 1
  ),
  cash_d AS (
    SELECT (p.created_at AT TIME ZONE 'Asia/Karachi')::date AS d, SUM(p.amount) AS amt
    FROM public.sale_invoice_payments p, rng
    WHERE p.payment_type = 'cash'
      AND (p_branch_id IS NULL OR p.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR COALESCE(p.counter_id, public.default_counter_id(p.branch_id)) = p_counter_id)
      AND p.created_at >= rng.t0 AND p.created_at < rng.t1
    GROUP BY 1
  ),
  exp_d AS (
    SELECT (x.created_at AT TIME ZONE 'Asia/Karachi')::date AS d, SUM(x.amount) AS amt
    FROM public.expense_entries x, rng
    WHERE x.deleted_at IS NULL
      AND (p_branch_id IS NULL OR x.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR EXISTS (
            SELECT 1 FROM public.branch_cash_counter xc
            WHERE xc.id = x.branch_cash_counter_id AND xc.counter_id = p_counter_id))
      AND x.created_at >= rng.t0 AND x.created_at < rng.t1
    GROUP BY 1
  ),
  daily AS (
    SELECT d.d AS day,
      COALESCE(i.amt, 0) - COALESCE(r.amt, 0) + COALESCE(x.amt, 0) AS net_sale,
      COALESCE(it.profit, 0) - COALESCE(rit.profit, 0)
        + COALESCE(xn.profit, 0) - COALESCE(xr.profit, 0) AS profit,
      COALESCE(it.qty, 0)   AS pairs,
      COALESCE(it.b1g1, 0)  AS b1g1_pairs,
      COALESCE(i.disc, 0)   AS discount,
      COALESCE(i.n, 0)      AS invoices,
      COALESCE(r.amt, 0)    AS return_amount,
      COALESCE(r.n, 0)      AS returns,
      COALESCE(x.n, 0)      AS exchanges,
      COALESCE(cl.n, 0)     AS claims,
      COALESCE(ca.amt, 0)   AS cash_in,
      COALESCE(ex.amt, 0)   AS cash_out
    FROM days d
    LEFT JOIN inv_d i     ON i.d   = d.d
    LEFT JOIN ret_d r     ON r.d   = d.d
    LEFT JOIN exc_d x     ON x.d   = d.d
    LEFT JOIN items_d it  ON it.d  = d.d
    LEFT JOIN ritems_d rit ON rit.d = d.d
    LEFT JOIN xnew_d xn   ON xn.d  = d.d
    LEFT JOIN xret_d xr   ON xr.d  = d.d
    LEFT JOIN claims_d cl ON cl.d  = d.d
    LEFT JOIN cash_d ca   ON ca.d  = d.d
    LEFT JOIN exp_d ex    ON ex.d  = d.d
  ),
  hourly AS (
    SELECT h, COALESCE(hh.amt, 0) AS amount
    FROM generate_series(0, 23) h
    LEFT JOIN (
      SELECT EXTRACT(HOUR FROM ts)::int AS hr, SUM(total_amount) AS amt
      FROM inv GROUP BY 1
    ) hh ON hh.hr = h
  ),
  bw_inv AS (
    SELECT si.branch_id, SUM(si.total_amount) AS amt, COUNT(*) AS n
    FROM public.sale_invoices si, rng
    WHERE si.created_at >= rng.t0 AND si.created_at < rng.t1
    GROUP BY si.branch_id
  ),
  bw_ret AS (
    SELECT sr.branch_id, SUM(sr.total_amount) AS amt
    FROM public.sale_returns sr, rng
    WHERE sr.created_at >= rng.t0 AND sr.created_at < rng.t1
    GROUP BY sr.branch_id
  ),
  bw_exc AS (
    SELECT se.branch_id, SUM(se.difference_amount) AS amt
    FROM public.sale_exchanges se, rng
    WHERE se.created_at >= rng.t0 AND se.created_at < rng.t1
    GROUP BY se.branch_id
  ),
  bw_items AS (
    SELECT si.branch_id, SUM(sii.quantity) AS qty
    FROM public.sale_invoice_items sii
    JOIN public.sale_invoices si ON si.id = sii.sale_invoice_id, rng
    WHERE si.created_at >= rng.t0 AND si.created_at < rng.t1
    GROUP BY si.branch_id
  ),
  branch_wise AS (
    SELECT b.id, b.branch_name,
      COALESCE(bi.amt, 0) - COALESCE(br.amt, 0) + COALESCE(bx.amt, 0) AS net_sale,
      COALESCE(bi.n, 0)   AS invoices,
      COALESCE(bt.qty, 0) AS pairs
    FROM public.branches b
    LEFT JOIN bw_inv bi   ON bi.branch_id = b.id
    LEFT JOIN bw_ret br   ON br.branch_id = b.id
    LEFT JOIN bw_exc bx   ON bx.branch_id = b.id
    LEFT JOIN bw_items bt ON bt.branch_id = b.id
    WHERE b.status = 'active' AND b.deleted_at IS NULL
  ),
  stock AS (
    SELECT product_id, SUM(quantity) AS qty, SUM(quantity * purchase_price) AS value
    FROM public.branch_stock_inventory
    WHERE p_branch_id IS NULL OR branch_id = p_branch_id
    GROUP BY product_id
  ),
  sold AS (
    SELECT product_id, SUM(quantity) AS qty, SUM(total_price) AS amt, SUM(profit) AS profit
    FROM items GROUP BY product_id
  )
  SELECT json_build_object(
    'days', p_days,
    'daily', COALESCE((SELECT json_agg(json_build_object(
        'day', day, 'net_sale', net_sale, 'profit', profit, 'pairs', pairs,
        'b1g1_pairs', b1g1_pairs, 'discount', discount, 'invoices', invoices,
        'return_amount', return_amount, 'returns', returns, 'exchanges', exchanges,
        'claims', claims, 'cash_in', cash_in, 'cash_out', cash_out) ORDER BY day) FROM daily), '[]'::json),
    'hourly', COALESCE((SELECT json_agg(json_build_object('hour', h, 'amount', amount) ORDER BY h) FROM hourly), '[]'::json),
    'branch_wise', COALESCE((SELECT json_agg(json_build_object(
        'branch_id', id, 'name', branch_name, 'net_sale', net_sale, 'invoices', invoices, 'pairs', pairs)
        ORDER BY net_sale DESC) FROM branch_wise), '[]'::json),
    'top_selling', COALESCE((SELECT json_agg(t) FROM (
        SELECT p.article_name AS name, s.qty AS quantity, s.amt AS amount
        FROM sold s JOIN public.products p ON p.id = s.product_id
        ORDER BY s.qty DESC LIMIT 10) t), '[]'::json),
    'top_profit', COALESCE((SELECT json_agg(t) FROM (
        SELECT p.article_name AS name, s.profit AS profit, s.qty AS quantity
        FROM sold s JOIN public.products p ON p.id = s.product_id
        ORDER BY s.profit DESC LIMIT 10) t), '[]'::json),
    'by_category', COALESCE((SELECT json_agg(t) FROM (
        SELECT c.name AS name, SUM(i.total_price) AS amount, SUM(i.profit) AS profit, SUM(i.quantity) AS quantity
        FROM items i JOIN public.categories c ON c.id = i.category_id
        GROUP BY c.name ORDER BY SUM(i.total_price) DESC LIMIT 8) t), '[]'::json),
    'by_brand', COALESCE((SELECT json_agg(t) FROM (
        SELECT b.name AS name, SUM(i.total_price) AS amount, SUM(i.profit) AS profit, SUM(i.quantity) AS quantity
        FROM items i JOIN public.brands b ON b.id = i.brand_id
        GROUP BY b.name ORDER BY SUM(i.total_price) DESC LIMIT 8) t), '[]'::json),
    'by_size', COALESCE((SELECT json_agg(t) FROM (
        SELECT z.number::text AS name, SUM(i.quantity) AS quantity, SUM(i.total_price) AS amount
        FROM items i JOIN public.sizes z ON z.id = i.size_id
        GROUP BY z.number ORDER BY SUM(i.quantity) DESC LIMIT 10) t), '[]'::json),
    'high_sale_low_stock', COALESCE((SELECT json_agg(t) FROM (
        SELECT p.article_name AS name, s.qty AS sold, COALESCE(k.qty, 0) AS stock
        FROM sold s JOIN public.products p ON p.id = s.product_id
        LEFT JOIN stock k ON k.product_id = s.product_id
        WHERE COALESCE(k.qty, 0) <= 5
        ORDER BY s.qty DESC LIMIT 8) t), '[]'::json),
    'dead_stock', COALESCE((SELECT json_agg(t) FROM (
        SELECT p.article_name AS name, k.value AS value, k.qty AS stock
        FROM stock k JOIN public.products p ON p.id = k.product_id
        WHERE k.qty > 0 AND NOT EXISTS (SELECT 1 FROM sold s WHERE s.product_id = k.product_id)
        ORDER BY k.value DESC LIMIT 8) t), '[]'::json),
    'staff_wise', COALESCE((SELECT json_agg(t) FROM (
        SELECT COALESCE(u.username, 'Unknown') AS name, SUM(i.total_amount) AS amount, COUNT(*) AS invoices
        FROM inv i LEFT JOIN public.users u ON u.id = i.cashier_id
        GROUP BY u.username ORDER BY SUM(i.total_amount) DESC LIMIT 8) t), '[]'::json),
    'top_customers', COALESCE((SELECT json_agg(t) FROM (
        SELECT c.name AS name, SUM(i.total_amount) AS amount, COUNT(*) AS invoices
        FROM inv i JOIN public.customers c ON c.id = i.customer_id
        WHERE COALESCE(c.is_walkin, false) = false
        GROUP BY c.id, c.name ORDER BY SUM(i.total_amount) DESC LIMIT 8) t), '[]'::json)
  );
$function$;

-- Optional, only if EXPLAIN on production-sized data shows a scan of
-- sale_invoice_payments for the cash_d CTE (it has no created_at index):
--   CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_sale_invoice_payments_branch_created
--     ON public.sale_invoice_payments (branch_id, created_at)
--     WHERE payment_type = 'cash';

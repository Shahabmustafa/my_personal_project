-- Profit & Loss report (Admin sidebar → Reports) — SIRF superadmin.
--   Public entry point `profit_loss_report` admin check karta hai; asal kaam
--   `_profit_loss_report_impl` karta hai jo kisi ko directly grant nahi.
--   p_branch_id NULL => sab branches (+ head office expenses); p_from / p_to NULL => is mahine ki 1 se aaj.
--   Range max 366 din. SECURITY INVOKER — RLS lagoo rehti hai.
--
--   Net Sales      = invoices − returns ± exchange difference
--   COGS           = purchase_price × qty (sold − returned ± exchange)
--   Gross Profit   = Net Sales − COGS
--   Expenses       = branch expenses + head-office expenses + salaries (salary+commission)
--                    + pair incentive + approved claim loss (purchase cost)
--   Net Profit     = Gross Profit − Expenses
CREATE OR REPLACE FUNCTION public._profit_loss_report_impl(
  p_branch_id uuid DEFAULT NULL,
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
 RETURNS json
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH rng AS (
    SELECT LEAST(COALESCE(p_from, date_trunc('month', t.today)::date), COALESCE(p_to, t.today)) AS s,
           LEAST(GREATEST(COALESCE(p_from, date_trunc('month', t.today)::date), COALESCE(p_to, t.today)),
                 LEAST(COALESCE(p_from, date_trunc('month', t.today)::date), COALESCE(p_to, t.today)) + 365) AS e,
           t.today
    FROM (SELECT (now() AT TIME ZONE 'Asia/Karachi')::date AS today) t
  ),
  inv AS (
    SELECT si.id, si.branch_id, si.subtotal, si.total_discount,
           COALESCE(si.invoice_discount, 0) AS idisc, si.total_amount
    FROM public.sale_invoices si, rng
    WHERE (p_branch_id IS NULL OR si.branch_id = p_branch_id)
      AND (si.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  ret AS (
    SELECT sr.id, sr.branch_id, sr.total_amount
    FROM public.sale_returns sr, rng
    WHERE (p_branch_id IS NULL OR sr.branch_id = p_branch_id)
      AND (sr.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  exc AS (
    SELECT se.id, se.branch_id, se.difference_amount
    FROM public.sale_exchanges se, rng
    WHERE (p_branch_id IS NULL OR se.branch_id = p_branch_id)
      AND (se.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  sales AS (
    SELECT branch_id, SUM(subtotal) AS gross, SUM(total_discount + idisc) AS disc,
           SUM(total_amount) AS net, COUNT(*) AS cnt
    FROM inv GROUP BY branch_id
  ),
  sold_i AS (
    SELECT i.branch_id, SUM(x.purchase_price * x.quantity) AS cost, SUM(x.quantity) AS pairs
    FROM public.sale_invoice_items x JOIN inv i ON i.id = x.sale_invoice_id GROUP BY i.branch_id
  ),
  ret_a AS (
    SELECT branch_id, SUM(total_amount) AS amt, COUNT(*) AS cnt FROM ret GROUP BY branch_id
  ),
  ret_i AS (
    SELECT r.branch_id, SUM(x.purchase_price * x.quantity) AS cost
    FROM public.sale_return_items x JOIN ret r ON r.id = x.sale_return_id GROUP BY r.branch_id
  ),
  exc_a AS (
    SELECT branch_id, SUM(difference_amount) AS amt, COUNT(*) AS cnt FROM exc GROUP BY branch_id
  ),
  exc_new AS (
    SELECT e.branch_id, SUM(x.purchase_price * x.quantity) AS cost
    FROM public.sale_exchange_new_items x JOIN exc e ON e.id = x.sale_exchange_id GROUP BY e.branch_id
  ),
  exc_ret AS (
    SELECT e.branch_id, SUM(x.purchase_price * x.quantity) AS cost
    FROM public.sale_exchange_return_items x JOIN exc e ON e.id = x.sale_exchange_id GROUP BY e.branch_id
  ),
  bexp AS (
    SELECT x.branch_id, x.expense_head_id, SUM(x.amount) AS amt
    FROM public.expense_entries x, rng
    WHERE (p_branch_id IS NULL OR x.branch_id = p_branch_id)
      AND (x.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
    GROUP BY x.branch_id, x.expense_head_id
  ),
  hexp AS (
    SELECT x.expense_head_id, SUM(x.amount) AS amt
    FROM public.head_office_expenses x, rng
    WHERE p_branch_id IS NULL
      AND (x.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
    GROUP BY x.expense_head_id
  ),
  -- Salary: band ho chuke mahine history se, chalu mahine ki live salary row se.
  sal_hist AS (
    SELECT h.branch_id, SUM(h.net_salary) AS amt
    FROM public.employee_salary_history h, rng
    WHERE (p_branch_id IS NULL OR h.branch_id = p_branch_id)
      AND h.period_month BETWEEN date_trunc('month', rng.s)::date AND rng.e
    GROUP BY h.branch_id
  ),
  sal_live AS (
    SELECT es.branch_id, SUM(es.net_salary) AS amt
    FROM public.employee_salary es
    JOIN public.users u ON u.id = es.user_id, rng
    WHERE (p_branch_id IS NULL OR es.branch_id = p_branch_id)
      AND COALESCE(u.is_active, true)
      AND date_trunc('month', rng.today)::date BETWEEN date_trunc('month', rng.s)::date AND rng.e
      AND NOT EXISTS (
        SELECT 1 FROM public.employee_salary_history h
        WHERE h.employee_salary_id = es.id
          AND h.period_month = date_trunc('month', rng.today)::date)
    GROUP BY es.branch_id
  ),
  inc AS (
    SELECT branch_id, SUM(amount) AS amt
    FROM public.pair_incentive_report(p_from, p_to, p_branch_id) GROUP BY branch_id
  ),
  clm AS (
    SELECT c.branch_id, SUM(c.purchase_price * c.quantity) AS cost
    FROM public.sale_claims c, rng
    WHERE c.status = 'approved'
      AND (p_branch_id IS NULL OR c.branch_id = p_branch_id)
      AND (c.claim_date AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
    GROUP BY c.branch_id
  ),
  bw AS (
    SELECT b.id AS branch_id, b.branch_name AS name,
      COALESCE(s.gross, 0) AS gross_sales,
      COALESCE(s.disc, 0) AS discounts,
      COALESCE(s.net, 0) AS invoiced,
      COALESCE(ra.amt, 0) AS returns,
      COALESCE(ea.amt, 0) AS exchange_diff,
      COALESCE(s.net, 0) - COALESCE(ra.amt, 0) + COALESCE(ea.amt, 0) AS net_sales,
      COALESCE(si.cost, 0) - COALESCE(ri.cost, 0) + COALESCE(en.cost, 0) - COALESCE(er.cost, 0) AS cogs,
      COALESCE((SELECT SUM(amt) FROM bexp WHERE bexp.branch_id = b.id), 0) AS expenses,
      COALESCE(sh.amt, 0) + COALESCE(sl.amt, 0) AS salaries,
      COALESCE(i.amt, 0) AS incentives,
      COALESCE(c.cost, 0) AS claim_loss,
      COALESCE(s.cnt, 0) AS invoices,
      COALESCE(ra.cnt, 0) AS return_count,
      COALESCE(ea.cnt, 0) AS exchange_count,
      COALESCE(si.pairs, 0) AS pairs
    FROM public.branches b
    LEFT JOIN sales s ON s.branch_id = b.id
    LEFT JOIN sold_i si ON si.branch_id = b.id
    LEFT JOIN ret_a ra ON ra.branch_id = b.id
    LEFT JOIN ret_i ri ON ri.branch_id = b.id
    LEFT JOIN exc_a ea ON ea.branch_id = b.id
    LEFT JOIN exc_new en ON en.branch_id = b.id
    LEFT JOIN exc_ret er ON er.branch_id = b.id
    LEFT JOIN sal_hist sh ON sh.branch_id = b.id
    LEFT JOIN sal_live sl ON sl.branch_id = b.id
    LEFT JOIN inc i ON i.branch_id = b.id
    LEFT JOIN clm c ON c.branch_id = b.id
    WHERE (p_branch_id IS NULL OR b.id = p_branch_id)
  ),
  bwf AS (
    SELECT bw.*, net_sales - cogs AS gross_profit,
           net_sales - cogs - expenses - salaries - incentives - claim_loss AS net_profit
    FROM bw
    WHERE gross_sales <> 0 OR returns <> 0 OR exchange_diff <> 0 OR expenses <> 0
       OR salaries <> 0 OR incentives <> 0 OR claim_loss <> 0
  ),
  ho AS (SELECT COALESCE(SUM(amt), 0) AS amt FROM hexp),
  tot AS (
    SELECT
      COALESCE(SUM(gross_sales), 0) AS gross_sales, COALESCE(SUM(discounts), 0) AS discounts,
      COALESCE(SUM(invoiced), 0) AS invoiced, COALESCE(SUM(returns), 0) AS returns,
      COALESCE(SUM(exchange_diff), 0) AS exchange_diff, COALESCE(SUM(net_sales), 0) AS net_sales,
      COALESCE(SUM(cogs), 0) AS cogs, COALESCE(SUM(expenses), 0) AS branch_expenses,
      COALESCE(SUM(salaries), 0) AS salaries, COALESCE(SUM(incentives), 0) AS incentives,
      COALESCE(SUM(claim_loss), 0) AS claim_loss, COALESCE(SUM(invoices), 0) AS invoices,
      COALESCE(SUM(return_count), 0) AS return_count, COALESCE(SUM(exchange_count), 0) AS exchange_count,
      COALESCE(SUM(pairs), 0) AS pairs
    FROM bw
  )
  SELECT json_build_object(
    'from', (SELECT s FROM rng), 'to', (SELECT e FROM rng),
    'summary', (SELECT json_build_object(
        'gross_sales', t.gross_sales, 'discounts', t.discounts, 'invoiced', t.invoiced,
        'returns', t.returns, 'exchange_diff', t.exchange_diff, 'net_sales', t.net_sales,
        'cogs', t.cogs, 'gross_profit', t.net_sales - t.cogs,
        'branch_expenses', t.branch_expenses, 'ho_expenses', (SELECT amt FROM ho),
        'salaries', t.salaries, 'incentives', t.incentives, 'claim_loss', t.claim_loss,
        'total_expenses', t.branch_expenses + (SELECT amt FROM ho) + t.salaries + t.incentives + t.claim_loss,
        'net_profit', t.net_sales - t.cogs - t.branch_expenses - (SELECT amt FROM ho)
                      - t.salaries - t.incentives - t.claim_loss,
        'invoices', t.invoices, 'return_count', t.return_count,
        'exchange_count', t.exchange_count, 'pairs', t.pairs) FROM tot t),
    'expense_heads', COALESCE((SELECT json_agg(r ORDER BY r.amount DESC) FROM (
        SELECT COALESCE(h.name, 'Other') AS name, 'Branch' AS scope, SUM(x.amt) AS amount
        FROM bexp x LEFT JOIN public.expense_heads h ON h.id = x.expense_head_id
        GROUP BY h.name
        UNION ALL
        SELECT COALESCE(h.name, 'Other'), 'Head Office', SUM(x.amt)
        FROM hexp x LEFT JOIN public.expense_heads h ON h.id = x.expense_head_id
        GROUP BY h.name) r WHERE r.amount <> 0), '[]'::json),
    'branches', COALESCE((SELECT json_agg(json_build_object(
        'branch_id', branch_id, 'name', name, 'net_sales', net_sales, 'cogs', cogs,
        'gross_profit', gross_profit, 'expenses', expenses, 'salaries', salaries,
        'incentives', incentives, 'claim_loss', claim_loss, 'net_profit', net_profit,
        'invoices', invoices, 'pairs', pairs) ORDER BY net_profit DESC) FROM bwf), '[]'::json),
    'memo', json_build_object(
        'purchases', COALESCE((SELECT SUM(pi.net_amount) FROM public.purchase_invoices pi, rng
                               WHERE p_branch_id IS NULL AND pi.invoice_date BETWEEN rng.s AND rng.e), 0),
        'purchase_returns', COALESCE((SELECT SUM(pr.net_amount) FROM public.purchase_returns pr, rng
                               WHERE p_branch_id IS NULL AND pr.return_date BETWEEN rng.s AND rng.e), 0),
        'branch_stock_value', COALESCE((SELECT SUM(quantity * purchase_price) FROM public.branch_stock_inventory
                               WHERE p_branch_id IS NULL OR branch_id = p_branch_id), 0),
        'head_office_stock_value', COALESCE((SELECT SUM(quantity * purchase_price) FROM public.stock_inventory
                               WHERE p_branch_id IS NULL), 0))
  );
$function$;

REVOKE ALL ON FUNCTION public._profit_loss_report_impl(uuid, date, date) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.profit_loss_report(
  p_branch_id uuid DEFAULT NULL,
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
 RETURNS json
 LANGUAGE plpgsql
 STABLE
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT public.is_superadmin() THEN
    RAISE EXCEPTION 'Profit & Loss report is available to admin only'
      USING ERRCODE = '42501';
  END IF;
  RETURN public._profit_loss_report_impl(p_branch_id, p_from, p_to);
END;
$function$;

REVOKE ALL ON FUNCTION public.profit_loss_report(uuid, date, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.profit_loss_report(uuid, date, date) TO authenticated;

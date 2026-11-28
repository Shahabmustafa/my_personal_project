-- Admin dashboard graphs (Weekly = 7 din, Monthly = 30 din).
--   p_branch_id NULL  => sab branches ka data
--   p_branch_id = id  => sirf ek branch
-- Net sale = invoices - returns + exchange ka farq; Profit = total_price -
-- purchase_price * qty (returns minus, exchange: nayi items - wapas li hui).
-- Sab dinon ka hisaab Asia/Karachi calendar ke mutabiq.
-- p_from / p_to (dono din shamil) dein to p_days ki jagah wahi range chalti hai.
DROP FUNCTION IF EXISTS public.admin_dashboard_charts(uuid, int);

CREATE OR REPLACE FUNCTION public.admin_dashboard_charts(
  p_branch_id uuid DEFAULT NULL,
  p_days int DEFAULT 7,
  p_from date DEFAULT NULL,
  p_to date DEFAULT NULL
)
 RETURNS json
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH rng AS (
    SELECT COALESCE(p_from, t.e - (GREATEST(p_days, 1) - 1)) AS s, t.e
    FROM (SELECT COALESCE(p_to, (now() AT TIME ZONE 'Asia/Karachi')::date) AS e) t
  ),
  days AS (
    SELECT gs::date AS d FROM rng, generate_series(rng.s, rng.e, INTERVAL '1 day') gs
  ),
  inv AS (
    SELECT si.*, (si.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_invoices si, rng
    WHERE (p_branch_id IS NULL OR si.branch_id = p_branch_id)
      AND (si.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  ret AS (
    SELECT sr.*, (sr.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_returns sr, rng
    WHERE (p_branch_id IS NULL OR sr.branch_id = p_branch_id)
      AND (sr.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  exc AS (
    SELECT se.*, (se.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_exchanges se, rng
    WHERE (p_branch_id IS NULL OR se.branch_id = p_branch_id)
      AND (se.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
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
  daily AS (
    SELECT d.d AS day,
      COALESCE((SELECT SUM(total_amount) FROM inv WHERE ts::date = d.d), 0)
        - COALESCE((SELECT SUM(total_amount) FROM ret WHERE ts::date = d.d), 0)
        + COALESCE((SELECT SUM(difference_amount) FROM exc WHERE ts::date = d.d), 0) AS net_sale,
      COALESCE((SELECT SUM(profit) FROM items WHERE ts::date = d.d), 0)
        - COALESCE((SELECT SUM(profit) FROM ritems WHERE ts::date = d.d), 0)
        + COALESCE((SELECT SUM(profit) FROM xnew WHERE ts::date = d.d), 0)
        - COALESCE((SELECT SUM(profit) FROM xret WHERE ts::date = d.d), 0) AS profit,
      COALESCE((SELECT SUM(quantity) FROM items WHERE ts::date = d.d), 0) AS pairs,
      COALESCE((SELECT SUM(b1g1_free_qty) FROM items WHERE ts::date = d.d), 0) AS b1g1_pairs,
      COALESCE((SELECT SUM(total_discount + COALESCE(invoice_discount, 0)) FROM inv WHERE ts::date = d.d), 0) AS discount,
      COALESCE((SELECT COUNT(*) FROM inv WHERE ts::date = d.d), 0) AS invoices,
      COALESCE((SELECT SUM(total_amount) FROM ret WHERE ts::date = d.d), 0) AS return_amount,
      COALESCE((SELECT COUNT(*) FROM ret WHERE ts::date = d.d), 0) AS returns,
      COALESCE((SELECT COUNT(*) FROM exc WHERE ts::date = d.d), 0) AS exchanges,
      COALESCE((SELECT COUNT(*) FROM public.sale_claims c
                WHERE (p_branch_id IS NULL OR c.branch_id = p_branch_id)
                  AND (c.created_at AT TIME ZONE 'Asia/Karachi')::date = d.d), 0) AS claims,
      COALESCE((SELECT SUM(p.amount) FROM public.sale_invoice_payments p
                WHERE p.payment_type = 'cash'
                  AND (p_branch_id IS NULL OR p.branch_id = p_branch_id)
                  AND (p.created_at AT TIME ZONE 'Asia/Karachi')::date = d.d), 0) AS cash_in,
      COALESCE((SELECT SUM(x.amount) FROM public.expense_entries x
                WHERE x.deleted_at IS NULL AND (p_branch_id IS NULL OR x.branch_id = p_branch_id)
                  AND (x.created_at AT TIME ZONE 'Asia/Karachi')::date = d.d), 0) AS cash_out
    FROM days d
  ),
  hourly AS (
    SELECT h, COALESCE((SELECT SUM(total_amount) FROM inv WHERE EXTRACT(HOUR FROM ts) = h), 0) AS amount
    FROM generate_series(0, 23) h
  ),
  branch_wise AS (
    SELECT b.id, b.branch_name,
      COALESCE((SELECT SUM(si.total_amount) FROM public.sale_invoices si, rng
                WHERE si.branch_id = b.id AND (si.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e), 0)
      - COALESCE((SELECT SUM(sr.total_amount) FROM public.sale_returns sr, rng
                WHERE sr.branch_id = b.id AND (sr.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e), 0)
      + COALESCE((SELECT SUM(se.difference_amount) FROM public.sale_exchanges se, rng
                WHERE se.branch_id = b.id AND (se.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e), 0) AS net_sale,
      COALESCE((SELECT COUNT(*) FROM public.sale_invoices si, rng
                WHERE si.branch_id = b.id AND (si.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e), 0) AS invoices,
      COALESCE((SELECT SUM(sii.quantity) FROM public.sale_invoice_items sii
                JOIN public.sale_invoices si ON si.id = sii.sale_invoice_id, rng
                WHERE si.branch_id = b.id AND (si.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e), 0) AS pairs
    FROM public.branches b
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

REVOKE ALL ON FUNCTION public.admin_dashboard_charts(uuid, int, date, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_dashboard_charts(uuid, int, date, date) TO authenticated;

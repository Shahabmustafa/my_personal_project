-- Branch Reports: p_counter_id (optional). Manager kisi counter par assign ho to
-- sirf us counter ka data (invoices, returns, exchanges, cash in/out, claims).
-- NULL => poori branch / sab branches. Counter na bhara hua document branch ke
-- default counter ka maana jata hai. branch_counters_migration.sql ke BAAD chalayein.
DROP FUNCTION IF EXISTS public.branch_report_page(text, uuid, date, date, text, int, int, int);

CREATE OR REPLACE FUNCTION public.branch_report_page(
  p_kind      text,
  p_branch_id uuid DEFAULT NULL,
  p_from      date DEFAULT NULL,
  p_to        date DEFAULT NULL,
  p_search    text DEFAULT NULL,
  p_weekday   int  DEFAULT NULL,
  p_limit     int  DEFAULT 100,
  p_offset    int  DEFAULT 0,
  p_counter_id uuid DEFAULT NULL
)
 RETURNS json
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH rng AS (
    SELECT LEAST(COALESCE(p_from, t.today), COALESCE(p_to, t.today)) AS s,
           LEAST(GREATEST(COALESCE(p_from, t.today), COALESCE(p_to, t.today)),
                 LEAST(COALESCE(p_from, t.today), COALESCE(p_to, t.today)) + 365) AS e
    FROM (SELECT (now() AT TIME ZONE 'Asia/Karachi')::date AS today) t
  ),
  lim AS (
    SELECT LEAST(GREATEST(COALESCE(p_limit, 100), 1), 500) AS l,
           GREATEST(COALESCE(p_offset, 0), 0) AS o
  ),
  inv AS (
    SELECT si.*, (si.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_invoices si, rng
    WHERE p_kind <> 'dead_stock'
      AND (p_branch_id IS NULL OR si.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR COALESCE(si.counter_id, public.default_counter_id(si.branch_id)) = p_counter_id)
      AND (si.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  ret AS (
    SELECT sr.*, (sr.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_returns sr, rng
    WHERE p_kind = 'daily'
      AND (p_branch_id IS NULL OR sr.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR COALESCE(sr.counter_id, public.default_counter_id(sr.branch_id)) = p_counter_id)
      AND (sr.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  exc AS (
    SELECT se.*, (se.created_at AT TIME ZONE 'Asia/Karachi') AS ts
    FROM public.sale_exchanges se, rng
    WHERE p_kind = 'daily'
      AND (p_branch_id IS NULL OR se.branch_id = p_branch_id)
      AND (p_counter_id IS NULL OR COALESCE(se.counter_id, public.default_counter_id(se.branch_id)) = p_counter_id)
      AND (se.created_at AT TIME ZONE 'Asia/Karachi')::date BETWEEN rng.s AND rng.e
  ),
  items AS (
    SELECT sii.product_id, sii.category_id, sii.brand_id, sii.size_id, sii.quantity,
           sii.b1g1_free_qty, sii.total_price, i.ts
    FROM public.sale_invoice_items sii JOIN inv i ON i.id = sii.sale_invoice_id
  ),
  -- ── daily ────────────────────────────────────────────────────────────────
  f_daily AS (
    SELECT d.d AS day,
      COALESCE((SELECT SUM(total_amount) FROM inv WHERE ts::date = d.d), 0)
        - COALESCE((SELECT SUM(total_amount) FROM ret WHERE ts::date = d.d), 0)
        + COALESCE((SELECT SUM(difference_amount) FROM exc WHERE ts::date = d.d), 0) AS net_sale,
      COALESCE((SELECT SUM(quantity) FROM items WHERE ts::date = d.d), 0) AS pairs,
      COALESCE((SELECT SUM(b1g1_free_qty) FROM items WHERE ts::date = d.d), 0) AS b1g1_pairs,
      COALESCE((SELECT SUM(total_discount + COALESCE(invoice_discount, 0)) FROM inv WHERE ts::date = d.d), 0) AS discount,
      COALESCE((SELECT COUNT(*) FROM inv WHERE ts::date = d.d), 0) AS invoices,
      COALESCE((SELECT SUM(total_amount) FROM ret WHERE ts::date = d.d), 0) AS return_amount,
      COALESCE((SELECT COUNT(*) FROM ret WHERE ts::date = d.d), 0) AS returns,
      COALESCE((SELECT COUNT(*) FROM exc WHERE ts::date = d.d), 0) AS exchanges,
      COALESCE((SELECT COUNT(*) FROM public.sale_claims c
                WHERE (p_branch_id IS NULL OR c.branch_id = p_branch_id)
                  AND (p_counter_id IS NULL OR EXISTS (SELECT 1 FROM public.sale_invoices ci WHERE ci.id = c.sale_invoice_id
                        AND COALESCE(ci.counter_id, public.default_counter_id(ci.branch_id)) = p_counter_id))
                  AND (c.created_at AT TIME ZONE 'Asia/Karachi')::date = d.d), 0) AS claims,
      COALESCE((SELECT SUM(p.amount) FROM public.sale_invoice_payments p
                WHERE p.payment_type = 'cash'
                  AND (p_branch_id IS NULL OR p.branch_id = p_branch_id)
                  AND (p_counter_id IS NULL OR COALESCE(p.counter_id, public.default_counter_id(p.branch_id)) = p_counter_id)
                  AND (p.created_at AT TIME ZONE 'Asia/Karachi')::date = d.d), 0) AS cash_in,
      COALESCE((SELECT SUM(x.amount) FROM public.expense_entries x
                WHERE x.deleted_at IS NULL AND (p_branch_id IS NULL OR x.branch_id = p_branch_id)
                  AND (p_counter_id IS NULL OR EXISTS (SELECT 1 FROM public.branch_cash_counter xc
                        WHERE xc.id = x.branch_cash_counter_id AND xc.counter_id = p_counter_id))
                  AND (x.created_at AT TIME ZONE 'Asia/Karachi')::date = d.d), 0) AS cash_out
    FROM (SELECT gs::date AS d FROM rng, generate_series(rng.s, rng.e, INTERVAL '1 day') gs) d
    WHERE p_kind = 'daily'
      AND (p_weekday IS NULL OR EXTRACT(ISODOW FROM d.d)::int = p_weekday)
  ),
  -- ── hourly ───────────────────────────────────────────────────────────────
  f_hourly AS (
    SELECT h, amount FROM (
      SELECT h,
             COALESCE((SELECT SUM(total_amount) FROM inv WHERE EXTRACT(HOUR FROM ts) = h), 0) AS amount,
             (CASE WHEN h % 12 = 0 THEN 12 ELSE h % 12 END)::text
               || ' ' || CASE WHEN h < 12 THEN 'AM' ELSE 'PM' END AS label
      FROM generate_series(0, 23) h
      WHERE p_kind = 'hourly'
    ) x
    WHERE amount <> 0 AND (COALESCE(p_search, '') = '' OR label ILIKE '%' || p_search || '%')
  ),
  -- ── list kinds (name / amount / quantity / invoices / stock / ord) ──────
  stock AS (
    SELECT product_id, SUM(quantity) AS qty, SUM(quantity * purchase_price) AS value
    FROM public.branch_stock_inventory
    WHERE p_kind IN ('high_sale_low_stock', 'dead_stock')
      AND (p_branch_id IS NULL OR branch_id = p_branch_id)
    GROUP BY product_id
  ),
  sold AS (
    SELECT product_id, SUM(quantity) AS qty, SUM(total_price) AS amt
    FROM items GROUP BY product_id
  ),
  chosen AS (
    SELECT p.article_name AS name, s.amt AS amount, s.qty AS quantity,
           0::numeric AS invoices, 0::numeric AS stock, s.qty AS ord
    FROM sold s JOIN public.products p ON p.id = s.product_id
    WHERE p_kind = 'top_selling'
      AND (COALESCE(p_search, '') = '' OR p.article_name ILIKE '%' || p_search || '%')
    UNION ALL
    SELECT c.name, SUM(i.total_price), SUM(i.quantity), 0, 0, SUM(i.total_price)
    FROM items i JOIN public.categories c ON c.id = i.category_id
    WHERE p_kind = 'by_category'
      AND (COALESCE(p_search, '') = '' OR c.name ILIKE '%' || p_search || '%')
    GROUP BY c.name
    UNION ALL
    SELECT b.name, SUM(i.total_price), SUM(i.quantity), 0, 0, SUM(i.total_price)
    FROM items i JOIN public.brands b ON b.id = i.brand_id
    WHERE p_kind = 'by_brand'
      AND (COALESCE(p_search, '') = '' OR b.name ILIKE '%' || p_search || '%')
    GROUP BY b.name
    UNION ALL
    SELECT z.number::text, SUM(i.total_price), SUM(i.quantity), 0, 0, SUM(i.quantity)
    FROM items i JOIN public.sizes z ON z.id = i.size_id
    WHERE p_kind = 'by_size'
      AND (COALESCE(p_search, '') = '' OR ('Size ' || z.number::text) ILIKE '%' || p_search || '%')
    GROUP BY z.number
    UNION ALL
    SELECT p.article_name, 0, s.qty, 0, COALESCE(k.qty, 0), s.qty
    FROM sold s JOIN public.products p ON p.id = s.product_id
    LEFT JOIN stock k ON k.product_id = s.product_id
    WHERE p_kind = 'high_sale_low_stock' AND COALESCE(k.qty, 0) <= 5
      AND (COALESCE(p_search, '') = '' OR p.article_name ILIKE '%' || p_search || '%')
    UNION ALL
    SELECT p.article_name, k.value, 0, 0, k.qty, k.value
    FROM stock k JOIN public.products p ON p.id = k.product_id
    WHERE p_kind = 'dead_stock' AND k.qty > 0
      AND NOT EXISTS (SELECT 1 FROM sold s WHERE s.product_id = k.product_id)
      AND (COALESCE(p_search, '') = '' OR p.article_name ILIKE '%' || p_search || '%')
    UNION ALL
    SELECT COALESCE(u.username, 'Unknown'), SUM(i.total_amount), 0, COUNT(*), 0, SUM(i.total_amount)
    FROM inv i LEFT JOIN public.users u ON u.id = i.cashier_id
    WHERE p_kind = 'staff_wise'
      AND (COALESCE(p_search, '') = '' OR COALESCE(u.username, 'Unknown') ILIKE '%' || p_search || '%')
    GROUP BY u.username
    UNION ALL
    SELECT c.name, SUM(i.total_amount), 0, COUNT(*), 0, SUM(i.total_amount)
    FROM inv i JOIN public.customers c ON c.id = i.customer_id
    WHERE p_kind = 'top_customers' AND COALESCE(c.is_walkin, false) = false
      AND (COALESCE(p_search, '') = '' OR c.name ILIKE '%' || p_search || '%')
    GROUP BY c.id, c.name
  )
  SELECT CASE
    WHEN p_kind = 'daily' THEN json_build_object(
      'total', (SELECT COUNT(*) FROM f_daily),
      'totals', (SELECT json_build_object(
          'net_sale', COALESCE(SUM(net_sale), 0), 'pairs', COALESCE(SUM(pairs), 0),
          'b1g1_pairs', COALESCE(SUM(b1g1_pairs), 0), 'discount', COALESCE(SUM(discount), 0),
          'invoices', COALESCE(SUM(invoices), 0), 'return_amount', COALESCE(SUM(return_amount), 0),
          'returns', COALESCE(SUM(returns), 0), 'exchanges', COALESCE(SUM(exchanges), 0),
          'claims', COALESCE(SUM(claims), 0), 'cash_in', COALESCE(SUM(cash_in), 0),
          'cash_out', COALESCE(SUM(cash_out), 0)) FROM f_daily),
      'rows', COALESCE((SELECT json_agg(t ORDER BY t.day DESC) FROM (
          SELECT * FROM f_daily ORDER BY day DESC LIMIT (SELECT l FROM lim) OFFSET (SELECT o FROM lim)) t), '[]'::json))
    WHEN p_kind = 'hourly' THEN json_build_object(
      'total', (SELECT COUNT(*) FROM f_hourly),
      'totals', json_build_object(
          'amount', (SELECT COALESCE(SUM(amount), 0) FROM f_hourly),
          'peak_hour', (SELECT h FROM f_hourly ORDER BY amount DESC, h LIMIT 1),
          'peak_amount', (SELECT amount FROM f_hourly ORDER BY amount DESC, h LIMIT 1)),
      'rows', COALESCE((SELECT json_agg(t ORDER BY t.hour) FROM (
          SELECT h AS hour, amount FROM f_hourly ORDER BY h LIMIT (SELECT l FROM lim) OFFSET (SELECT o FROM lim)) t), '[]'::json))
    ELSE json_build_object(
      'total', (SELECT COUNT(*) FROM chosen),
      'totals', (SELECT json_build_object(
          'amount', COALESCE(SUM(amount), 0), 'quantity', COALESCE(SUM(quantity), 0),
          'invoices', COALESCE(SUM(invoices), 0), 'stock', COALESCE(SUM(stock), 0)) FROM chosen),
      'rows', COALESCE((SELECT json_agg(t ORDER BY t.ord DESC, t.name) FROM (
          SELECT name, amount, quantity, invoices, stock, ord FROM chosen
          ORDER BY ord DESC, name LIMIT (SELECT l FROM lim) OFFSET (SELECT o FROM lim)) t), '[]'::json))
  END;
$function$;

GRANT EXECUTE ON FUNCTION public.branch_report_page(text, uuid, date, date, text, int, int, int, uuid) TO authenticated;

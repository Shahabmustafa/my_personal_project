-- ─────────────────────────────────────────────────────────────────────────────
-- Zakat report (Admin sidebar → Reports → Zakat) — SIRF superadmin.
--   Zakatable assets (aaj ki date par):
--     • Cash in hand: head office (latest head_office_cash_counter.net_amount)
--                     + har branch (latest branch_cash_counter.total_amount)
--     • Bank balance: sum(bank_entries.opening_balance) (live balance)
--     • Stock: branch_stock_inventory + stock_inventory (head office)
--              p_stock_basis = 'purchase' (qty × purchase_price) ya 'sale' (qty × sale_price)
--     • Receivables: customers.opening_balance (sirf positive, deleted nahi)
--   Liabilities:
--     • Company payables: companies.opening_balance (positive = hum ne dena hai)
--   Nisab / 2.5% calculation Flutter screen mein hoti hai (silver rate user daalta hai).
-- STATUS: NOT YET APPLIED — pehle Testing par run karo.
-- ─────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.zakat_report(p_stock_basis text DEFAULT 'purchase')
 RETURNS json
 LANGUAGE plpgsql
 STABLE
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_use_sale boolean := lower(coalesce(p_stock_basis, 'purchase')) = 'sale';
BEGIN
  IF NOT public.is_superadmin() THEN
    RAISE EXCEPTION 'Zakat report is available to admin only' USING ERRCODE = '42501';
  END IF;

  RETURN (
    WITH
    ho_cash AS (
      SELECT COALESCE((SELECT net_amount FROM public.head_office_cash_counter
                       ORDER BY counter_date DESC LIMIT 1), 0) AS amt
    ),
    br_cash AS (
      SELECT DISTINCT ON (c.branch_id) c.branch_id, c.total_amount AS amt
      FROM public.branch_cash_counter c
      ORDER BY c.branch_id, c.created_at DESC
    ),
    br_bank AS (
      SELECT e.branch_id, SUM(e.opening_balance) AS amt
      FROM public.bank_entries e WHERE e.deleted_at IS NULL GROUP BY e.branch_id
    ),
    br_stock AS (
      SELECT s.branch_id,
             SUM(s.quantity * CASE WHEN v_use_sale THEN s.sale_price ELSE s.purchase_price END) AS amt
      FROM public.branch_stock_inventory s
      WHERE s.quantity > 0
      GROUP BY s.branch_id
    ),
    ho_stock AS (
      SELECT COALESCE(SUM(s.quantity * CASE WHEN v_use_sale THEN s.sale_price ELSE s.purchase_price END), 0) AS amt
      FROM public.stock_inventory s WHERE s.quantity > 0 AND s.deleted_at IS NULL
    ),
    recv AS (
      SELECT COALESCE(SUM(opening_balance) FILTER (WHERE opening_balance > 0), 0) AS amt,
             COUNT(*) FILTER (WHERE opening_balance > 0) AS cnt
      FROM public.customers WHERE deleted_at IS NULL
    ),
    pay AS (
      SELECT COALESCE(SUM(opening_balance) FILTER (WHERE opening_balance > 0), 0) AS amt,
             COUNT(*) FILTER (WHERE opening_balance > 0) AS cnt
      FROM public.companies WHERE deleted_at IS NULL
    )
    SELECT json_build_object(
      'as_of', CURRENT_DATE,
      'stock_basis', CASE WHEN v_use_sale THEN 'sale' ELSE 'purchase' END,
      'head_office', json_build_object(
          'cash', (SELECT amt FROM ho_cash),
          'stock', (SELECT amt FROM ho_stock)),
      'branches', COALESCE((
        SELECT json_agg(json_build_object(
                 'name', b.branch_name,
                 'cash', COALESCE(bc.amt, 0),
                 'bank', COALESCE(bb.amt, 0),
                 'stock', COALESCE(bs.amt, 0))
               ORDER BY b.branch_name)
        FROM public.branches b
        LEFT JOIN br_cash bc ON bc.branch_id = b.id
        LEFT JOIN br_bank bb ON bb.branch_id = b.id
        LEFT JOIN br_stock bs ON bs.branch_id = b.id
        WHERE b.deleted_at IS NULL), '[]'::json),
      'receivables', json_build_object('amount', (SELECT amt FROM recv), 'count', (SELECT cnt FROM recv)),
      'payables', json_build_object('amount', (SELECT amt FROM pay), 'count', (SELECT cnt FROM pay))
    )
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.zakat_report(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.zakat_report(text) TO authenticated;

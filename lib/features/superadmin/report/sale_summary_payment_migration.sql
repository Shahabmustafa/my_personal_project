-- Sale Summary par payment filter: p_pay = 'cash' | 'card' | 'cash_card'.
-- Sirf sale invoices is se filter hoti hain (cash = sirf cash payment, card =
-- sirf card, cash_card = dono). Filter laga ho to return/exchange nahi aate.
DROP FUNCTION IF EXISTS public.sale_summary_totals(timestamptz, timestamptz, uuid, uuid, uuid);
DROP FUNCTION IF EXISTS public.sale_summary_page(timestamptz, timestamptz, uuid, integer, integer, text, uuid, uuid);

CREATE OR REPLACE FUNCTION public.invoice_pay_kind(p_invoice uuid)
RETURNS text LANGUAGE sql STABLE SET search_path TO 'public' AS $$
  SELECT CASE
    WHEN bool_or(payment_type = 'cash') AND bool_or(payment_type = 'card') THEN 'cash_card'
    WHEN bool_or(payment_type = 'card') THEN 'card'
    WHEN bool_or(payment_type = 'cash') THEN 'cash'
  END
  FROM sale_invoice_payments WHERE sale_invoice_id = p_invoice;
$$;
GRANT EXECUTE ON FUNCTION public.invoice_pay_kind(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.sale_summary_totals(
  p_start timestamptz DEFAULT NULL, p_end timestamptz DEFAULT NULL,
  p_branch uuid DEFAULT NULL, p_salesman uuid DEFAULT NULL,
  p_counter uuid DEFAULT NULL, p_pay text DEFAULT NULL)
 RETURNS json LANGUAGE sql STABLE SET search_path TO 'public'
AS $function$
  SELECT json_build_object(
    'total_sale',   COALESCE((SELECT sum(total_amount) FROM sale_invoices
                              WHERE (p_start IS NULL OR created_at >= p_start)
                                AND (p_end IS NULL OR created_at < p_end)
                                AND (p_branch IS NULL OR branch_id = p_branch)
                                AND (p_salesman IS NULL OR salesman_id = p_salesman)
                                AND (p_counter IS NULL OR COALESCE(counter_id, public.default_counter_id(branch_id)) = p_counter)
                                AND (p_pay IS NULL OR public.invoice_pay_kind(id) = p_pay)), 0),
    'invoice_count', (SELECT count(*) FROM sale_invoices
                      WHERE (p_start IS NULL OR created_at >= p_start)
                        AND (p_end IS NULL OR created_at < p_end)
                        AND (p_branch IS NULL OR branch_id = p_branch)
                        AND (p_salesman IS NULL OR salesman_id = p_salesman)
                        AND (p_counter IS NULL OR COALESCE(counter_id, public.default_counter_id(branch_id)) = p_counter)
                        AND (p_pay IS NULL OR public.invoice_pay_kind(id) = p_pay)),
    'total_return', COALESCE((SELECT sum(total_amount) FROM sale_returns
                              WHERE (p_start IS NULL OR created_at >= p_start)
                                AND (p_end IS NULL OR created_at < p_end)
                                AND (p_branch IS NULL OR branch_id = p_branch)
                                AND (p_salesman IS NULL OR salesman_id = p_salesman)
                                AND (p_counter IS NULL OR COALESCE(counter_id, public.default_counter_id(branch_id)) = p_counter)
                                AND p_pay IS NULL), 0),
    'return_count', (SELECT count(*) FROM sale_returns
                     WHERE (p_start IS NULL OR created_at >= p_start)
                       AND (p_end IS NULL OR created_at < p_end)
                       AND (p_branch IS NULL OR branch_id = p_branch)
                       AND (p_salesman IS NULL OR salesman_id = p_salesman)
                       AND (p_counter IS NULL OR COALESCE(counter_id, public.default_counter_id(branch_id)) = p_counter)
                       AND p_pay IS NULL),
    'exchange_change',   x.change,
    'exchange_received', x.received,
    'exchange_refunded', x.refunded,
    'exchange_count',    x.cnt
  )
  FROM (
    SELECT COALESCE(sum(difference_amount), 0)                                         AS change,
           COALESCE(sum(difference_amount) FILTER (WHERE difference_amount > 0), 0)    AS received,
           COALESCE(-sum(difference_amount) FILTER (WHERE difference_amount < 0), 0)   AS refunded,
           count(*)                                                                    AS cnt
    FROM sale_exchanges
    WHERE (p_start IS NULL OR created_at >= p_start)
      AND (p_end IS NULL OR created_at < p_end)
      AND (p_branch IS NULL OR branch_id = p_branch)
      AND (p_salesman IS NULL OR salesman_id = p_salesman)
      AND (p_counter IS NULL OR COALESCE(counter_id, public.default_counter_id(branch_id)) = p_counter)
      AND p_pay IS NULL
  ) x;
$function$;

CREATE OR REPLACE FUNCTION public.sale_summary_page(
  p_start timestamptz DEFAULT NULL, p_end timestamptz DEFAULT NULL,
  p_branch uuid DEFAULT NULL, p_limit integer DEFAULT 20,
  p_offset integer DEFAULT 0, p_type text DEFAULT NULL,
  p_salesman uuid DEFAULT NULL, p_counter uuid DEFAULT NULL,
  p_pay text DEFAULT NULL)
 RETURNS json LANGUAGE sql STABLE SET search_path TO 'public'
AS $function$
  SELECT COALESCE(json_agg(t ORDER BY t.created_at DESC, t.id), '[]'::json)
  FROM (
    SELECT u.type, u.id, u.number, u.created_at, u.amount,
           u.subtotal, u.discount, u.points_discount,
           b.branch_name, c.name AS customer_name,
           su.username AS salesman_name, mu.username AS manager_name
    FROM (
      (SELECT 'sale'::text AS type, i.id, i.invoice_number AS number, i.created_at,
              i.total_amount AS amount, i.branch_id, i.customer_id,
              i.salesman_id, i.manager_id, NULL::uuid AS original_invoice_id,
              i.subtotal,
              i.total_discount + COALESCE(i.invoice_discount, 0)
                - i.points_redeemed AS discount,
              i.points_redeemed::numeric AS points_discount
       FROM sale_invoices i
       WHERE (p_start IS NULL OR i.created_at >= p_start)
         AND (p_end IS NULL OR i.created_at < p_end)
         AND (p_branch IS NULL OR i.branch_id = p_branch)
         AND (p_salesman IS NULL OR i.salesman_id = p_salesman)
         AND (p_counter IS NULL OR COALESCE(i.counter_id, public.default_counter_id(i.branch_id)) = p_counter)
         AND (p_pay IS NULL OR public.invoice_pay_kind(i.id) = p_pay)
         AND (p_type IS NULL OR p_type = 'sale')
       ORDER BY i.created_at DESC, i.id LIMIT p_offset + p_limit)
      UNION ALL
      (SELECT 'return'::text, r.id, r.return_number, r.created_at,
              -r.total_amount, r.branch_id, r.customer_id,
              r.salesman_id, NULL::uuid, r.original_invoice_id,
              -r.subtotal, -r.total_discount, 0::numeric
       FROM sale_returns r
       WHERE (p_start IS NULL OR r.created_at >= p_start)
         AND (p_end IS NULL OR r.created_at < p_end)
         AND (p_branch IS NULL OR r.branch_id = p_branch)
         AND (p_salesman IS NULL OR r.salesman_id = p_salesman)
         AND (p_counter IS NULL OR COALESCE(r.counter_id, public.default_counter_id(r.branch_id)) = p_counter)
         AND p_pay IS NULL
         AND (p_type IS NULL OR p_type = 'return')
       ORDER BY r.created_at DESC, r.id LIMIT p_offset + p_limit)
      UNION ALL
      (SELECT 'exchange'::text, x.id, x.exchange_number, x.created_at,
              x.difference_amount, x.branch_id, x.customer_id,
              x.salesman_id, NULL::uuid, x.original_invoice_id,
              x.new_subtotal - x.return_subtotal,
              x.new_discount - x.return_discount, 0::numeric
       FROM sale_exchanges x
       WHERE (p_start IS NULL OR x.created_at >= p_start)
         AND (p_end IS NULL OR x.created_at < p_end)
         AND (p_branch IS NULL OR x.branch_id = p_branch)
         AND (p_salesman IS NULL OR x.salesman_id = p_salesman)
         AND (p_counter IS NULL OR COALESCE(x.counter_id, public.default_counter_id(x.branch_id)) = p_counter)
         AND p_pay IS NULL
         AND (p_type IS NULL OR p_type = 'exchange')
       ORDER BY x.created_at DESC, x.id LIMIT p_offset + p_limit)
    ) u
    LEFT JOIN branches  b ON b.id = u.branch_id
    LEFT JOIN customers c ON c.id = u.customer_id
    LEFT JOIN employee_salary se ON se.id = u.salesman_id
    LEFT JOIN users su ON su.id = se.user_id
    LEFT JOIN employee_salary me ON me.id = CASE
        WHEN u.type = 'sale' THEN u.manager_id
        ELSE public.return_manager_salary_id(u.original_invoice_id, u.branch_id)
      END
    LEFT JOIN users mu ON mu.id = me.user_id
    ORDER BY u.created_at DESC, u.id
    LIMIT p_limit OFFSET p_offset
  ) t;
$function$;

GRANT EXECUTE ON FUNCTION public.sale_summary_totals(timestamptz, timestamptz, uuid, uuid, uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sale_summary_page(timestamptz, timestamptz, uuid, integer, integer, text, uuid, uuid, text) TO authenticated;
NOTIFY pgrst, 'reload schema';

-- Sale Summary list mein salesman, manager, sub total, discount aur points.
-- Har row par: subtotal - discount - points_discount = total (amount).
-- Return ke discount mein us ke hisse ke points pehle se shamil hote hain.
-- Return/exchange par manager_id save nahi hota, is liye wahi rule jo salary
-- trigger use karta hai (return_manager_salary_id): original invoice ka
-- manager, invoice na ho to branch ka manager.
-- Ye sale_summary_page ki taza definition hai (pagination + type filter).
CREATE OR REPLACE FUNCTION public.sale_summary_page(
  p_start timestamptz DEFAULT NULL,
  p_end timestamptz DEFAULT NULL,
  p_branch uuid DEFAULT NULL,
  p_limit integer DEFAULT 20,
  p_offset integer DEFAULT 0,
  p_type text DEFAULT NULL
)
 RETURNS json
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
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
         AND (p_type IS NULL OR p_type = 'exchange')
       ORDER BY x.created_at DESC, x.id LIMIT p_offset + p_limit)
    ) u
    LEFT JOIN branches  b ON b.id = u.branch_id
    LEFT JOIN customers c ON c.id = u.customer_id
    -- salesman_id / manager_id employee_salary ki id hain; naam users se.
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

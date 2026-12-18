-- ─────────────────────────────────────────────────────────────────────────────
-- branch_stock_group_report: naya column purchase_value (quantity × purchase_price)
-- — Stock Report ke "Purchase Value" card + column ke liye. Purane columns same,
-- naya column aakhir mein.
-- STATUS (2026-12-16): applied to Testing + Production.
-- ─────────────────────────────────────────────────────────────────────────────

DROP FUNCTION IF EXISTS public.branch_stock_group_report(uuid);

CREATE FUNCTION public.branch_stock_group_report(p_branch_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(branch_id uuid, branch_name text, brand_id uuid, category_id uuid,
               brand_name text, category_name text, articles integer, skus integer,
               pairs bigint, stock_value numeric, low_skus integer, out_skus integer,
               discount_skus integer, b1g1_skus integer, purchase_value numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT s.branch_id, b.branch_name, s.brand_id, s.category_id,
           s.brand_name, s.category_name,
           count(DISTINCT s.product_id)::int,
           count(*)::int,
           COALESCE(sum(s.quantity), 0)::bigint,
           COALESCE(sum(s.quantity * s.sale_price), 0),
           (count(*) FILTER (WHERE s.quantity >= 1 AND s.quantity < 5))::int,
           (count(*) FILTER (WHERE s.quantity <= 0))::int,
           (count(*) FILTER (WHERE s.discount > 0))::int,
           (count(*) FILTER (WHERE x.id IS NOT NULL))::int,
           COALESCE(sum(s.quantity * s.purchase_price), 0)
    FROM public.v_branch_stock s
    JOIN public.branches b ON b.id = s.branch_id
    LEFT JOIN public.v_branch_stock_b1g1 x ON x.id = s.id
    WHERE p_branch_id IS NULL OR s.branch_id = p_branch_id
    GROUP BY s.branch_id, b.branch_name, s.brand_id, s.category_id,
             s.brand_name, s.category_name
    ORDER BY b.branch_name, s.brand_name, s.category_name;
$function$;

REVOKE ALL ON FUNCTION public.branch_stock_group_report(uuid) FROM anon, service_role;
GRANT EXECUTE ON FUNCTION public.branch_stock_group_report(uuid) TO authenticated;

-- Stock Inventory "Edit": size / color / brand / category / type / company
-- badalne par wohi change us stock entry ke har record mein ek transaction
-- mein lag jata hai (head office stock, branch stock, branch assignments,
-- branch->branch transfers aur returns). Sab tables stock_id se linked hain.
-- Purchase invoice/return items bhi stock_id se; sale invoice/return, claims
-- aur exchange items (jinme stock_id nahi) purani combination se match hote hain.

CREATE OR REPLACE FUNCTION public.update_stock_attributes(
  p_stock_id    uuid,
  p_size_id     uuid,
  p_color_id    uuid,
  p_brand_id    uuid,
  p_category_id uuid,
  p_type_id     uuid,
  p_company_id  uuid DEFAULT NULL
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  o stock_inventory%ROWTYPE;
BEGIN
  IF NOT public.can_manage_catalog() THEN
    RAISE EXCEPTION 'You are not allowed to edit stock' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO o FROM stock_inventory WHERE id = p_stock_id AND deleted_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Stock entry not found' USING ERRCODE = 'P0002';
  END IF;

  -- Same article ki yehi combination pehle se maujood ho to rok do.
  IF EXISTS (
    SELECT 1 FROM stock_inventory s
    JOIN stock_inventory me ON me.id = p_stock_id
    WHERE s.id <> p_stock_id AND s.deleted_at IS NULL
      AND s.product_id = me.product_id
      AND s.size_id = p_size_id AND s.color_id = p_color_id
      AND s.type_id = p_type_id AND s.category_id = p_category_id
      AND s.brand_id = p_brand_id
  ) THEN
    RAISE EXCEPTION 'This article already has a stock entry with the same size, color, type, category and brand'
      USING ERRCODE = '23505';
  END IF;

  UPDATE stock_inventory
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id, company_id = p_company_id
   WHERE id = p_stock_id;

  UPDATE branch_stock_inventory
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE stock_id = p_stock_id;

  UPDATE assign_stock_to_branch_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE stock_id = p_stock_id;

  UPDATE branch_stock_return_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE stock_id = p_stock_id;

  UPDATE branch_return_to_warehouse_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE stock_id = p_stock_id;

  UPDATE purchase_invoice_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE stock_id = p_stock_id;

  UPDATE purchase_return_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE stock_id = p_stock_id;

  UPDATE sale_invoice_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE product_id = o.product_id AND size_id = o.size_id AND color_id = o.color_id
     AND type_id = o.type_id AND category_id = o.category_id AND brand_id = o.brand_id;

  UPDATE sale_return_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE product_id = o.product_id AND size_id = o.size_id AND color_id = o.color_id
     AND type_id = o.type_id AND category_id = o.category_id AND brand_id = o.brand_id;

  UPDATE sale_claims
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE product_id = o.product_id AND size_id = o.size_id AND color_id = o.color_id
     AND type_id = o.type_id AND category_id = o.category_id AND brand_id = o.brand_id;

  UPDATE sale_exchange_new_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE product_id = o.product_id AND size_id = o.size_id AND color_id = o.color_id
     AND type_id = o.type_id AND category_id = o.category_id AND brand_id = o.brand_id;

  UPDATE sale_exchange_return_items
     SET size_id = p_size_id, color_id = p_color_id, brand_id = p_brand_id,
         category_id = p_category_id, type_id = p_type_id
   WHERE product_id = o.product_id AND size_id = o.size_id AND color_id = o.color_id
     AND type_id = o.type_id AND category_id = o.category_id AND brand_id = o.brand_id;
END;
$$;

REVOKE ALL ON FUNCTION public.update_stock_attributes(uuid,uuid,uuid,uuid,uuid,uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_stock_attributes(uuid,uuid,uuid,uuid,uuid,uuid,uuid) TO authenticated;
NOTIFY pgrst, 'reload schema';

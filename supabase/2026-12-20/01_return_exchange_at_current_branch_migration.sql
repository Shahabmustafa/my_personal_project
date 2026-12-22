-- Return / exchange us branch mein jahan customer wapis aaya.
--
-- Pehle: Branch A ki invoice Branch B par return ho to stock aur cash A ko
-- jate the. Ab: return/exchange row ka branch_id = jis branch par return hua
-- (B). Cash counter triggers pehle se branch_id use karte hain, is liye B ka
-- counter badalta hai.
--
-- Stock: items ka branch_stock_id original invoice ki branch (A) ki inventory
-- row ko point karta hai. Ye BEFORE INSERT trigger usay B ki row (same
-- stock_id) se replace kar deta hai; B ke paas wo row na ho to qty 0 ke sath
-- bana deta hai. Phir purane AFTER triggers B ki row mein quantity add karte hain.

CREATE OR REPLACE FUNCTION public.remap_return_item_to_row_branch()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $$
DECLARE
    v_src public.branch_stock_inventory%ROWTYPE;
    v_dst uuid;
BEGIN
    SELECT * INTO v_src FROM public.branch_stock_inventory WHERE id = NEW.branch_stock_id;
    IF NOT FOUND OR v_src.branch_id = NEW.branch_id THEN
        RETURN NEW;
    END IF;

    SELECT id INTO v_dst
    FROM public.branch_stock_inventory
    WHERE branch_id = NEW.branch_id AND stock_id = v_src.stock_id;

    IF v_dst IS NULL THEN
        INSERT INTO public.branch_stock_inventory (
            branch_id, stock_id, barcode, product_id, size_id, color_id,
            brand_id, category_id, type_id, quantity, sale_price,
            purchase_price, discount_pct, discount
        ) VALUES (
            NEW.branch_id, v_src.stock_id, v_src.barcode, v_src.product_id,
            v_src.size_id, v_src.color_id, v_src.brand_id, v_src.category_id,
            v_src.type_id, 0, v_src.sale_price, v_src.purchase_price,
            v_src.discount_pct, v_src.discount
        )
        ON CONFLICT (branch_id, stock_id) DO UPDATE SET updated_at = now()
        RETURNING id INTO v_dst;
    END IF;

    NEW.branch_stock_id := v_dst;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_remap_return_item_branch ON public.sale_return_items;
CREATE TRIGGER trg_remap_return_item_branch
BEFORE INSERT ON public.sale_return_items
FOR EACH ROW EXECUTE FUNCTION public.remap_return_item_to_row_branch();

DROP TRIGGER IF EXISTS trg_remap_exchange_return_item_branch ON public.sale_exchange_return_items;
CREATE TRIGGER trg_remap_exchange_return_item_branch
BEFORE INSERT ON public.sale_exchange_return_items
FOR EACH ROW EXECUTE FUNCTION public.remap_return_item_to_row_branch();

NOTIFY pgrst, 'reload schema';

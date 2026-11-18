-- Head office stock entry (stock_inventory) tab tak delete na ho jab tak us mein
-- quantity ho ya wo kisi purchase / return / assign / branch stock mein use ho chuki ho.
-- (stock_inventory par koi foreign key nahi, is liye database khud nahi rokta tha.)
CREATE OR REPLACE FUNCTION public.stock_inventory_delete_guard()
RETURNS trigger AS $$
BEGIN
  IF OLD.quantity > 0 THEN
    RAISE EXCEPTION 'This stock entry still has % pair(s) in stock and cannot be deleted', OLD.quantity
      USING ERRCODE = '23503';
  END IF;
  IF EXISTS (SELECT 1 FROM public.purchase_invoice_items WHERE stock_id = OLD.id) THEN
    RAISE EXCEPTION 'This stock entry is used in purchase invoices and cannot be deleted'
      USING ERRCODE = '23503';
  END IF;
  IF EXISTS (SELECT 1 FROM public.purchase_return_items WHERE stock_id = OLD.id) THEN
    RAISE EXCEPTION 'This stock entry is used in purchase returns and cannot be deleted'
      USING ERRCODE = '23503';
  END IF;
  IF EXISTS (SELECT 1 FROM public.assign_stock_to_branch_items WHERE stock_id = OLD.id) THEN
    RAISE EXCEPTION 'This stock entry is used in stock assigned to branches and cannot be deleted'
      USING ERRCODE = '23503';
  END IF;
  IF EXISTS (SELECT 1 FROM public.branch_stock_inventory WHERE stock_id = OLD.id) THEN
    RAISE EXCEPTION 'This stock entry is used in branch stock and cannot be deleted'
      USING ERRCODE = '23503';
  END IF;
  IF EXISTS (SELECT 1 FROM public.branch_stock_return_items WHERE stock_id = OLD.id)
     OR EXISTS (SELECT 1 FROM public.branch_return_to_warehouse_items WHERE stock_id = OLD.id) THEN
    RAISE EXCEPTION 'This stock entry is used in branch stock returns and cannot be deleted'
      USING ERRCODE = '23503';
  END IF;
  RETURN OLD;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS stock_inventory_delete_guard ON public.stock_inventory;
CREATE TRIGGER stock_inventory_delete_guard
  BEFORE DELETE ON public.stock_inventory
  FOR EACH ROW EXECUTE FUNCTION public.stock_inventory_delete_guard();

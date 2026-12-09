-- Head office Stock Inventory se article par discount: head office stock aur
-- har branch ke stock (saare sizes / colors) par ek saath lagta hai, aur jin
-- branches mein woh article hai unko notification jati hai.
-- Pehle TESTING project ke SQL editor mein chalayein, phir production.

CREATE TABLE IF NOT EXISTS public.discount_notifications (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  branch_id  uuid NOT NULL REFERENCES public.branches(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  discount   numeric(5,2) NOT NULL,
  message    text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.discount_notifications ENABLE ROW LEVEL SECURITY;
-- Iske baghair branch user na table parh sakta hai na realtime message milta hai.
GRANT SELECT ON public.discount_notifications TO authenticated;
DROP POLICY IF EXISTS branch_read ON public.discount_notifications;
-- Sirf padhna; rows sirf neeche wala function likhta hai.
CREATE POLICY branch_read ON public.discount_notifications
  FOR SELECT TO authenticated USING (public.can_access_branch(branch_id));

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname = 'supabase_realtime' AND tablename = 'discount_notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.discount_notifications;
  END IF;
END $$;

-- Lautata hai: kitni branches ko notification gayi.
CREATE OR REPLACE FUNCTION public.apply_article_discount(
  p_product_id uuid,
  p_discount   numeric
) RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_name  text;
  v_count integer;
BEGIN
  IF NOT public.can_manage_catalog() THEN
    RAISE EXCEPTION 'You are not allowed to change discounts' USING ERRCODE = '42501';
  END IF;
  IF p_discount IS NULL OR p_discount < 0 OR p_discount > 100 THEN
    RAISE EXCEPTION 'Discount must be between 0 and 100' USING ERRCODE = '22023';
  END IF;

  SELECT article_name INTO v_name FROM products WHERE id = p_product_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Article not found' USING ERRCODE = 'P0002';
  END IF;

  UPDATE stock_inventory SET discount = p_discount
   WHERE product_id = p_product_id AND deleted_at IS NULL;

  UPDATE branch_stock_inventory SET discount = p_discount
   WHERE product_id = p_product_id;

  -- Raaste mein pending assignments, taake accept par purana discount na aaye.
  UPDATE assign_stock_to_branch_items i SET discount = p_discount
    FROM assign_stock_to_branch a, stock_inventory s
   WHERE a.id = i.assignment_id AND a.status = 'pending'
     AND s.id = i.stock_id AND s.product_id = p_product_id;

  INSERT INTO discount_notifications (branch_id, product_id, discount, message)
  SELECT DISTINCT b.branch_id, p_product_id, p_discount,
         CASE WHEN p_discount = 0 THEN 'Discount removed from ' || v_name
              ELSE trim_scale(p_discount)::text || '% discount applied on ' || v_name
         END
    FROM branch_stock_inventory b
   WHERE b.product_id = p_product_id;
  GET DIAGNOSTICS v_count = ROW_COUNT;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.apply_article_discount(uuid, numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.apply_article_discount(uuid, numeric) TO authenticated;

-- Branch mein article pehli baar aaye (assign / transfer) to head office wala
-- discount saath aaye.
CREATE OR REPLACE FUNCTION public.copy_discount_to_branch_stock() RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  NEW.discount := COALESCE(
    (SELECT discount FROM stock_inventory WHERE id = NEW.stock_id), NEW.discount);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS branch_stock_copy_discount ON public.branch_stock_inventory;
CREATE TRIGGER branch_stock_copy_discount
  BEFORE INSERT ON public.branch_stock_inventory
  FOR EACH ROW EXECUTE FUNCTION public.copy_discount_to_branch_stock();

NOTIFY pgrst, 'reload schema';

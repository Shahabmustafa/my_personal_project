-- Exchange mein mili hui item (sale_exchange_new_items) ko agle exchange mein
-- wapas karne ke liye: return item ab invoice item YA pichle exchange ki new item se juri.
-- (Pehle: customer dobara aaye aur naya item badalna chahe to koi raasta nahi tha,
--  kyunke naya item kisi sale invoice ka hissa nahi hota.)
-- STATUS (2026-11-19): applied to LIVE database.
ALTER TABLE public.sale_exchange_return_items
  ADD COLUMN IF NOT EXISTS original_exchange_new_item_id UUID
  REFERENCES public.sale_exchange_new_items(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS sale_exchange_return_items_orig_new_idx
  ON public.sale_exchange_return_items (original_exchange_new_item_id);

-- Sale Claim ab invoice ke bina: branch apne stock se article chunta hai.
--  * sale_invoice_id / sale_invoice_item_id / sale_date optional
--  * counter_id: claim kis counter ke manager ne banaya (counter-wise dikhane ke liye)
--  * validation: invoice wali claim pehle jaisi; stock wali claim par branch stock
--    (pending claims ko minus karke) kafi hona chahiye.
ALTER TABLE public.sale_claims ALTER COLUMN sale_invoice_id DROP NOT NULL;
ALTER TABLE public.sale_claims ALTER COLUMN sale_invoice_item_id DROP NOT NULL;
ALTER TABLE public.sale_claims ALTER COLUMN sale_date DROP NOT NULL;
ALTER TABLE public.sale_claims ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);
CREATE INDEX IF NOT EXISTS idx_sale_claims_counter ON public.sale_claims (branch_id, counter_id);

-- Purane (invoice wale) claims ka counter invoice se.
UPDATE public.sale_claims c
SET counter_id = i.counter_id
FROM public.sale_invoices i
WHERE i.id = c.sale_invoice_id AND c.counter_id IS NULL;

CREATE OR REPLACE FUNCTION public.validate_sale_claim()
RETURNS TRIGGER AS $$
DECLARE
    v_sold     INTEGER;
    v_branch   UUID;
    v_claimed  INTEGER;
    v_stock    INTEGER;
    v_pending  INTEGER;
BEGIN
    IF NEW.sale_invoice_item_id IS NULL THEN
        -- Stock se claim: stock usi branch ka ho aur quantity kafi ho.
        SELECT quantity INTO v_stock
        FROM public.branch_stock_inventory
        WHERE id = NEW.branch_stock_id AND branch_id = NEW.branch_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Stock item not found in this branch';
        END IF;

        SELECT COALESCE(SUM(quantity), 0) INTO v_pending
        FROM public.sale_claims
        WHERE branch_stock_id = NEW.branch_stock_id AND status = 'pending';

        IF v_pending + NEW.quantity > v_stock THEN
            RAISE EXCEPTION 'Claim quantity exceeds branch stock (stock %, pending claims %)',
                v_stock, v_pending;
        END IF;
        RETURN NEW;
    END IF;

    SELECT i.quantity, i.branch_id
    INTO v_sold, v_branch
    FROM public.sale_invoice_items i
    WHERE i.id = NEW.sale_invoice_item_id
      AND i.sale_invoice_id = NEW.sale_invoice_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invoice item not found on this invoice';
    END IF;

    IF v_branch <> NEW.branch_id THEN
        RAISE EXCEPTION 'Invoice item does not belong to this branch';
    END IF;

    SELECT COALESCE(SUM(quantity), 0) INTO v_claimed
    FROM public.sale_claims
    WHERE sale_invoice_item_id = NEW.sale_invoice_item_id
      AND status IN ('pending', 'approved');

    IF v_claimed + NEW.quantity > v_sold THEN
        RAISE EXCEPTION 'Claim quantity exceeds sold quantity (sold %, already claimed %)',
            v_sold, v_claimed;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

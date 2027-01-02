-- Card sale ab counter ke "Total Amount" (cash in hand) mein add nahi hota.
-- card_sale aur total_sale pehle ki tarah update hote hain.

CREATE OR REPLACE FUNCTION public.sync_payment_to_cash_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE r uuid;
BEGIN
  IF TG_OP IN ('UPDATE','DELETE') THEN
    r := public.cc_row(OLD.branch_id, OLD.counter_id, OLD.created_at);
    IF OLD.payment_type = 'cash' THEN
      UPDATE public.branch_cash_counter SET cash_sale = cash_sale - OLD.amount, total_sale = total_sale - OLD.amount, total_amount = total_amount - OLD.amount WHERE id = r;
    ELSE
      UPDATE public.branch_cash_counter SET card_sale = card_sale - OLD.amount, total_sale = total_sale - OLD.amount WHERE id = r;
    END IF;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') THEN
    r := public.cc_row(NEW.branch_id, NEW.counter_id, NEW.created_at);
    IF NEW.payment_type = 'cash' THEN
      UPDATE public.branch_cash_counter SET cash_sale = cash_sale + NEW.amount, total_sale = total_sale + NEW.amount, total_amount = total_amount + NEW.amount WHERE id = r;
    ELSE
      UPDATE public.branch_cash_counter SET card_sale = card_sale + NEW.amount, total_sale = total_sale + NEW.amount WHERE id = r;
    END IF;
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;

-- Backfill: total_amount carry-forward hota hai, isliye har row se us counter
-- ki ab tak ki cumulative card_sale minus karo.
UPDATE public.branch_cash_counter t
SET total_amount = t.total_amount - c.cum_card
FROM (
  SELECT id,
         SUM(card_sale) OVER (
           PARTITION BY COALESCE(counter_id, branch_id)
           ORDER BY created_at, id
         ) AS cum_card
  FROM public.branch_cash_counter
) c
WHERE t.id = c.id AND c.cum_card <> 0;

-- Return / exchange ka paisa us counter mein jaye jis ke manager ne wo kiya
-- (paisa usi ke galle se nikalta / usi mein aata hai), purani invoice wale
-- counter mein nahi. Cashier kisi counter ka manager na ho (admin, ya doosri
-- branch) to counter_id NULL rehta hai aur fill_payment_counter() pehle ki
-- tarah invoice ka counter leta hai.
-- branch_counters_migration.sql ke BAAD chalayein.

CREATE OR REPLACE FUNCTION public.fill_return_exchange_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
BEGIN
  IF NEW.counter_id IS NULL THEN
    SELECT id INTO NEW.counter_id FROM branch_counters
     WHERE manager_id = NEW.cashier_id AND branch_id = NEW.branch_id AND deleted_at IS NULL
     LIMIT 1;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_fill_document_counter ON public.sale_returns;
CREATE TRIGGER trg_fill_document_counter BEFORE INSERT ON public.sale_returns
  FOR EACH ROW EXECUTE FUNCTION public.fill_return_exchange_counter();

DROP TRIGGER IF EXISTS trg_fill_document_counter ON public.sale_exchanges;
CREATE TRIGGER trg_fill_document_counter BEFORE INSERT ON public.sale_exchanges
  FOR EACH ROW EXECUTE FUNCTION public.fill_return_exchange_counter();

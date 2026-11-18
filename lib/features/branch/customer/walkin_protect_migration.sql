-- "Walk-in Customer" (is_walkin = true, branch_id NULL) ek system row hai jo har
-- naye Sale Invoice / Sale Return par default customer banta hai. Delete na ho.
-- (2026-11-18: data wipe mein ye row ud gayi thi, backup se wapas ki gayi.)
CREATE OR REPLACE FUNCTION public.customers_protect_walkin()
RETURNS trigger AS $$
BEGIN
  IF OLD.is_walkin THEN
    RAISE EXCEPTION 'The Walk-in Customer is a system customer and cannot be deleted';
  END IF;
  RETURN OLD;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS customers_protect_walkin ON public.customers;
CREATE TRIGGER customers_protect_walkin
  BEFORE DELETE ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.customers_protect_walkin();

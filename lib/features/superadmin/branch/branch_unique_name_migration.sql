-- Same naam ki doosri branch na ban sake (case / extra spaces ignore).
-- Trigger (unique index nahi) taake pehle se maujood duplicates se na takraye —
-- sirf naye insert aur branch_name ke update par check hota hai.
CREATE OR REPLACE FUNCTION public.branches_name_unique_check()
RETURNS trigger AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.branches b
    WHERE b.id <> NEW.id
      AND lower(regexp_replace(trim(b.branch_name), '\s+', ' ', 'g'))
        = lower(regexp_replace(trim(NEW.branch_name), '\s+', ' ', 'g'))
  ) THEN
    RAISE EXCEPTION 'A branch named "%" already exists', trim(NEW.branch_name)
      USING ERRCODE = '23505';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS branches_name_unique ON public.branches;
CREATE TRIGGER branches_name_unique
  BEFORE INSERT OR UPDATE OF branch_name ON public.branches
  FOR EACH ROW EXECUTE FUNCTION public.branches_name_unique_check();

-- Size delete tab tak nahi jab tak wo kisi Size Group mein ho.
-- (size_groups.size_ids ek plain uuid[] column hai, foreign key nahi — is liye
-- pehle delete hone par group mein "bhoot" ids reh jati thin.)
CREATE OR REPLACE FUNCTION public.sizes_delete_guard()
RETURNS trigger AS $$
DECLARE
  v_groups text;
BEGIN
  SELECT string_agg(name, ', ' ORDER BY name) INTO v_groups
  FROM public.size_groups
  WHERE OLD.id = ANY (size_ids);

  IF v_groups IS NOT NULL THEN
    RAISE EXCEPTION 'This size is used in size group(s): %. Remove it from the group first.', v_groups;
  END IF;
  RETURN OLD;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS sizes_delete_guard ON public.sizes;
CREATE TRIGGER sizes_delete_guard
  BEFORE DELETE ON public.sizes
  FOR EACH ROW EXECUTE FUNCTION public.sizes_delete_guard();

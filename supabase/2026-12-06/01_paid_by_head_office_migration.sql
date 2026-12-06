-- Head office jab kisi branch ka expense add karta hai:
--   * paisa HEAD OFFICE cash counter se cut hota hai (branch ka counter nahi),
--   * entry branch ki expense list mein dikhti hai, "Paid by Head Office" ke sath.
-- Sirf superadmin ye flag laga sakta hai; branch user in entries ko edit/delete
-- nahi kar sakta.

ALTER TABLE public.expense_entries
  ADD COLUMN IF NOT EXISTS paid_by_head_office boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS head_office_cash_counter_id uuid
    REFERENCES public.head_office_cash_counter(id) ON DELETE SET NULL;

-- Branch cash counter wala purana trigger HO-paid entries ko ignore kare.
CREATE OR REPLACE FUNCTION public.sync_expense_to_cash_counter()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
    v_branch_id UUID;
    v_today_id  UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.paid_by_head_office THEN RETURN OLD; END IF;
    ELSIF NEW.paid_by_head_office THEN
        RETURN NEW;
    END IF;

    v_branch_id := COALESCE(NEW.branch_id, OLD.branch_id);

    SELECT id INTO v_today_id
    FROM public.branch_cash_counter
    WHERE branch_id = v_branch_id
    ORDER BY created_at DESC
    LIMIT 1;

    IF TG_OP = 'INSERT' THEN
        UPDATE public.branch_cash_counter
        SET expense = expense + NEW.amount
        WHERE id = NEW.branch_cash_counter_id;

        UPDATE public.branch_cash_counter
        SET total_amount = total_amount - NEW.amount
        WHERE id = v_today_id;

    ELSIF TG_OP = 'UPDATE' AND OLD.deleted_at IS NOT NULL THEN
        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' AND NEW.deleted_at IS NOT NULL THEN
        UPDATE public.branch_cash_counter
        SET expense = expense - OLD.amount
        WHERE id = OLD.branch_cash_counter_id;

        UPDATE public.branch_cash_counter
        SET total_amount = total_amount + OLD.amount
        WHERE id = v_today_id;

    ELSIF TG_OP = 'UPDATE' THEN
        UPDATE public.branch_cash_counter
        SET expense = expense - OLD.amount
        WHERE id = OLD.branch_cash_counter_id;

        UPDATE public.branch_cash_counter
        SET expense = expense + NEW.amount
        WHERE id = NEW.branch_cash_counter_id;

        UPDATE public.branch_cash_counter
        SET total_amount = total_amount + OLD.amount - NEW.amount
        WHERE id = v_today_id;

    ELSIF TG_OP = 'DELETE' THEN
        UPDATE public.branch_cash_counter
        SET expense = expense - OLD.amount
        WHERE id = OLD.branch_cash_counter_id;

        UPDATE public.branch_cash_counter
        SET total_amount = total_amount + OLD.amount
        WHERE id = v_today_id;
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$function$;

-- BEFORE: sirf superadmin flag laga/badal sakta hai; HO counter id set hoti hai.
CREATE OR REPLACE FUNCTION public.guard_ho_paid_expense()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.paid_by_head_office THEN
      IF NOT public.is_superadmin() THEN
        RAISE EXCEPTION 'Only head office can add an expense paid by head office' USING ERRCODE = '42501';
      END IF;
      NEW.head_office_cash_counter_id := (public.get_or_create_ho_counter()).id;
    END IF;
    RETURN NEW;
  END IF;

  -- UPDATE
  IF OLD.paid_by_head_office AND NOT public.is_superadmin() THEN
    RAISE EXCEPTION 'This expense was paid by head office; only head office can change it' USING ERRCODE = '42501';
  END IF;
  IF NEW.paid_by_head_office IS DISTINCT FROM OLD.paid_by_head_office THEN
    RAISE EXCEPTION 'Paid-by-head-office cannot be changed' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$function$;

-- AFTER: HO cash counter mein cut / adjust / refund.
CREATE OR REPLACE FUNCTION public.sync_ho_paid_expense()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_today public.head_office_cash_counter;
  v_delta numeric := 0;
  v_orig  uuid;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NOT NEW.paid_by_head_office THEN RETURN NEW; END IF;
    v_delta := NEW.amount; v_orig := NEW.head_office_cash_counter_id;
  ELSIF TG_OP = 'UPDATE' THEN
    IF NOT OLD.paid_by_head_office OR OLD.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
    v_orig := OLD.head_office_cash_counter_id;
    IF NEW.deleted_at IS NOT NULL THEN
      v_delta := -OLD.amount;
    ELSE
      v_delta := NEW.amount - OLD.amount;
    END IF;
  ELSE -- DELETE
    IF NOT OLD.paid_by_head_office OR OLD.deleted_at IS NOT NULL THEN RETURN OLD; END IF;
    v_delta := -OLD.amount; v_orig := OLD.head_office_cash_counter_id;
  END IF;

  IF v_delta = 0 THEN RETURN COALESCE(NEW, OLD); END IF;

  v_today := public.get_or_create_ho_counter();
  SELECT * INTO v_today FROM public.head_office_cash_counter WHERE id = v_today.id FOR UPDATE;

  IF v_delta > 0 AND v_delta > v_today.net_amount THEN
    RAISE EXCEPTION 'Not enough cash in hand at head office (Rs. %)', v_today.net_amount;
  END IF;

  UPDATE public.head_office_cash_counter
     SET net_amount = net_amount - v_delta
   WHERE id = v_today.id;
  UPDATE public.head_office_cash_counter
     SET expense = expense + v_delta
   WHERE id = COALESCE(v_orig, v_today.id);

  RETURN COALESCE(NEW, OLD);
END;
$function$;

DROP TRIGGER IF EXISTS trg_guard_ho_paid_expense ON public.expense_entries;
CREATE TRIGGER trg_guard_ho_paid_expense
  BEFORE INSERT OR UPDATE ON public.expense_entries
  FOR EACH ROW EXECUTE FUNCTION public.guard_ho_paid_expense();

DROP TRIGGER IF EXISTS trg_sync_ho_paid_expense ON public.expense_entries;
CREATE TRIGGER trg_sync_ho_paid_expense
  AFTER INSERT OR UPDATE OR DELETE ON public.expense_entries
  FOR EACH ROW EXECUTE FUNCTION public.sync_ho_paid_expense();

NOTIFY pgrst, 'reload schema';

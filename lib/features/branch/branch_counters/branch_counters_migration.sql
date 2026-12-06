-- ============================================================================
-- Branch counters: ek branch ke 2 counters, har counter ka apna manager aur
-- apna cash counter (branch_cash_counter ki rozana row ab counter ke hisab se).
-- Jis document par counter_id set na ho woh branch ke default (sabse purane)
-- counter mein jata hai, is liye purana flow nahi tootta.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.branch_counters (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  branch_id  uuid NOT NULL REFERENCES public.branches(id) ON DELETE CASCADE,
  name       text NOT NULL,
  manager_id uuid REFERENCES public.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz
);
CREATE UNIQUE INDEX IF NOT EXISTS branch_counters_manager_uq
  ON public.branch_counters (manager_id) WHERE deleted_at IS NULL AND manager_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS branch_counters_name_uq
  ON public.branch_counters (branch_id, lower(name)) WHERE deleted_at IS NULL;

DROP TRIGGER IF EXISTS branch_counters_updated_at ON public.branch_counters;
CREATE TRIGGER branch_counters_updated_at BEFORE UPDATE ON public.branch_counters
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

ALTER TABLE public.branch_counters ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS read_all ON public.branch_counters;
CREATE POLICY read_all ON public.branch_counters FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS superadmin_write ON public.branch_counters;
CREATE POLICY superadmin_write ON public.branch_counters FOR ALL TO authenticated
  USING (public.is_superadmin()) WITH CHECK (public.is_superadmin());
GRANT SELECT, INSERT, UPDATE, DELETE ON public.branch_counters TO authenticated;

-- Manager counter ke branch ka hi hona chahiye.
CREATE OR REPLACE FUNCTION public.check_counter_manager()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
BEGIN
  IF NEW.manager_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = NEW.manager_id AND role = 'manager') THEN
      RAISE EXCEPTION 'Selected user is not a manager';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM user_branches WHERE user_id = NEW.manager_id AND branch_id = NEW.branch_id) THEN
      RAISE EXCEPTION 'This manager is not assigned to the counter''s branch';
    END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_check_counter_manager ON public.branch_counters;
CREATE TRIGGER trg_check_counter_manager BEFORE INSERT OR UPDATE OF manager_id, branch_id ON public.branch_counters
  FOR EACH ROW EXECUTE FUNCTION public.check_counter_manager();

-- Ek branch mein max 2 managers (pehle 1 tha).
CREATE OR REPLACE FUNCTION public.enforce_one_manager_per_branch_on_assign()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
declare v_role text;
begin
  select role into v_role from public.users where id = new.user_id;
  if v_role = 'manager' and (
    select count(*) from public.user_branches ub join public.users u on u.id = ub.user_id
    where ub.branch_id = new.branch_id and u.role = 'manager' and ub.user_id <> new.user_id
  ) >= 2 then
    raise exception 'This branch already has 2 managers. A branch can have at most 2 managers.';
  end if;
  return new;
end $$;

CREATE OR REPLACE FUNCTION public.enforce_one_manager_per_branch_on_role()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
begin
  if new.role = 'manager' and old.role is distinct from 'manager' and exists (
    select 1 from public.user_branches mine
    where mine.user_id = new.id
      and (
        select count(*) from public.user_branches other join public.users u on u.id = other.user_id
        where other.branch_id = mine.branch_id and other.user_id <> new.id and u.role = 'manager'
      ) >= 2
  ) then
    raise exception 'This branch already has 2 managers. A branch can have at most 2 managers.';
  end if;
  return new;
end $$;

-- ── Cash counter ko counter se jodo ────────────────────────────────────────
ALTER TABLE public.branch_cash_counter
  ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id) ON DELETE RESTRICT;

INSERT INTO public.branch_counters (branch_id, name)
SELECT b.id, 'Counter 1'
FROM public.branches b
WHERE b.deleted_at IS NULL
  AND NOT EXISTS (SELECT 1 FROM public.branch_counters c WHERE c.branch_id = b.id AND c.deleted_at IS NULL);

-- Branch ke maujooda manager ko pehle counter par laga do (ek manager sirf ek counter).
WITH cand AS (
  SELECT DISTINCT ON (ub.user_id) c.id AS counter_id, ub.user_id
  FROM public.branch_counters c
  JOIN public.user_branches ub ON ub.branch_id = c.branch_id
  JOIN public.users u ON u.id = ub.user_id AND u.role = 'manager'
  WHERE c.manager_id IS NULL AND c.deleted_at IS NULL
  ORDER BY ub.user_id, c.created_at
), one AS (
  SELECT DISTINCT ON (counter_id) counter_id, user_id FROM cand ORDER BY counter_id, user_id
)
UPDATE public.branch_counters c SET manager_id = one.user_id FROM one WHERE c.id = one.counter_id;

UPDATE public.branch_cash_counter cc
   SET counter_id = (SELECT c.id FROM public.branch_counters c
                      WHERE c.branch_id = cc.branch_id AND c.deleted_at IS NULL
                      ORDER BY c.created_at, c.id LIMIT 1)
 WHERE cc.counter_id IS NULL;

CREATE INDEX IF NOT EXISTS idx_bcc_counter_created ON public.branch_cash_counter (counter_id, created_at DESC);

-- Documents par counter_id (null = branch ka default counter).
ALTER TABLE public.sale_invoices          ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);
ALTER TABLE public.sale_returns           ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);
ALTER TABLE public.sale_exchanges         ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);
ALTER TABLE public.sale_invoice_payments  ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);
ALTER TABLE public.sale_return_payments   ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);
ALTER TABLE public.sale_exchange_payments ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);
ALTER TABLE public.branch_payments        ADD COLUMN IF NOT EXISTS counter_id uuid REFERENCES public.branch_counters(id);

-- ── Helpers ────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.default_counter_id(p_branch uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path TO 'public' AS $$
  SELECT id FROM public.branch_counters WHERE branch_id = p_branch AND deleted_at IS NULL
  ORDER BY created_at, id LIMIT 1
$$;

-- Counter agar diya na ho ya doosri branch ka ho to branch ka default counter.
CREATE OR REPLACE FUNCTION public.resolve_counter_id(p_branch uuid, p_counter uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path TO 'public' AS $$
  SELECT COALESCE(
    (SELECT id FROM public.branch_counters WHERE id = p_counter AND branch_id = p_branch AND deleted_at IS NULL),
    public.default_counter_id(p_branch))
$$;

-- Aaj ke din ki cash counter row (nahi hai to banti hai; purana balance carry).
CREATE OR REPLACE FUNCTION public.get_or_create_counter_row(p_counter uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_id uuid; v_branch uuid; v_prev numeric;
BEGIN
  SELECT branch_id INTO v_branch FROM public.branch_counters WHERE id = p_counter;
  IF v_branch IS NULL THEN RAISE EXCEPTION 'Counter not found'; END IF;
  SELECT id INTO v_id FROM public.branch_cash_counter
   WHERE counter_id = p_counter
     AND (created_at AT TIME ZONE 'Asia/Karachi')::date = (now() AT TIME ZONE 'Asia/Karachi')::date
   ORDER BY created_at DESC LIMIT 1;
  IF v_id IS NOT NULL THEN RETURN v_id; END IF;
  SELECT total_amount INTO v_prev FROM public.branch_cash_counter
   WHERE counter_id = p_counter ORDER BY created_at DESC LIMIT 1;
  INSERT INTO public.branch_cash_counter
    (branch_id, counter_id, cash_sale, card_sale, total_sale, return_sale,
     return_amount_in_exchange, received_amount_in_exchange, expense, gross, paid_amount, total_amount)
  VALUES (v_branch, p_counter, 0,0,0,0,0,0,0,0,0, COALESCE(v_prev, 0))
  RETURNING id INTO v_id;
  RETURN v_id;
END $$;
GRANT EXECUTE ON FUNCTION public.get_or_create_counter_row(uuid) TO authenticated;

-- Branch + counter + din ke hisab se row id. Aaj ka din ho to row bana deta hai.
CREATE OR REPLACE FUNCTION public.cc_row(p_branch uuid, p_counter uuid, p_ts timestamptz) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_c uuid; v_id uuid;
BEGIN
  v_c := public.resolve_counter_id(p_branch, p_counter);
  IF v_c IS NULL THEN RETURN NULL; END IF;
  IF (p_ts AT TIME ZONE 'Asia/Karachi')::date = (now() AT TIME ZONE 'Asia/Karachi')::date THEN
    RETURN public.get_or_create_counter_row(v_c);
  END IF;
  SELECT id INTO v_id FROM public.branch_cash_counter
   WHERE counter_id = v_c
     AND (created_at AT TIME ZONE 'Asia/Karachi')::date = (p_ts AT TIME ZONE 'Asia/Karachi')::date
   ORDER BY created_at DESC LIMIT 1;
  RETURN v_id;
END $$;

-- Naya counter banne par uski aaj ki row foran ban jaye.
CREATE OR REPLACE FUNCTION public.create_counter_row_on_insert() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
BEGIN PERFORM public.get_or_create_counter_row(NEW.id); RETURN NEW; END $$;
DROP TRIGGER IF EXISTS trg_counter_row_on_insert ON public.branch_counters;
CREATE TRIGGER trg_counter_row_on_insert AFTER INSERT ON public.branch_counters
  FOR EACH ROW EXECUTE FUNCTION public.create_counter_row_on_insert();

-- ── Payment rows ka counter (parent document se) ───────────────────────────
CREATE OR REPLACE FUNCTION public.fill_payment_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v uuid; v_branch uuid;
BEGIN
  IF NEW.counter_id IS NOT NULL THEN RETURN NEW; END IF;
  IF TG_TABLE_NAME = 'sale_invoice_payments' THEN
    SELECT counter_id INTO v FROM sale_invoices WHERE id = NEW.sale_invoice_id;
    v_branch := NEW.branch_id;
  ELSIF TG_TABLE_NAME = 'sale_return_payments' THEN
    SELECT COALESCE(r.counter_id, i.counter_id) INTO v
      FROM sale_returns r LEFT JOIN sale_invoices i ON i.id = r.original_invoice_id
     WHERE r.id = NEW.sale_return_id;
    v_branch := NEW.branch_id;
  ELSE -- sale_exchange_payments
    SELECT COALESCE(e.counter_id, i.counter_id) INTO v
      FROM sale_exchanges e LEFT JOIN sale_invoices i ON i.id = e.original_invoice_id
     WHERE e.id = NEW.sale_exchange_id;
    v_branch := COALESCE(NEW.cash_branch_id, NEW.branch_id);
  END IF;
  NEW.counter_id := public.resolve_counter_id(v_branch, v);
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_fill_counter ON public.sale_invoice_payments;
CREATE TRIGGER trg_fill_counter BEFORE INSERT ON public.sale_invoice_payments FOR EACH ROW EXECUTE FUNCTION public.fill_payment_counter();
DROP TRIGGER IF EXISTS trg_fill_counter ON public.sale_return_payments;
CREATE TRIGGER trg_fill_counter BEFORE INSERT ON public.sale_return_payments FOR EACH ROW EXECUTE FUNCTION public.fill_payment_counter();
DROP TRIGGER IF EXISTS trg_fill_counter ON public.sale_exchange_payments;
CREATE TRIGGER trg_fill_counter BEFORE INSERT ON public.sale_exchange_payments FOR EACH ROW EXECUTE FUNCTION public.fill_payment_counter();

-- ── Sync triggers: ab counter ki row update hoti hai ───────────────────────
CREATE OR REPLACE FUNCTION public.sync_payment_to_cash_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE r uuid;
BEGIN
  IF TG_OP IN ('UPDATE','DELETE') THEN
    r := public.cc_row(OLD.branch_id, OLD.counter_id, OLD.created_at);
    IF OLD.payment_type = 'cash' THEN
      UPDATE public.branch_cash_counter SET cash_sale = cash_sale - OLD.amount, total_sale = total_sale - OLD.amount, total_amount = total_amount - OLD.amount WHERE id = r;
    ELSE
      UPDATE public.branch_cash_counter SET card_sale = card_sale - OLD.amount, total_sale = total_sale - OLD.amount, total_amount = total_amount - OLD.amount WHERE id = r;
    END IF;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') THEN
    r := public.cc_row(NEW.branch_id, NEW.counter_id, NEW.created_at);
    IF NEW.payment_type = 'cash' THEN
      UPDATE public.branch_cash_counter SET cash_sale = cash_sale + NEW.amount, total_sale = total_sale + NEW.amount, total_amount = total_amount + NEW.amount WHERE id = r;
    ELSE
      UPDATE public.branch_cash_counter SET card_sale = card_sale + NEW.amount, total_sale = total_sale + NEW.amount, total_amount = total_amount + NEW.amount WHERE id = r;
    END IF;
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;

CREATE OR REPLACE FUNCTION public.sync_refund_to_cash_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE r uuid;
BEGIN
  IF TG_OP IN ('UPDATE','DELETE') THEN
    r := public.cc_row(OLD.branch_id, OLD.counter_id, OLD.created_at);
    UPDATE public.branch_cash_counter SET return_sale = return_sale - OLD.amount, total_amount = total_amount + OLD.amount WHERE id = r;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') THEN
    r := public.cc_row(NEW.branch_id, NEW.counter_id, NEW.created_at);
    UPDATE public.branch_cash_counter SET return_sale = return_sale + NEW.amount, total_amount = total_amount - NEW.amount WHERE id = r;
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;

CREATE OR REPLACE FUNCTION public.sync_exchange_to_cash_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_branch uuid; r uuid;
BEGIN
  IF TG_OP IN ('UPDATE','DELETE') THEN
    v_branch := COALESCE(OLD.cash_branch_id, OLD.branch_id);
    r := public.cc_row(v_branch, OLD.counter_id, OLD.created_at);
    IF OLD.direction = 'collect' THEN
      UPDATE public.branch_cash_counter SET received_amount_in_exchange = received_amount_in_exchange - OLD.amount, total_amount = total_amount - OLD.amount WHERE id = r;
    ELSE
      UPDATE public.branch_cash_counter SET return_amount_in_exchange = return_amount_in_exchange - OLD.amount, total_amount = total_amount + OLD.amount WHERE id = r;
    END IF;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') THEN
    v_branch := COALESCE(NEW.cash_branch_id, NEW.branch_id);
    r := public.cc_row(v_branch, NEW.counter_id, NEW.created_at);
    IF NEW.direction = 'collect' THEN
      UPDATE public.branch_cash_counter SET received_amount_in_exchange = received_amount_in_exchange + NEW.amount, total_amount = total_amount + NEW.amount WHERE id = r;
    ELSE
      UPDATE public.branch_cash_counter SET return_amount_in_exchange = return_amount_in_exchange + NEW.amount, total_amount = total_amount - NEW.amount WHERE id = r;
    END IF;
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;

-- Expense: jo cash row (branch_cash_counter_id) chuni gayi uska counter istemal hota hai.
CREATE OR REPLACE FUNCTION public.sync_expense_to_cash_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_counter uuid; v_today_id uuid; v_row uuid;
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD.paid_by_head_office THEN RETURN OLD; END IF;
  ELSIF NEW.paid_by_head_office THEN
    RETURN NEW;
  END IF;

  v_row := COALESCE(NEW.branch_cash_counter_id, OLD.branch_cash_counter_id);
  SELECT counter_id INTO v_counter FROM public.branch_cash_counter WHERE id = v_row;
  v_today_id := public.get_or_create_counter_row(v_counter);

  IF TG_OP = 'INSERT' THEN
    UPDATE public.branch_cash_counter SET expense = expense + NEW.amount WHERE id = NEW.branch_cash_counter_id;
    UPDATE public.branch_cash_counter SET total_amount = total_amount - NEW.amount WHERE id = v_today_id;
  ELSIF TG_OP = 'UPDATE' AND OLD.deleted_at IS NOT NULL THEN
    RETURN NEW;
  ELSIF TG_OP = 'UPDATE' AND NEW.deleted_at IS NOT NULL THEN
    UPDATE public.branch_cash_counter SET expense = expense - OLD.amount WHERE id = OLD.branch_cash_counter_id;
    UPDATE public.branch_cash_counter SET total_amount = total_amount + OLD.amount WHERE id = v_today_id;
  ELSIF TG_OP = 'UPDATE' THEN
    UPDATE public.branch_cash_counter SET expense = expense - OLD.amount WHERE id = OLD.branch_cash_counter_id;
    UPDATE public.branch_cash_counter SET expense = expense + NEW.amount WHERE id = NEW.branch_cash_counter_id;
    UPDATE public.branch_cash_counter SET total_amount = total_amount + OLD.amount - NEW.amount WHERE id = v_today_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE public.branch_cash_counter SET expense = expense - OLD.amount WHERE id = OLD.branch_cash_counter_id;
    UPDATE public.branch_cash_counter SET total_amount = total_amount + OLD.amount WHERE id = v_today_id;
    RETURN OLD;
  END IF;
  RETURN NEW;
END $$;

-- ── Branch → HO payment: counter ke cash se ────────────────────────────────
DROP FUNCTION IF EXISTS public.create_branch_payment(uuid, numeric, text);
CREATE OR REPLACE FUNCTION public.create_branch_payment(
  p_branch_id uuid, p_amount numeric, p_notes text DEFAULT NULL, p_counter_id uuid DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE
  v_head_office UUID; v_counter UUID; v_row UUID; v_available NUMERIC;
  v_last_num INTEGER; v_number TEXT; v_id UUID;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN RAISE EXCEPTION 'Amount must be greater than zero'; END IF;
  SELECT id INTO v_head_office FROM public.head_offices WHERE deleted_at IS NULL ORDER BY created_at LIMIT 1;
  IF v_head_office IS NULL THEN RAISE EXCEPTION 'No head office configured'; END IF;

  v_counter := public.resolve_counter_id(p_branch_id, p_counter_id);
  IF v_counter IS NULL THEN RAISE EXCEPTION 'No counter found for this branch'; END IF;
  v_row := public.get_or_create_counter_row(v_counter);
  SELECT total_amount INTO v_available FROM public.branch_cash_counter WHERE id = v_row FOR UPDATE;

  IF p_amount > v_available THEN
    RAISE EXCEPTION 'Amount exceeds available cash counter balance (%)', v_available;
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext('branch_payment_number'));
  SELECT COALESCE(MAX(CAST(SUBSTRING(payment_number FROM 5) AS INTEGER)), 0)
    INTO v_last_num FROM public.branch_payments WHERE payment_number LIKE 'BPY-%';
  v_number := 'BPY-' || LPAD((v_last_num + 1)::TEXT, 6, '0');

  INSERT INTO public.branch_payments (payment_number, branch_id, head_office_id, amount, notes, counter_id)
  VALUES (v_number, p_branch_id, v_head_office, p_amount, NULLIF(BTRIM(p_notes), ''), v_counter)
  RETURNING id INTO v_id;

  UPDATE public.branch_cash_counter
     SET paid_amount = paid_amount + p_amount, total_amount = total_amount - p_amount
   WHERE id = v_row;
  RETURN v_id;
END $$;
GRANT EXECUTE ON FUNCTION public.create_branch_payment(uuid, numeric, text, uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.reject_branch_payment(p_payment_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_amount NUMERIC; v_branch_id UUID; v_paid_at TIMESTAMPTZ; v_counter UUID;
BEGIN
  SELECT amount, branch_id, paid_at, counter_id INTO v_amount, v_branch_id, v_paid_at, v_counter
    FROM public.branch_payments WHERE id = p_payment_id AND status = 'pending' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Payment not found or not pending: %', p_payment_id; END IF;

  UPDATE public.branch_cash_counter SET paid_amount = paid_amount - v_amount
   WHERE id = public.cc_row(v_branch_id, v_counter, v_paid_at);
  UPDATE public.branch_cash_counter SET total_amount = total_amount + v_amount
   WHERE id = public.cc_row(v_branch_id, v_counter, now());
  UPDATE public.branch_payments SET status = 'rejected' WHERE id = p_payment_id;
END $$;

-- ── Stats: optional counter filter ─────────────────────────────────────────
DROP FUNCTION IF EXISTS public.branch_cash_counter_stats(uuid, timestamptz, timestamptz, numeric);
CREATE OR REPLACE FUNCTION public.branch_cash_counter_stats(
  p_branch_id uuid, p_from timestamptz DEFAULT NULL, p_to timestamptz DEFAULT NULL,
  p_total_sale numeric DEFAULT NULL, p_counter_id uuid DEFAULT NULL
) RETURNS json LANGUAGE sql STABLE SET search_path TO 'public' AS $$
  SELECT json_build_object(
    'record_count', count(*),
    'total_sale',   COALESCE(sum(total_sale), 0),
    'net_sale',     COALESCE(sum(total_sale - return_sale - return_amount_in_exchange + received_amount_in_exchange), 0),
    'expense',      COALESCE(sum(expense), 0),
    'gross',        COALESCE(sum(gross), 0),
    'total_amount', COALESCE(sum(total_amount), 0)
  )
  FROM public.branch_cash_counter
  WHERE branch_id = p_branch_id
    AND (p_counter_id IS NULL OR counter_id = p_counter_id)
    AND (p_from IS NULL OR created_at >= p_from)
    AND (p_to IS NULL OR created_at < p_to)
    AND (p_total_sale IS NULL OR total_sale = p_total_sale);
$$;

-- ── Nightly cron: har active counter ke liye row ───────────────────────────
DO $cron$
DECLARE j bigint;
BEGIN
  SELECT jobid INTO j FROM cron.job WHERE jobname = 'nightly-branch-cash-counter';
  IF j IS NOT NULL THEN
    PERFORM cron.alter_job(j, command := $cmd$
      INSERT INTO public.branch_cash_counter
        (branch_id, counter_id, cash_sale, card_sale, total_sale, return_sale,
         return_amount_in_exchange, received_amount_in_exchange, expense, gross, paid_amount, total_amount)
      SELECT c.branch_id, c.id, 0,0,0,0,0,0,0,0,0,
             COALESCE((SELECT total_amount FROM public.branch_cash_counter x
                        WHERE x.counter_id = c.id ORDER BY x.created_at DESC LIMIT 1), 0)
      FROM public.branch_counters c
      JOIN public.branches b ON b.id = c.branch_id AND b.deleted_at IS NULL
      WHERE c.deleted_at IS NULL
        AND NOT EXISTS (SELECT 1 FROM public.branch_cash_counter t
                         WHERE t.counter_id = c.id
                           AND (t.created_at AT TIME ZONE 'Asia/Karachi')::date = (now() AT TIME ZONE 'Asia/Karachi')::date);
    $cmd$);
  END IF;
END $cron$;

NOTIFY pgrst, 'reload schema';

-- ── Sale invoice: counter = select kiye gaye manager ka counter ────────────
CREATE OR REPLACE FUNCTION public.fill_invoice_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v uuid;
BEGIN
  IF NEW.counter_id IS NULL AND NEW.manager_id IS NOT NULL THEN
    SELECT id INTO v FROM branch_counters
     WHERE manager_id = NEW.manager_id AND branch_id = NEW.branch_id AND deleted_at IS NULL LIMIT 1;
    NEW.counter_id := v;
  END IF;
  NEW.counter_id := public.resolve_counter_id(NEW.branch_id, NEW.counter_id);
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_fill_invoice_counter ON public.sale_invoices;
CREATE TRIGGER trg_fill_invoice_counter BEFORE INSERT ON public.sale_invoices
  FOR EACH ROW EXECUTE FUNCTION public.fill_invoice_counter();

-- purani invoices: manager ke counter ya branch ke default counter par.
UPDATE public.sale_invoices i
   SET counter_id = public.resolve_counter_id(i.branch_id,
       (SELECT c.id FROM public.branch_counters c WHERE c.manager_id = i.manager_id AND c.branch_id = i.branch_id AND c.deleted_at IS NULL LIMIT 1))
 WHERE i.counter_id IS NULL;

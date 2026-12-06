-- Sale invoice ka counter:
--   1) jo manager (cashier_id = login user) khud counter par hai uska counter,
--   2) warna manager_id (= employee_salary.id) ke user ka counter,
--   3) warna branch ka default counter.
-- (Pehle manager_id ko users.id samjha gaya tha, isliye hamesha default mila.)
CREATE OR REPLACE FUNCTION public.fill_invoice_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v uuid;
BEGIN
  IF NEW.counter_id IS NULL AND NEW.cashier_id IS NOT NULL THEN
    SELECT id INTO v FROM branch_counters
     WHERE manager_id = NEW.cashier_id AND branch_id = NEW.branch_id AND deleted_at IS NULL LIMIT 1;
    NEW.counter_id := v;
  END IF;
  IF NEW.counter_id IS NULL AND NEW.manager_id IS NOT NULL THEN
    SELECT c.id INTO v FROM branch_counters c
      JOIN employee_salary es ON es.user_id = c.manager_id
     WHERE es.id = NEW.manager_id AND c.branch_id = NEW.branch_id AND c.deleted_at IS NULL LIMIT 1;
    NEW.counter_id := v;
  END IF;
  NEW.counter_id := public.resolve_counter_id(NEW.branch_id, NEW.counter_id);
  RETURN NEW;
END $$;

-- Galat counter par gayi purani invoices theek karo. Payments ka counter
-- badalne se sync trigger cash ek counter se doosre mein khud muntaqil kar deta hai.
WITH fix AS (
  SELECT i.id AS invoice_id, c.id AS right_counter
    FROM public.sale_invoices i
    JOIN public.branch_counters c ON c.manager_id = i.cashier_id AND c.branch_id = i.branch_id AND c.deleted_at IS NULL
   WHERE i.counter_id IS DISTINCT FROM c.id
), upd AS (
  UPDATE public.sale_invoices i SET counter_id = fix.right_counter
    FROM fix WHERE i.id = fix.invoice_id RETURNING i.id, i.counter_id
)
UPDATE public.sale_invoice_payments p SET counter_id = upd.counter_id
  FROM upd WHERE p.sale_invoice_id = upd.id AND p.counter_id IS DISTINCT FROM upd.counter_id;

NOTIFY pgrst, 'reload schema';

-- ─────────────────────────────────────────────────────────────────────────────
-- Manager = jo manager khud cashier hai. Form galat manager chun le tab bhi
-- invoice (aur uski commission) login manager ke naam par jati hai.
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.fill_invoice_counter() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v uuid; es_id uuid; es_pct numeric;
BEGIN
  IF NEW.cashier_id IS NOT NULL THEN
    SELECT es.id, es.commission_percent INTO es_id, es_pct
      FROM employee_salary es JOIN users u ON u.id = es.user_id
     WHERE es.user_id = NEW.cashier_id AND es.branch_id = NEW.branch_id
       AND es.deleted_at IS NULL AND u.role = 'manager' LIMIT 1;
    IF es_id IS NOT NULL AND NEW.manager_id IS DISTINCT FROM es_id THEN
      NEW.manager_id := es_id;
      NEW.manager_commission_percent := es_pct;
      NEW.manager_commission_amount := round(NEW.total_amount * es_pct / 100, 2);
    END IF;
  END IF;

  IF NEW.counter_id IS NULL AND NEW.cashier_id IS NOT NULL THEN
    SELECT id INTO v FROM branch_counters
     WHERE manager_id = NEW.cashier_id AND branch_id = NEW.branch_id AND deleted_at IS NULL LIMIT 1;
    NEW.counter_id := v;
  END IF;
  IF NEW.counter_id IS NULL AND NEW.manager_id IS NOT NULL THEN
    SELECT c.id INTO v FROM branch_counters c
      JOIN employee_salary es ON es.user_id = c.manager_id
     WHERE es.id = NEW.manager_id AND c.branch_id = NEW.branch_id AND c.deleted_at IS NULL LIMIT 1;
    NEW.counter_id := v;
  END IF;
  NEW.counter_id := public.resolve_counter_id(NEW.branch_id, NEW.counter_id);
  RETURN NEW;
END $$;

-- Purani invoices: cashier manager tha magar manager_id kisi aur ka laga.
UPDATE public.sale_invoices i
   SET manager_id = es.id,
       manager_commission_percent = es.commission_percent,
       manager_commission_amount = round(i.total_amount * es.commission_percent / 100, 2)
  FROM public.employee_salary es JOIN public.users u ON u.id = es.user_id
 WHERE es.user_id = i.cashier_id AND es.branch_id = i.branch_id
   AND es.deleted_at IS NULL AND u.role = 'manager'
   AND i.manager_id IS DISTINCT FROM es.id;

NOTIFY pgrst, 'reload schema';

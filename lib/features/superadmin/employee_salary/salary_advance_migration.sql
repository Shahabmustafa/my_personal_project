-- ─────────────────────────────────────────────────────────────────────────────
-- SALARY ADVANCE
--   * Advance ek EXPENSE entry hai (head "Salary Advance") jis par employee
--     (employee_salary_id) laga hota hai — branch ki Expense list mein dikhti hai.
--   * Head office admin de to paisa head office cash counter se, branch manager
--     de to uske branch counter se (purane expense triggers hi sambhalte hain).
--   * Salary pay hote waqt jama advances (jo abhi settle nahi hue) total mein se
--     minus hote hain; payment ke sath settle mark ho jate hain.
-- pay_salary_migration.sql / paid_by_head_office_migration.sql ke BAAD chalayein.
-- ─────────────────────────────────────────────────────────────────────────────

ALTER TABLE public.expense_entries
  ADD COLUMN IF NOT EXISTS employee_salary_id UUID
    REFERENCES public.employee_salary(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS settled_payment_id UUID
    REFERENCES public.employee_salary_payments(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS expense_entries_employee_salary_idx
  ON public.expense_entries (employee_salary_id) WHERE employee_salary_id IS NOT NULL;

ALTER TABLE public.employee_salary_payments
  ADD COLUMN IF NOT EXISTS advance_deducted NUMERIC(14,2) NOT NULL DEFAULT 0;

-- Expense head (branch manager ko dropdown mein pehle se mile).
INSERT INTO public.expense_heads (name, description)
SELECT 'Salary Advance', 'Advance paid to an employee (deducted from salary)'
WHERE NOT EXISTS (SELECT 1 FROM public.expense_heads WHERE lower(name) = 'salary advance');

-- Settle ho chuka advance badla/delete nahi ho sakta (salary se minus ho chuka).
CREATE OR REPLACE FUNCTION public.guard_settled_advance()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF OLD.employee_salary_id IS NOT NULL AND OLD.settled_payment_id IS NOT NULL THEN
    IF TG_OP = 'DELETE'
       OR (NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL)
       OR NEW.amount IS DISTINCT FROM OLD.amount
       OR NEW.employee_salary_id IS DISTINCT FROM OLD.employee_salary_id THEN
      RAISE EXCEPTION 'This advance was already deducted from a paid salary and cannot be changed'
        USING ERRCODE = '42501';
    END IF;
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_guard_settled_advance ON public.expense_entries;
CREATE TRIGGER trg_guard_settled_advance
  BEFORE UPDATE OR DELETE ON public.expense_entries
  FOR EACH ROW EXECUTE FUNCTION public.guard_settled_advance();

-- Advance dena: superadmin => head office se, branch manager => apne counter se.
CREATE OR REPLACE FUNCTION public.give_salary_advance(
    p_employee_salary_id UUID, p_amount NUMERIC, p_note TEXT DEFAULT NULL)
RETURNS public.expense_entries
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
    v_es      RECORD;
    v_super   BOOLEAN := public.is_superadmin();
    v_head    UUID;
    v_counter UUID;
    v_row_id  UUID;
    v_pending NUMERIC;
    v_note    TEXT;
    v_row     public.expense_entries;
BEGIN
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Enter a valid amount';
    END IF;

    SELECT es.id, es.branch_id, es.salary, u.username INTO v_es
      FROM public.employee_salary es JOIN public.users u ON u.id = es.user_id
     WHERE es.id = p_employee_salary_id AND es.deleted_at IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'Employee salary record not found'; END IF;

    IF NOT v_super AND NOT EXISTS (
        SELECT 1 FROM public.user_branches ub JOIN public.users u ON u.id = ub.user_id
         WHERE ub.user_id = auth.uid() AND ub.branch_id = v_es.branch_id AND u.role = 'manager') THEN
        RAISE EXCEPTION 'Not allowed to give an advance for this employee' USING ERRCODE = '42501';
    END IF;

    SELECT COALESCE(SUM(amount), 0) INTO v_pending FROM public.expense_entries
     WHERE employee_salary_id = v_es.id AND settled_payment_id IS NULL AND deleted_at IS NULL;
    IF v_pending + p_amount > v_es.salary THEN
        RAISE EXCEPTION 'Advance cannot exceed monthly salary (Rs. %). Already given: Rs. %',
            v_es.salary, v_pending;
    END IF;

    SELECT id INTO v_head FROM public.expense_heads WHERE lower(name) = 'salary advance' LIMIT 1;
    IF v_head IS NULL THEN
        INSERT INTO public.expense_heads (name, description)
        VALUES ('Salary Advance', 'Advance paid to an employee (deducted from salary)')
        RETURNING id INTO v_head;
    END IF;

    -- Branch counter jis se (ya jis ke naam par) entry judti hai.
    SELECT id INTO v_counter FROM public.branch_counters
     WHERE manager_id = auth.uid() AND branch_id = v_es.branch_id AND deleted_at IS NULL LIMIT 1;
    v_counter := public.resolve_counter_id(v_es.branch_id, v_counter);
    v_row_id  := public.get_or_create_counter_row(v_counter);

    v_note := 'Salary advance — ' || v_es.username
              || COALESCE(': ' || NULLIF(btrim(p_note), ''), '');

    INSERT INTO public.expense_entries
        (branch_id, branch_cash_counter_id, expense_head_id, amount, note,
         paid_by_head_office, employee_salary_id)
    VALUES (v_es.branch_id, v_row_id, v_head, p_amount, v_note, v_super, v_es.id)
    RETURNING * INTO v_row;
    RETURN v_row;
END;
$$;
REVOKE ALL ON FUNCTION public.give_salary_advance(UUID, NUMERIC, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.give_salary_advance(UUID, NUMERIC, TEXT) TO authenticated;

-- Pay list: naya `advance` column; total ab advance minus ke baad.
DROP FUNCTION IF EXISTS public.employee_salary_pay_list(DATE, UUID);
CREATE OR REPLACE FUNCTION public.employee_salary_pay_list(
    p_month DATE, p_branch_id UUID DEFAULT NULL)
RETURNS TABLE (
    employee_salary_id UUID, user_id UUID, username TEXT, role TEXT,
    branch_id UUID, branch_name TEXT,
    salary NUMERIC, commission_percent NUMERIC,
    total_sales NUMERIC, total_sales_return NUMERIC,
    commission NUMERIC,
    pairs_sold INT, pairs_returned INT, pair_rate NUMERIC,
    pair_amount NUMERIC, pair_approved BOOLEAN,
    total NUMERIC, paid BOOLEAN, paid_at TIMESTAMPTZ, advance NUMERIC)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
    WITH m AS (
        SELECT date_trunc('month', p_month)::date AS month,
               date_trunc('month', now() AT TIME ZONE 'Asia/Karachi')::date AS cur
    ),
    base AS (
        SELECT es.id AS esid, es.user_id AS uid, es.branch_id AS bid, m.month,
               u.username AS uname, u.role AS urole, b.branch_name AS bname,
               CASE WHEN m.month = m.cur THEN es.salary
                    ELSE COALESCE(h.salary, es.salary) END AS salary,
               CASE WHEN m.month = m.cur THEN es.commission_percent
                    ELSE COALESCE(h.commission_percent, es.commission_percent) END AS pct,
               CASE WHEN m.month = m.cur THEN es.total_sales
                    ELSE COALESCE(h.total_sales, 0) END AS sales,
               CASE WHEN m.month = m.cur THEN es.total_sales_return
                    ELSE COALESCE(h.total_sales_return, 0) END AS sales_ret
        FROM m
        CROSS JOIN public.employee_salary es
        JOIN public.users u ON u.id = es.user_id
        JOIN public.branches b ON b.id = es.branch_id
        LEFT JOIN public.employee_salary_history h
               ON h.employee_salary_id = es.id AND h.period_month = m.month
        WHERE public._pi_is_admin() AND es.deleted_at IS NULL
          AND m.month <= m.cur
          AND date_trunc('month', u.created_at AT TIME ZONE 'Asia/Karachi')::date <= m.month
          AND (p_branch_id IS NULL OR es.branch_id = p_branch_id)
    ),
    pr AS (
        SELECT r.employee_id, r.pairs_sold, r.pairs_returned, r.rate, r.amount, r.approved
        FROM public.pair_incentive_report(p_month, p_month, p_branch_id) r
    ),
    adv AS (
        SELECT e.employee_salary_id AS esid, SUM(e.amount) AS amt
        FROM public.expense_entries e
        WHERE e.employee_salary_id IS NOT NULL AND e.settled_payment_id IS NULL
          AND e.deleted_at IS NULL
        GROUP BY e.employee_salary_id
    )
    SELECT x.esid, x.uid, x.uname, x.urole, x.bid, x.bname,
           COALESCE(p.salary, x.salary),
           x.pct, x.sales, x.sales_ret,
           COALESCE(p.commission, round((x.sales - x.sales_ret) * x.pct / 100, 2)),
           COALESCE(pr.pairs_sold, 0), COALESCE(pr.pairs_returned, 0),
           COALESCE(pr.rate, 0),
           COALESCE(p.pair_incentive, pr.amount, 0),
           COALESCE(p.id IS NOT NULL, false) OR COALESCE(pr.approved, false),
           COALESCE(p.total,
               GREATEST(
                   x.salary
                   + round((x.sales - x.sales_ret) * x.pct / 100, 2)
                   + CASE WHEN COALESCE(pr.approved, false)
                          THEN COALESCE(pr.amount, 0) ELSE 0 END
                   - COALESCE(adv.amt, 0),
                   0)),
           p.id IS NOT NULL,
           p.paid_at,
           COALESCE(p.advance_deducted, adv.amt, 0)
    FROM base x
    LEFT JOIN pr ON pr.employee_id = x.esid
    LEFT JOIN adv ON adv.esid = x.esid
    LEFT JOIN public.employee_salary_payments p
           ON p.employee_salary_id = x.esid AND p.month = x.month
    ORDER BY x.bname, x.urole, lower(x.uname);
$$;
REVOKE ALL ON FUNCTION public.employee_salary_pay_list(DATE, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.employee_salary_pay_list(DATE, UUID) TO authenticated;

-- Pay: total (advance minus ke baad) HO cash se; advances settle mark.
CREATE OR REPLACE FUNCTION public.pay_employee_salary(
    p_employee_salary_id UUID, p_month DATE, p_note TEXT DEFAULT NULL)
RETURNS public.employee_salary_payments
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
    v_month   DATE := date_trunc('month', p_month)::date;
    v_cur     DATE := date_trunc('month', now() AT TIME ZONE 'Asia/Karachi')::date;
    v_r       RECORD;
    v_counter public.head_office_cash_counter;
    v_pair    NUMERIC;
    v_row     public.employee_salary_payments;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.users
                   WHERE id = auth.uid() AND role = 'superadmin') THEN
        RAISE EXCEPTION 'Only admin can pay salary';
    END IF;
    IF v_month > v_cur THEN
        RAISE EXCEPTION 'This month has not started';
    END IF;
    IF EXISTS (SELECT 1 FROM public.employee_salary_payments
               WHERE employee_salary_id = p_employee_salary_id AND month = v_month) THEN
        RAISE EXCEPTION 'Salary for this month is already paid';
    END IF;

    SELECT * INTO v_r
    FROM public.employee_salary_pay_list(v_month, NULL) l
    WHERE l.employee_salary_id = p_employee_salary_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Employee salary record not found';
    END IF;
    IF v_r.total <= 0 THEN
        IF v_r.advance > 0 THEN
            RAISE EXCEPTION 'Advance (Rs. %) is more than the salary due', v_r.advance;
        END IF;
        RAISE EXCEPTION 'Nothing to pay for this month';
    END IF;

    v_pair := CASE WHEN v_r.pair_approved THEN v_r.pair_amount ELSE 0 END;

    v_counter := public.get_or_create_ho_counter();
    SELECT * INTO v_counter FROM public.head_office_cash_counter
     WHERE id = v_counter.id FOR UPDATE;
    IF v_r.total > v_counter.net_amount THEN
        RAISE EXCEPTION 'Not enough cash in hand (Rs. %)', v_counter.net_amount;
    END IF;

    UPDATE public.head_office_cash_counter
       SET net_amount     = net_amount - v_r.total,
           salary_payment = salary_payment + v_r.total
     WHERE id = v_counter.id;

    INSERT INTO public.employee_salary_payments
        (employee_salary_id, user_id, branch_id, month, salary, commission,
         pair_incentive, total, head_office_cash_counter_id, note, paid_by,
         advance_deducted)
    VALUES
        (p_employee_salary_id, v_r.user_id, v_r.branch_id, v_month, v_r.salary,
         v_r.commission, v_pair, v_r.total, v_counter.id,
         NULLIF(btrim(p_note), ''), auth.uid(), v_r.advance)
    RETURNING * INTO v_row;

    UPDATE public.expense_entries SET settled_payment_id = v_row.id
     WHERE employee_salary_id = p_employee_salary_id
       AND settled_payment_id IS NULL AND deleted_at IS NULL;

    RETURN v_row;
END;
$$;
REVOKE ALL ON FUNCTION public.pay_employee_salary(UUID, DATE, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pay_employee_salary(UUID, DATE, TEXT) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ─────────────────────────────────────────────────────────────────────────────
-- Branch manager apni branch ki salary list (aur advance) dekh sake.
-- (pay_employee_salary ab bhi sirf superadmin ke liye hai.)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public._is_branch_manager(p_branch_id UUID)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.user_branches ub
        JOIN public.users u ON u.id = ub.user_id
        WHERE ub.user_id = auth.uid() AND ub.branch_id = p_branch_id AND u.role = 'manager');
$$;
GRANT EXECUTE ON FUNCTION public._is_branch_manager(UUID) TO authenticated;

DO $mig$
DECLARE v text;
BEGIN
  v := pg_get_functiondef('public.employee_salary_pay_list(date,uuid)'::regprocedure);
  IF position('_is_branch_manager' in v) > 0 THEN RETURN; END IF;
  IF position('WHERE public._pi_is_admin() AND es.deleted_at IS NULL' in v) = 0 THEN
    RAISE EXCEPTION 'pay_list pattern not found';
  END IF;
  v := replace(v, 'WHERE public._pi_is_admin() AND es.deleted_at IS NULL',
    'WHERE (public._pi_is_admin() OR public._is_branch_manager(es.branch_id)) AND es.deleted_at IS NULL');
  EXECUTE v;
END
$mig$;

NOTIFY pgrst, 'reload schema';

-- ─────────────────────────────────────────────────────────────────────────────
-- Salary payment bhi EXPENSE mein (head "Salary", Paid by Head Office).
--   * Sirf record/report ke liye: head office cash pehle hi pay_employee_salary
--     katta hai, is liye is expense par cash dobara nahi katta.
--   * Is entry ko edit/delete nahi kar sakte.
--   * Profit & Loss salaries alag se ginta hai, is liye advance aur salary
--     expenses P&L ke "expenses" mein shamil nahi (double count na ho).
-- ─────────────────────────────────────────────────────────────────────────────
ALTER TABLE public.expense_entries
  ADD COLUMN IF NOT EXISTS salary_payment_id UUID
    REFERENCES public.employee_salary_payments(id) ON DELETE SET NULL;

INSERT INTO public.expense_heads (name, description)
SELECT 'Salary', 'Monthly salary paid to an employee'
WHERE NOT EXISTS (SELECT 1 FROM public.expense_heads WHERE lower(name) = 'salary');

-- HO cash trigger salary-expense ko ignore kare.
DO $mig$
DECLARE v text;
BEGIN
  v := pg_get_functiondef('public.sync_ho_paid_expense()'::regprocedure);
  IF position('salary_payment_id' in v) > 0 THEN RETURN; END IF;
  v := replace(v, 'IF NOT NEW.paid_by_head_office THEN RETURN NEW; END IF;',
                  'IF NOT NEW.paid_by_head_office OR NEW.salary_payment_id IS NOT NULL THEN RETURN NEW; END IF;');
  v := replace(v, 'IF NOT OLD.paid_by_head_office OR OLD.deleted_at IS NOT NULL THEN RETURN NEW; END IF;',
                  'IF NOT OLD.paid_by_head_office OR OLD.deleted_at IS NOT NULL OR OLD.salary_payment_id IS NOT NULL THEN RETURN NEW; END IF;');
  v := replace(v, 'IF NOT OLD.paid_by_head_office OR OLD.deleted_at IS NOT NULL THEN RETURN OLD; END IF;',
                  'IF NOT OLD.paid_by_head_office OR OLD.deleted_at IS NOT NULL OR OLD.salary_payment_id IS NOT NULL THEN RETURN OLD; END IF;');
  IF position('salary_payment_id' in v) = 0 THEN
    RAISE EXCEPTION 'sync_ho_paid_expense patch failed';
  END IF;
  EXECUTE v;
END
$mig$;

-- Salary/settled-advance entries badli ya delete nahi ho sakti.
CREATE OR REPLACE FUNCTION public.guard_settled_advance()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF (OLD.employee_salary_id IS NOT NULL AND OLD.settled_payment_id IS NOT NULL)
     OR OLD.salary_payment_id IS NOT NULL THEN
    IF TG_OP = 'DELETE'
       OR (NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL)
       OR NEW.amount IS DISTINCT FROM OLD.amount
       OR NEW.employee_salary_id IS DISTINCT FROM OLD.employee_salary_id THEN
      RAISE EXCEPTION 'This entry is linked to a paid salary and cannot be changed'
        USING ERRCODE = '42501';
    END IF;
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $$;

-- Profit & Loss: advance / salary expenses bahar (salaries alag line hai).
DO $mig$
DECLARE v text;
BEGIN
  v := pg_get_functiondef('public._profit_loss_report_impl(uuid,date,date)'::regprocedure);
  IF position('salary_payment_id' in v) > 0 THEN RETURN; END IF;
  v := regexp_replace(v,
    'FROM public\.expense_entries x, rng(\s+)WHERE x\.deleted_at IS NULL',
    'FROM public.expense_entries x, rng\1WHERE x.deleted_at IS NULL AND x.employee_salary_id IS NULL AND x.salary_payment_id IS NULL');
  IF position('salary_payment_id' in v) = 0 THEN
    RAISE EXCEPTION 'profit_loss patch failed';
  END IF;
  EXECUTE v;
END
$mig$;

-- pay_employee_salary: payment ke sath expense entry.
DO $mig$
DECLARE
  v    text;
  decl text := $d$v_row     public.employee_salary_payments;
    v_head    UUID;
    v_rowid   UUID;$d$;
  blk  text := $b$    SELECT id INTO v_head FROM public.expense_heads WHERE lower(name) = 'salary' LIMIT 1;
    IF v_head IS NULL THEN
        INSERT INTO public.expense_heads (name, description)
        VALUES ('Salary', 'Monthly salary paid to an employee') RETURNING id INTO v_head;
    END IF;
    v_rowid := public.get_or_create_counter_row(public.default_counter_id(v_r.branch_id));
    INSERT INTO public.expense_entries
        (branch_id, branch_cash_counter_id, expense_head_id, amount, note,
         paid_by_head_office, salary_payment_id)
    VALUES (v_r.branch_id, v_rowid, v_head, v_r.total,
            'Salary — ' || v_r.username || ' (' || to_char(v_month, 'Mon YYYY') || ')',
            true, v_row.id);

    RETURN v_row;
END;$b$;
BEGIN
  v := pg_get_functiondef('public.pay_employee_salary(uuid,date,text)'::regprocedure);
  IF position('salary_payment_id' in v) > 0 THEN RETURN; END IF;
  v := replace(v, 'v_row     public.employee_salary_payments;', decl);
  v := replace(v, E'    RETURN v_row;\nEND;', blk);
  IF position('salary_payment_id' in v) = 0 THEN
    RAISE EXCEPTION 'pay_employee_salary patch failed';
  END IF;
  EXECUTE v;
END
$mig$;

NOTIFY pgrst, 'reload schema';

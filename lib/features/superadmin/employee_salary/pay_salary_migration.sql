-- ─────────────────────────────────────────────────────────────────────────────
-- PAY SALARY (head office admin)
--
--   * Admin ek mahina chunta hai; har employee ki Salary + Commission (net sale
--     × %) + Pair incentive (sirf jab branch target Accept ho chuka ho) aur
--     un ka Total dikhta hai.
--   * "Pay Salary" par total head office cash counter (cash in hand) se minus
--     hota hai aur counter ke naye column `salary_payment` mein jama hota hai.
--   * Ek employee ki ek mahine ki salary sirf ek baar pay hoti hai
--     (UNIQUE employee_salary_id + month). Pay ke waqt ke numbers snapshot
--     ho jate hain.
--   * Current mahina live `employee_salary` se, pichla mahina
--     `employee_salary_history` se (cron 1 tareekh ko archive karta hai).
-- STATUS: NOT applied yet — Supabase SQL editor mein chalao.
-- ─────────────────────────────────────────────────────────────────────────────

-- 1. Cash counter ka alag column.
ALTER TABLE public.head_office_cash_counter
  ADD COLUMN IF NOT EXISTS salary_payment NUMERIC(14,2) NOT NULL DEFAULT 0;

-- 2. Payments (snapshot).
CREATE TABLE IF NOT EXISTS public.employee_salary_payments (
  id                          UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_salary_id          UUID          NOT NULL REFERENCES public.employee_salary(id) ON DELETE CASCADE,
  user_id                     UUID          NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  branch_id                   UUID          NOT NULL REFERENCES public.branches(id) ON DELETE CASCADE,
  month                       DATE          NOT NULL,           -- mahine ka pehla din
  salary                      NUMERIC(14,2) NOT NULL DEFAULT 0,
  commission                  NUMERIC(14,2) NOT NULL DEFAULT 0,
  pair_incentive              NUMERIC(14,2) NOT NULL DEFAULT 0,
  total                       NUMERIC(14,2) NOT NULL CHECK (total > 0),
  head_office_cash_counter_id UUID          REFERENCES public.head_office_cash_counter(id) ON DELETE SET NULL,
  note                        TEXT,
  paid_by                     UUID          REFERENCES public.users(id) ON DELETE SET NULL,
  paid_at                     TIMESTAMPTZ   NOT NULL DEFAULT now(),
  UNIQUE (employee_salary_id, month)
);

CREATE INDEX IF NOT EXISTS employee_salary_payments_month_idx
  ON public.employee_salary_payments (month);

ALTER TABLE public.employee_salary_payments ENABLE ROW LEVEL SECURITY;
-- Sirf SECURITY DEFINER functions se access.
REVOKE ALL ON public.employee_salary_payments FROM PUBLIC, anon, authenticated;

-- 3. Mahine ki list: har employee ka salary / sale / commission / pair / total.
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
    total NUMERIC, paid BOOLEAN, paid_at TIMESTAMPTZ)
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
        WHERE public._pi_is_admin()
          AND m.month <= m.cur
          -- Employee sirf apne account banne wale mahine se dikhta hai.
          AND date_trunc('month', u.created_at AT TIME ZONE 'Asia/Karachi')::date <= m.month
          AND (p_branch_id IS NULL OR es.branch_id = p_branch_id)
    ),
    pr AS (
        SELECT r.employee_id, r.pairs_sold, r.pairs_returned, r.rate, r.amount, r.approved
        FROM public.pair_incentive_report(p_month, p_month, p_branch_id) r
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
                          THEN COALESCE(pr.amount, 0) ELSE 0 END,
                   0)),
           p.id IS NOT NULL,
           p.paid_at
    FROM base x
    LEFT JOIN pr ON pr.employee_id = x.esid
    LEFT JOIN public.employee_salary_payments p
           ON p.employee_salary_id = x.esid AND p.month = x.month
    ORDER BY x.bname, x.urole, lower(x.uname);
$$;

-- 4. Pay: cash in hand se minus + counter ka salary_payment column + snapshot.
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
        RAISE EXCEPTION 'Nothing to pay for this month';
    END IF;

    -- Pair sirf tab, jab branch target Accept ho chuka ho (list ka total bhi
    -- yehi rule use karta hai).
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
         pair_incentive, total, head_office_cash_counter_id, note, paid_by)
    VALUES
        (p_employee_salary_id, v_r.user_id, v_r.branch_id, v_month, v_r.salary,
         v_r.commission, v_pair, v_r.total, v_counter.id,
         NULLIF(btrim(p_note), ''), auth.uid())
    RETURNING * INTO v_row;

    RETURN v_row;
END;
$$;

REVOKE ALL ON FUNCTION public.employee_salary_pay_list(DATE, UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.pay_employee_salary(UUID, DATE, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.employee_salary_pay_list(DATE, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.pay_employee_salary(UUID, DATE, TEXT) TO authenticated;

NOTIFY pgrst, 'reload schema';

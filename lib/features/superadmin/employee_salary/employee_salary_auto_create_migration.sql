-- ─────────────────────────────────────────────────────────────────────────────
-- EMPLOYEE SALARY — auto create
-- Users screen se kisi employee (manager / salesman / cashier) ko branch assign
-- karte hi uska employee_salary record (salary 0, commission 0) khud ban jata
-- hai; Employee Salary screen ke Edit icon se salary/commission set hoti hai.
-- Pehle se record ho to sirf branch badalti hai (employee_salary_branch_sync_migration.sql).
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.sync_employee_salary_branch()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $function$
DECLARE
  v_role text;
BEGIN
  SELECT role INTO v_role FROM public.users WHERE id = NEW.user_id;
  IF v_role IS NULL OR v_role IN ('superadmin', 'admin', 'supervisor') THEN
    RETURN NEW;
  END IF;

  UPDATE public.employee_salary
     SET branch_id = NEW.branch_id,
         updated_at = now()
   WHERE user_id = NEW.user_id
     AND branch_id IS DISTINCT FROM NEW.branch_id;

  -- Koi (non-deleted) record nahi hai to naya banao.
  IF NOT EXISTS (
    SELECT 1 FROM public.employee_salary
     WHERE user_id = NEW.user_id AND deleted_at IS NULL
  ) THEN
    INSERT INTO public.employee_salary (user_id, branch_id, salary, commission_percent)
    VALUES (NEW.user_id, NEW.branch_id, 0, 0);
  END IF;

  RETURN NEW;
END;
$function$;

-- Pehle se assigned employees jinka record nahi hai, unka bhi bana do.
INSERT INTO public.employee_salary (user_id, branch_id, salary, commission_percent)
SELECT ub.user_id, ub.branch_id, 0, 0
  FROM public.user_branches ub
  JOIN public.users u ON u.id = ub.user_id
 WHERE u.role NOT IN ('superadmin', 'admin', 'supervisor')
   AND NOT EXISTS (SELECT 1 FROM public.employee_salary es
                    WHERE es.user_id = ub.user_id AND es.deleted_at IS NULL);

NOTIFY pgrst, 'reload schema';

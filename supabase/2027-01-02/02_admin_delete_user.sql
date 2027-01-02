-- Head office: permanently delete a user (login account + profile).
--
-- Apply to TESTING first.
--
-- Safety rules (enforced here, not in the app):
--  * only a superadmin can call it, never on themselves, never on another
--    superadmin (lock-out protection);
--  * a user who has ANY history is refused, and must be deactivated instead.
--    History = sales / returns / exchanges they made as cashier, salesman or
--    manager, stock returns they sent, attendance, salary history / payments.
--    (Several of those FKs would CASCADE and silently erase records, others
--    are RESTRICT and would fail with an unreadable database error.)
--  * deleting auth.users cascades to public.users (users_id_fkey ON DELETE
--    CASCADE) and from there to user_branches / user_head_offices /
--    user_warehouses / the user's own (empty) employee_salary rows.
--  * everything happens in one transaction: either the user is gone or
--    nothing changed.

CREATE OR REPLACE FUNCTION public.admin_delete_user(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth', 'pg_temp'
AS $function$
DECLARE
  v_role text;
  v_salary_ids uuid[];
BEGIN
  IF NOT public.is_superadmin() THEN
    RAISE EXCEPTION 'Only head office can delete users';
  END IF;
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'No user selected';
  END IF;
  IF p_user_id = auth.uid() THEN
    RAISE EXCEPTION 'You cannot delete your own account';
  END IF;

  SELECT role INTO v_role FROM public.users WHERE id = p_user_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found';
  END IF;
  IF v_role = 'superadmin' THEN
    RAISE EXCEPTION 'A head office (superadmin) user cannot be deleted';
  END IF;

  SELECT COALESCE(array_agg(id), '{}') INTO v_salary_ids
  FROM public.employee_salary WHERE user_id = p_user_id;

  IF EXISTS (SELECT 1 FROM public.sale_invoices  WHERE cashier_id = p_user_id OR salesman_id = ANY (v_salary_ids) OR manager_id = ANY (v_salary_ids))
  OR EXISTS (SELECT 1 FROM public.sale_returns   WHERE cashier_id = p_user_id OR salesman_id = ANY (v_salary_ids))
  OR EXISTS (SELECT 1 FROM public.sale_exchanges WHERE cashier_id = p_user_id OR salesman_id = ANY (v_salary_ids))
  THEN
    RAISE EXCEPTION 'This user has sales, returns or exchanges and cannot be deleted. Deactivate the user instead.';
  END IF;

  IF EXISTS (SELECT 1 FROM public.branch_stock_returns WHERE returned_by = p_user_id)
  OR EXISTS (SELECT 1 FROM public.branch_return_to_warehouse WHERE returned_by = p_user_id)
  THEN
    RAISE EXCEPTION 'This user has stock return records and cannot be deleted. Deactivate the user instead.';
  END IF;

  IF EXISTS (SELECT 1 FROM public.branch_attendance WHERE user_id = p_user_id)
  OR EXISTS (SELECT 1 FROM public.employee_salary_payments WHERE user_id = p_user_id)
  OR EXISTS (SELECT 1 FROM public.employee_salary_history WHERE user_id = p_user_id)
  THEN
    RAISE EXCEPTION 'This user has attendance or salary records and cannot be deleted. Deactivate the user instead.';
  END IF;

  -- Cascades to public.users and everything that hangs off it.
  DELETE FROM auth.users WHERE id = p_user_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_delete_user(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_delete_user(uuid) TO authenticated;

-- =============================================================================
-- Remove the warehouse module from the database.
--
-- PART A: drop the 4 warehouse-only tables (all verified empty) plus the view,
--         functions and FK constraints that point at them.
-- PART B: rename branch_return_to_warehouse(_items) -> branch_return_to_head_office(_items)
--         (the table is KEPT with its data; only the names change).
--
-- Tables with real data (brands, sizes, products, purchase_invoices, ...) are
-- NOT dropped. Run the whole file in one transaction.
-- =============================================================================
BEGIN;

-- ── Safety guards: abort if anything is not as expected ──────────────────────
DO $$
DECLARE n bigint;
BEGIN
  SELECT (SELECT count(*) FROM public.warehouses)
       + (SELECT count(*) FROM public.user_warehouses)
       + (SELECT count(*) FROM public.warehouse_stock_inventory)
       + (SELECT count(*) FROM public.warehouse_cash_counter) INTO n;
  IF n <> 0 THEN
    RAISE EXCEPTION 'warehouse tables are not empty (% rows) - aborting', n;
  END IF;

  -- Rows that keep their table must not point at a warehouse (FK is dropped).
  SELECT (SELECT count(*) FROM public.purchase_invoices WHERE warehouse_id IS NOT NULL)
       + (SELECT count(*) FROM public.purchase_returns WHERE warehouse_id IS NOT NULL)
       + (SELECT count(*) FROM public.branch_return_to_warehouse WHERE warehouse_id IS NOT NULL) INTO n;
  IF n <> 0 THEN
    RAISE EXCEPTION '% rows still reference a warehouse - aborting', n;
  END IF;

  IF EXISTS (SELECT 1 FROM public.users WHERE role IN ('warehouse_manager','inventory_manager')) THEN
    RAISE EXCEPTION 'users with warehouse roles exist - aborting';
  END IF;
END $$;

-- ── PART A ───────────────────────────────────────────────────────────────────

-- A1. View that reads the warehouse tables.
DROP VIEW IF EXISTS public.v_warehouse_stock;

-- A2. FKs from kept tables to public.warehouses (columns stay, always NULL).
ALTER TABLE public.purchase_invoices           DROP CONSTRAINT IF EXISTS purchase_invoices_warehouse_id_fkey;
ALTER TABLE public.purchase_returns            DROP CONSTRAINT IF EXISTS purchase_returns_warehouse_id_fkey;
ALTER TABLE public.branch_return_to_warehouse  DROP CONSTRAINT IF EXISTS branch_return_to_warehouse_warehouse_id_fkey;

-- A3. Live functions: remove only the warehouse parts.

-- Branch return accepted by head office: stock goes to stock_inventory.
CREATE OR REPLACE FUNCTION public.accept_branch_return_to_warehouse(p_return_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
    v_head_office  UUID;
    v_item         RECORD;
BEGIN
    SELECT head_office_id INTO v_head_office
    FROM public.branch_return_to_warehouse
    WHERE id = p_return_id AND status = 'pending';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Return not found or not pending: %', p_return_id;
    END IF;

    IF v_head_office IS NULL THEN
        RAISE EXCEPTION 'Return % has no head office', p_return_id;
    END IF;

    FOR v_item IN
        SELECT * FROM public.branch_return_to_warehouse_items WHERE return_id = p_return_id
    LOOP
        INSERT INTO public.stock_inventory (
            barcode, product_id, size_id, color_id, brand_id,
            category_id, type_id, quantity, discount
        ) VALUES (
            v_item.barcode, v_item.product_id, v_item.size_id, v_item.color_id,
            v_item.brand_id, v_item.category_id, v_item.type_id, v_item.quantity, v_item.discount
        )
        ON CONFLICT ON CONSTRAINT stock_inventory_unique_sku
        DO UPDATE SET
            quantity   = stock_inventory.quantity + EXCLUDED.quantity,
            updated_at = now();
    END LOOP;

    UPDATE public.branch_return_to_warehouse
    SET status = 'accepted', accepted_at = now()
    WHERE id = p_return_id;
END;
$function$;

-- Stock assignment rejected: give the quantity back to the sender.
CREATE OR REPLACE FUNCTION public.reject_stock_assignment(p_assignment_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_item           RECORD;
  v_assigned_by    UUID;
  v_from_head_office BOOLEAN;
BEGIN
  SELECT assigned_by INTO v_assigned_by
  FROM public.assign_stock_to_branch
  WHERE id = p_assignment_id AND status = 'pending';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assignment not found or not pending: %', p_assignment_id;
  END IF;

  v_from_head_office := EXISTS (
    SELECT 1 FROM public.head_offices WHERE id = v_assigned_by
  );

  FOR v_item IN
    SELECT stock_id, quantity
    FROM public.assign_stock_to_branch_items
    WHERE assignment_id = p_assignment_id
  LOOP
    IF v_from_head_office THEN
      UPDATE public.stock_inventory
      SET quantity = quantity + v_item.quantity, updated_at = now()
      WHERE id = v_item.stock_id;
    ELSE
      UPDATE public.branch_stock_inventory
      SET quantity = quantity + v_item.quantity, updated_at = now()
      WHERE id = v_item.stock_id;
    END IF;
  END LOOP;

  UPDATE public.assign_stock_to_branch
  SET status = 'rejected'
  WHERE id = p_assignment_id;
END;
$function$;

-- Admin overview: drop the warehouse count.
DO $$
DECLARE d text;
BEGIN
  d := pg_get_functiondef('public.superadmin_dashboard_stats()'::regprocedure);
  d := replace(d, E'      (SELECT COUNT(*) FROM public.warehouses) AS total_warehouses,\n', '');
  d := replace(d, E'    ''total_warehouses'',  (SELECT total_warehouses FROM counts),\n', '');
  IF d ~* 'warehouse' THEN
    RAISE EXCEPTION 'superadmin_dashboard_stats still mentions warehouse - aborting';
  END IF;
  EXECUTE d;
END $$;

-- A4. Warehouse-only functions, trigger and policy.
DROP TRIGGER  IF EXISTS trg_enforce_warehouse_assignment_scope ON public.user_warehouses;
DROP FUNCTION IF EXISTS public.enforce_warehouse_assignment_scope();
DROP FUNCTION IF EXISTS public.warehouse_stock_stats(uuid);
DROP FUNCTION IF EXISTS public.get_or_create_counter(uuid);

-- A5. The tables (policies, triggers, indexes go with them; no CASCADE, so this
--     fails loudly if something else still depends on them).
DROP TABLE public.user_warehouses;
DROP TABLE public.warehouse_stock_inventory;
DROP TABLE public.warehouse_cash_counter;
DROP TABLE public.warehouses;

-- ── PART B: rename branch_return_to_warehouse -> branch_return_to_head_office ─

ALTER TABLE public.branch_return_to_warehouse       RENAME TO branch_return_to_head_office;
ALTER TABLE public.branch_return_to_warehouse_items RENAME TO branch_return_to_head_office_items;

-- Re-create every function that mentions the old names under the new names
-- (function bodies are plain text, a table rename does not update them).
DO $$
DECLARE r record; d text;
BEGIN
  FOR r IN
    SELECT p.oid, p.proname
    FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace
      AND p.prokind = 'f'
      AND (p.prosrc ~ 'branch_return_to_warehouse' OR p.proname ~ 'branch_return_to_warehouse')
  LOOP
    d := replace(pg_get_functiondef(r.oid), 'branch_return_to_warehouse', 'branch_return_to_head_office');
    EXECUTE d;
    IF r.proname ~ 'branch_return_to_warehouse' THEN
      EXECUTE format('DROP FUNCTION public.%I(%s)', r.proname, pg_get_function_identity_arguments(r.oid));
    END IF;
  END LOOP;
END $$;

NOTIFY pgrst, 'reload schema';

COMMIT;

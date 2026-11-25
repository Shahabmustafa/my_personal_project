-- Soft delete: delete par row mitti nahi, sirf `deleted_at` set hota hai.

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['brands','categories','colors','types','sizes','size_groups',
    'products','companies','stock_inventory','customers','expense_entries',
    'head_office_expenses','sale_discount_tiers','b1g1_offers','printer_heads',
    'assign_printer','bank_heads','bank_entries','employee_salary','branches','head_offices']
  LOOP
    EXECUTE format('ALTER TABLE public.%I ADD COLUMN IF NOT EXISTS deleted_at timestamptz', t);
  END LOOP;
END $$;

-- Foreign key ke purane rules soft delete par bhi: RESTRICT / NO ACTION rokta
-- hai (wahi 23503 error), CASCADE child rows ko bhi soft delete karta hai.
CREATE OR REPLACE FUNCTION public.soft_delete_fk_rules()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $f$
DECLARE
  r record;
  v_used boolean;
BEGIN
  NEW.deleted_at := now();
  FOR r IN
    SELECT c.conname, c.confdeltype, c.conrelid::regclass AS child, a.attname AS col,
           EXISTS (SELECT 1 FROM pg_attribute d WHERE d.attrelid = c.conrelid
                    AND d.attname = 'deleted_at' AND NOT d.attisdropped) AS soft
      FROM pg_constraint c
      JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = c.conkey[1]
     WHERE c.contype = 'f' AND c.confrelid = TG_RELID
     ORDER BY (c.confdeltype = 'c'), c.conname
  LOOP
    IF r.confdeltype IN ('r', 'a') THEN
      EXECUTE format('SELECT EXISTS (SELECT 1 FROM %s WHERE %I = $1 %s)', r.child, r.col,
                     CASE WHEN r.soft THEN 'AND deleted_at IS NULL' ELSE '' END)
        INTO v_used USING OLD.id;
      IF v_used THEN
        RAISE EXCEPTION 'update or delete on table "%" violates foreign key constraint "%" on table "%"',
          TG_TABLE_NAME, r.conname, r.child USING ERRCODE = '23503';
      END IF;
    ELSIF r.confdeltype = 'c' AND r.soft THEN
      EXECUTE format('UPDATE %s SET deleted_at = now() WHERE %I = $1 AND deleted_at IS NULL',
                     r.child, r.col) USING OLD.id;
    END IF;
  END LOOP;
  RETURN NEW;
END $f$;

DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.columns c
            WHERE table_schema = 'public' AND column_name = 'deleted_at'
              AND table_name IN ('brands','categories','colors','types','sizes','size_groups',
                'products','companies','stock_inventory','customers','expense_entries',
                'head_office_expenses','sale_discount_tiers','b1g1_offers','printer_heads',
                'assign_printer','bank_heads','bank_entries','employee_salary','branches','head_offices')
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS zz_soft_delete ON public.%I', t);
    EXECUTE format('CREATE TRIGGER zz_soft_delete BEFORE UPDATE OF deleted_at ON public.%I
      FOR EACH ROW WHEN (OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL)
      EXECUTE FUNCTION public.soft_delete_fk_rules()', t);
  END LOOP;
END $$;

-- Kisi function / view ki definition mein text badalne ka helper. Text na mile
-- to migration ruk jati hai (chup-chaap adhoori na rahe).
CREATE OR REPLACE FUNCTION pg_temp.patch(p_fn text, p_find text, p_repl text)
RETURNS void LANGUAGE plpgsql AS $f$
DECLARE v_def text; v_new text;
BEGIN
  SELECT pg_get_functiondef(oid) INTO STRICT v_def FROM pg_proc
   WHERE pronamespace = 'public'::regnamespace AND proname = p_fn;
  v_new := regexp_replace(v_def, p_find, p_repl, 'g');
  IF v_new = v_def THEN RAISE EXCEPTION 'patch failed: % / %', p_fn, p_find; END IF;
  EXECUTE v_new;
END $f$;

-- Purane delete guards ab soft delete par bhi chalein. (UPDATE par NEW wapas.)
SELECT pg_temp.patch(f, '(?i)RETURN OLD;', 'RETURN CASE WHEN TG_OP = ''DELETE'' THEN OLD ELSE NEW END;')
  FROM unnest(ARRAY['sizes_delete_guard','stock_inventory_delete_guard',
                    'customers_protect_walkin','prevent_walkin_customer_delete']) f;
SELECT pg_temp.patch('sizes_delete_guard', 'WHERE OLD\.id = ANY \(size_ids\)',
                     'WHERE OLD.id = ANY (size_ids) AND deleted_at IS NULL');

DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES ('sizes','sizes_delete_guard'),
      ('stock_inventory','stock_inventory_delete_guard'),
      ('customers','customers_protect_walkin'),
      ('customers','prevent_walkin_customer_delete')) v(tbl, fn)
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS %I ON public.%I', r.fn || '_soft', r.tbl);
    EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE OF deleted_at ON public.%I
      FOR EACH ROW WHEN (OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL)
      EXECUTE FUNCTION public.%I()', r.fn || '_soft', r.tbl, r.fn);
  END LOOP;
END $$;

-- Deleted naam / SKU dobara add ho sake: unique sirf zinda rows par.
DROP INDEX public.brands_name_unique, public.categories_name_unique, public.colors_name_unique,
  public.types_name_unique, public.sizes_number_unique, public.size_groups_name_unique,
  public.companies_head_office_name_unique, public.head_offices_singleton;
CREATE UNIQUE INDEX brands_name_unique ON public.brands (lower(name)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX categories_name_unique ON public.categories (lower(name)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX colors_name_unique ON public.colors (lower(name)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX types_name_unique ON public.types (lower(name)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX sizes_number_unique ON public.sizes (lower(number)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX size_groups_name_unique ON public.size_groups (lower(name)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX companies_head_office_name_unique ON public.companies (head_office_id, lower(name)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX head_offices_singleton ON public.head_offices ((1)) WHERE deleted_at IS NULL;

ALTER TABLE public.employee_salary DROP CONSTRAINT employee_salary_user_id_branch_id_key;
CREATE UNIQUE INDEX employee_salary_user_id_branch_id_key ON public.employee_salary (user_id, branch_id) WHERE deleted_at IS NULL;

ALTER TABLE public.stock_inventory DROP CONSTRAINT stock_inventory_barcode_key,
  DROP CONSTRAINT stock_inventory_unique_sku;
CREATE UNIQUE INDEX stock_inventory_barcode_key ON public.stock_inventory (barcode) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX stock_inventory_unique_sku ON public.stock_inventory
  (product_id, size_id, color_id, type_id, category_id, brand_id) WHERE deleted_at IS NULL;
SELECT pg_temp.patch('accept_branch_return_to_warehouse', 'ON CONFLICT ON CONSTRAINT stock_inventory_unique_sku',
  'ON CONFLICT (product_id, size_id, color_id, type_id, category_id, brand_id) WHERE deleted_at IS NULL');

-- Branch expense: soft delete par cash counter wahi adjust ho jo delete par hota tha.
SELECT pg_temp.patch('sync_expense_to_cash_counter', 'ELSIF TG_OP = ''UPDATE'' THEN',
$r$ELSIF TG_OP = 'UPDATE' AND OLD.deleted_at IS NOT NULL THEN
        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' AND NEW.deleted_at IS NOT NULL THEN
        UPDATE public.branch_cash_counter
        SET expense = expense - OLD.amount
        WHERE id = OLD.branch_cash_counter_id;

        UPDATE public.branch_cash_counter
        SET total_amount = total_amount + OLD.amount
        WHERE id = v_today_id;

    ELSIF TG_OP = 'UPDATE' THEN$r$);

-- Head office expense functions.
SELECT pg_temp.patch(f, 'WHERE id = p_id FOR UPDATE;', 'WHERE id = p_id AND deleted_at IS NULL FOR UPDATE;')
  FROM unnest(ARRAY['delete_head_office_expense','update_head_office_expense']) f;
SELECT pg_temp.patch('delete_head_office_expense',
  'DELETE FROM public\.head_office_expenses WHERE id = p_id;',
  'UPDATE public.head_office_expenses SET deleted_at = now() WHERE id = p_id;');

-- Reports / dashboards deleted records na ginein.
SELECT pg_temp.patch(f, '(FROM public\.expense_entries x(, rng)?\s+WHERE )', '\1x.deleted_at IS NULL AND ')
  FROM unnest(ARRAY['_profit_loss_report_impl','admin_dashboard_charts','branch_report_page','branch_report_range']) f;
SELECT pg_temp.patch('_profit_loss_report_impl', '(FROM public\.head_office_expenses x, rng\s+WHERE )', '\1x.deleted_at IS NULL AND ');
SELECT pg_temp.patch('_profit_loss_report_impl', 'AND COALESCE\(u\.is_active, true\)',
  'AND COALESCE(u.is_active, true) AND es.deleted_at IS NULL');
SELECT pg_temp.patch(f, 'WHERE b\.status = ''active''', 'WHERE b.status = ''active'' AND b.deleted_at IS NULL')
  FROM unnest(ARRAY['admin_dashboard_charts','branch_report_range','pair_incentive_months']) f;
SELECT pg_temp.patch('pair_incentive_report', 'AND b\.status = ''active''',
  'AND b.status = ''active'' AND es.deleted_at IS NULL AND b.deleted_at IS NULL');
SELECT pg_temp.patch('employee_salary_pay_list', 'WHERE public\._pi_is_admin\(\)',
  'WHERE public._pi_is_admin() AND es.deleted_at IS NULL');
SELECT pg_temp.patch('pair_incentive_days', 'WHERE es\.id = p_employee_id', 'WHERE es.deleted_at IS NULL AND es.id = p_employee_id');
SELECT pg_temp.patch('branch_attendance_for_day', 'WHERE es\.branch_id = p_branch_id', 'WHERE es.deleted_at IS NULL AND es.branch_id = p_branch_id');
SELECT pg_temp.patch('return_manager_salary_id', 'WHERE es\.branch_id = p_branch_id', 'WHERE es.deleted_at IS NULL AND es.branch_id = p_branch_id');
SELECT pg_temp.patch('sync_employee_salary_branch', 'WHERE user_id = NEW\.user_id', 'WHERE deleted_at IS NULL AND user_id = NEW.user_id');
SELECT pg_temp.patch('head_office_stock_stats', 'ON p\.id = s\.product_id', 'ON p.id = s.product_id AND s.deleted_at IS NULL');
SELECT pg_temp.patch('superadmin_dashboard_stats', 'FROM public\.products\) AS total_articles', 'FROM public.products WHERE deleted_at IS NULL) AS total_articles');
SELECT pg_temp.patch('superadmin_dashboard_stats', 'FROM public\.branches\) AS total_branches', 'FROM public.branches WHERE deleted_at IS NULL) AS total_branches');
SELECT pg_temp.patch('create_branch_payment', 'FROM public\.head_offices ORDER BY', 'FROM public.head_offices WHERE deleted_at IS NULL ORDER BY');
SELECT pg_temp.patch('branches_name_unique_check', 'WHERE b\.id <> NEW\.id', 'WHERE b.id <> NEW.id AND b.deleted_at IS NULL');

-- Views.
DO $$
DECLARE r record; v_def text; v_new text;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('v_head_office_stock', 'LEFT JOIN companies co ON \(\(co\.id = s\.company_id\)\)\)\);', 'LEFT JOIN companies co ON ((co.id = s.company_id))) WHERE s.deleted_at IS NULL;'),
    ('v_branch_stock_b1g1', 'o\.is_active AND', 'o.is_active AND (o.deleted_at IS NULL) AND')) v(name, find, repl)
  LOOP
    v_def := pg_get_viewdef(('public.' || r.name)::regclass);
    v_new := regexp_replace(v_def, r.find, r.repl);
    IF v_new = v_def THEN RAISE EXCEPTION 'view patch failed: %', r.name; END IF;
    EXECUTE format('CREATE OR REPLACE VIEW public.%I WITH (security_invoker = true) AS %s', r.name, v_new);
  END LOOP;
END $$;

-- Raat ka cash counter deleted branch ke liye na bane.
SELECT cron.alter_job(jobid, command := replace(command, 'FROM public.branches b;', 'FROM public.branches b WHERE b.deleted_at IS NULL;'))
  FROM cron.job WHERE jobname = 'nightly-branch-cash-counter';

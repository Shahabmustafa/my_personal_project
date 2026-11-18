-- Head office expense: add / update / delete atomic functions.
-- Add aur amount barhane par Cash in Hand check hota hai (net_amount minus mein
-- nahi ja sakta). Delete par cash wapas counter mein aata hai.
-- STATUS (2026-11-18): applied to LIVE database (migration head_office_expense_rpcs).

CREATE OR REPLACE FUNCTION public.add_head_office_expense(
  p_head_office_id  UUID,
  p_expense_head_id UUID,
  p_amount          NUMERIC,
  p_note            TEXT DEFAULT NULL
) RETURNS public.head_office_expenses AS $$
DECLARE
  v_counter public.head_office_cash_counter;
  v_row     public.head_office_expenses;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Amount must be greater than 0';
  END IF;

  v_counter := public.get_or_create_ho_counter();
  SELECT * INTO v_counter FROM public.head_office_cash_counter
   WHERE id = v_counter.id FOR UPDATE;

  IF p_amount > v_counter.net_amount THEN
    RAISE EXCEPTION 'Not enough cash in hand (Rs. %)', v_counter.net_amount;
  END IF;

  INSERT INTO public.head_office_expenses
    (head_office_id, head_office_cash_counter_id, expense_head_id, amount, note)
  VALUES
    (p_head_office_id, v_counter.id, p_expense_head_id, p_amount, p_note)
  RETURNING * INTO v_row;

  UPDATE public.head_office_cash_counter
     SET net_amount = net_amount - p_amount,
         expense    = expense + p_amount
   WHERE id = v_counter.id;

  RETURN v_row;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION public.update_head_office_expense(
  p_id              UUID,
  p_expense_head_id UUID,
  p_amount          NUMERIC,
  p_note            TEXT DEFAULT NULL
) RETURNS public.head_office_expenses AS $$
DECLARE
  v_old     public.head_office_expenses;
  v_today   public.head_office_cash_counter;
  v_delta   NUMERIC;
  v_row     public.head_office_expenses;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Amount must be greater than 0';
  END IF;

  SELECT * INTO v_old FROM public.head_office_expenses WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Expense not found'; END IF;

  v_today := public.get_or_create_ho_counter();
  SELECT * INTO v_today FROM public.head_office_cash_counter
   WHERE id = v_today.id FOR UPDATE;

  v_delta := p_amount - v_old.amount;
  IF v_delta > 0 AND v_delta > v_today.net_amount THEN
    RAISE EXCEPTION 'Not enough cash in hand (Rs. %)', v_today.net_amount;
  END IF;

  UPDATE public.head_office_expenses
     SET expense_head_id = p_expense_head_id, amount = p_amount, note = p_note
   WHERE id = p_id RETURNING * INTO v_row;

  IF v_delta <> 0 THEN
    IF v_old.head_office_cash_counter_id = v_today.id THEN
      UPDATE public.head_office_cash_counter
         SET net_amount = net_amount - v_delta, expense = expense + v_delta
       WHERE id = v_today.id;
    ELSE
      IF v_old.head_office_cash_counter_id IS NOT NULL THEN
        UPDATE public.head_office_cash_counter
           SET expense = expense + v_delta
         WHERE id = v_old.head_office_cash_counter_id;
      END IF;
      UPDATE public.head_office_cash_counter
         SET net_amount = net_amount - v_delta
       WHERE id = v_today.id;
    END IF;
  END IF;

  RETURN v_row;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION public.delete_head_office_expense(p_id UUID)
RETURNS VOID AS $$
DECLARE
  v_old   public.head_office_expenses;
  v_today public.head_office_cash_counter;
BEGIN
  SELECT * INTO v_old FROM public.head_office_expenses WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Expense not found'; END IF;

  v_today := public.get_or_create_ho_counter();
  SELECT * INTO v_today FROM public.head_office_cash_counter
   WHERE id = v_today.id FOR UPDATE;

  DELETE FROM public.head_office_expenses WHERE id = p_id;

  IF v_old.head_office_cash_counter_id = v_today.id THEN
    UPDATE public.head_office_cash_counter
       SET net_amount = net_amount + v_old.amount,
           expense    = expense - v_old.amount
     WHERE id = v_today.id;
  ELSE
    IF v_old.head_office_cash_counter_id IS NOT NULL THEN
      UPDATE public.head_office_cash_counter
         SET expense = expense - v_old.amount
       WHERE id = v_old.head_office_cash_counter_id;
    END IF;
    UPDATE public.head_office_cash_counter
       SET net_amount = net_amount + v_old.amount
     WHERE id = v_today.id;
  END IF;
END;
$$ LANGUAGE plpgsql;

GRANT EXECUTE ON FUNCTION public.add_head_office_expense(UUID, UUID, NUMERIC, TEXT) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION public.update_head_office_expense(UUID, UUID, NUMERIC, TEXT) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION public.delete_head_office_expense(UUID) TO authenticated, anon;

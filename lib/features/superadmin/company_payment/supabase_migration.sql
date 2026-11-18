-- Head office → company payments (udhaar wapsi).
-- Run once in the Supabase SQL editor.

CREATE TABLE IF NOT EXISTS public.company_payments (
  id             UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id     UUID          NOT NULL REFERENCES public.companies(id),
  head_office_id UUID,
  amount         NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  balance_before NUMERIC(14,2) NOT NULL DEFAULT 0,
  balance_after  NUMERIC(14,2) NOT NULL DEFAULT 0,
  note           TEXT,
  created_at     TIMESTAMPTZ   NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS company_payments_company_idx
  ON public.company_payments (company_id, created_at DESC);

GRANT ALL ON public.company_payments TO authenticated;
GRANT ALL ON public.company_payments TO anon;
ALTER TABLE public.company_payments DISABLE ROW LEVEL SECURITY;

-- Cash counter mein is payment ka alag column (cash in hand = net_amount).
ALTER TABLE public.head_office_cash_counter
  ADD COLUMN IF NOT EXISTS company_payment NUMERIC(14,2) NOT NULL DEFAULT 0;

-- Atomic: company ka opening_balance se amount minus + head office cash
-- counter (cash in hand) se minus + payment record.
CREATE OR REPLACE FUNCTION public.pay_company(
  p_company_id     UUID,
  p_head_office_id UUID,
  p_amount         NUMERIC,
  p_note           TEXT DEFAULT NULL
) RETURNS public.company_payments AS $$
DECLARE
  v_balance NUMERIC(14,2);
  v_counter public.head_office_cash_counter;
  v_row     public.company_payments;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Amount must be greater than 0';
  END IF;

  SELECT opening_balance INTO v_balance
  FROM public.companies WHERE id = p_company_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Company not found';
  END IF;
  IF p_amount > v_balance THEN
    RAISE EXCEPTION 'Amount is more than the company balance (Rs. %)', v_balance;
  END IF;

  v_counter := public.get_or_create_ho_counter();
  SELECT * INTO v_counter
  FROM public.head_office_cash_counter WHERE id = v_counter.id FOR UPDATE;
  IF p_amount > v_counter.net_amount THEN
    RAISE EXCEPTION 'Not enough cash in hand (Rs. %)', v_counter.net_amount;
  END IF;

  UPDATE public.companies
     SET opening_balance = v_balance - p_amount
   WHERE id = p_company_id;

  UPDATE public.head_office_cash_counter
     SET net_amount      = net_amount - p_amount,
         company_payment = company_payment + p_amount
   WHERE id = v_counter.id;

  INSERT INTO public.company_payments
    (company_id, head_office_id, amount, balance_before, balance_after, note)
  VALUES
    (p_company_id, p_head_office_id, p_amount, v_balance, v_balance - p_amount, p_note)
  RETURNING * INTO v_row;

  RETURN v_row;
END;
$$ LANGUAGE plpgsql;

GRANT EXECUTE ON FUNCTION public.pay_company(UUID, UUID, NUMERIC, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.pay_company(UUID, UUID, NUMERIC, TEXT) TO anon;

-- Realtime (optional): list/cash refresh ke liye.
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.company_payments;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

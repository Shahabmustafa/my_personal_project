-- ─────────────────────────────────────────────────────────────────────────────
-- HEAD OFFICE CASH IN / CASH OUT
--
--   * Admin head office cash counter (cash in hand) mein manually amount
--     add (Cash In) ya nikal (Cash Out) sakta hai, note ke sath.
--   * Aaj ke counter row ke `cash_in` / `cash_out` columns mein jama hota hai
--     aur net_amount +/- hota hai.
--   * Har entry `head_office_cash_movements` mein log hoti hai.
--   * Cash Out cash in hand se zyada nahi ho sakta.
-- ─────────────────────────────────────────────────────────────────────────────

ALTER TABLE public.head_office_cash_counter
  ADD COLUMN IF NOT EXISTS cash_in  NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cash_out NUMERIC(14,2) NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS public.head_office_cash_movements (
  id                          UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
  head_office_cash_counter_id UUID          REFERENCES public.head_office_cash_counter(id) ON DELETE SET NULL,
  type                        TEXT          NOT NULL CHECK (type IN ('in', 'out')),
  amount                      NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  note                        TEXT,
  created_by                  UUID          REFERENCES public.users(id) ON DELETE SET NULL,
  created_at                  TIMESTAMPTZ   NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS head_office_cash_movements_counter_idx
  ON public.head_office_cash_movements (head_office_cash_counter_id);

ALTER TABLE public.head_office_cash_movements ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.head_office_cash_movements FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.head_office_cash_in_out(
    p_type TEXT, p_amount NUMERIC, p_note TEXT DEFAULT NULL)
RETURNS public.head_office_cash_movements
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
    v_counter public.head_office_cash_counter;
    v_row     public.head_office_cash_movements;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.users
                   WHERE id = auth.uid() AND role = 'superadmin') THEN
        RAISE EXCEPTION 'Only admin can add cash in / cash out';
    END IF;
    IF p_type NOT IN ('in', 'out') THEN
        RAISE EXCEPTION 'Invalid type';
    END IF;
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be greater than 0';
    END IF;

    v_counter := public.get_or_create_ho_counter();
    SELECT * INTO v_counter FROM public.head_office_cash_counter
     WHERE id = v_counter.id FOR UPDATE;

    IF p_type = 'out' AND p_amount > v_counter.net_amount THEN
        RAISE EXCEPTION 'Not enough cash in hand (Rs. %)', v_counter.net_amount;
    END IF;

    IF p_type = 'in' THEN
        UPDATE public.head_office_cash_counter
           SET net_amount = net_amount + p_amount,
               cash_in    = cash_in + p_amount
         WHERE id = v_counter.id;
    ELSE
        UPDATE public.head_office_cash_counter
           SET net_amount = net_amount - p_amount,
               cash_out   = cash_out + p_amount
         WHERE id = v_counter.id;
    END IF;

    INSERT INTO public.head_office_cash_movements
        (head_office_cash_counter_id, type, amount, note, created_by)
    VALUES (v_counter.id, p_type, p_amount, NULLIF(btrim(p_note), ''), auth.uid())
    RETURNING * INTO v_row;

    RETURN v_row;
END;
$$;

REVOKE ALL ON FUNCTION public.head_office_cash_in_out(TEXT, NUMERIC, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.head_office_cash_in_out(TEXT, NUMERIC, TEXT) TO authenticated;

NOTIFY pgrst, 'reload schema';

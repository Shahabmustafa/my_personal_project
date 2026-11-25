-- Barcode sticker ka design (poore system ka ek hi row).
CREATE TABLE public.barcode_sticker_design (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  design jsonb NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.barcode_sticker_design ENABLE ROW LEVEL SECURITY;
CREATE POLICY authenticated_read ON public.barcode_sticker_design FOR SELECT TO authenticated USING (true);
CREATE POLICY superadmin_write ON public.barcode_sticker_design FOR ALL TO authenticated USING (public.is_superadmin()) WITH CHECK (public.is_superadmin());
-- RLS se pehle table par GRANT bhi chahiye (warna 42501 permission denied).
GRANT SELECT, INSERT, UPDATE ON public.barcode_sticker_design TO authenticated;

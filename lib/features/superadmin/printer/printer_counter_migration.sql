-- Counter-wise printer: a branch with 2+ counters can have a different printer per counter.
-- counter_id NULL = branch-wide printer. One printer per branch/counter.
ALTER TABLE public.assign_printer
  ADD COLUMN IF NOT EXISTS counter_id UUID REFERENCES public.branch_counters(id) ON DELETE CASCADE;

CREATE UNIQUE INDEX IF NOT EXISTS assign_printer_branch_counter_uniq
  ON public.assign_printer (branch_id, COALESCE(counter_id, '00000000-0000-0000-0000-000000000000'::uuid))
  WHERE deleted_at IS NULL;

NOTIFY pgrst, 'reload schema';

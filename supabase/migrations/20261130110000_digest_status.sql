-- One row that tells the diagnosis page when the daily digest last ran, last sent a push and last failed.
-- Written only by the `daily-digest` function (service role). Contains no family data.

create table public.digest_status (
  id boolean primary key default true check (id),
  last_run_at timestamptz,
  last_sent_at timestamptz,
  last_error_at timestamptz,
  last_error text check (length(last_error) <= 300)
);

alter table public.digest_status enable row level security;

revoke all on public.digest_status from anon, authenticated;
grant select, insert, update on public.digest_status to service_role;
grant select on public.digest_status to authenticated;

-- Every signed-in family member may see it; it holds nothing but times and a short technical error.
create policy digest_status_read on public.digest_status
  for select to authenticated
  using (exists (select 1 from public.family_members m where m.user_id = (select auth.uid())));

notify pgrst, 'reload schema';

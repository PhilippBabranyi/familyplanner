-- "Bargeld besorgt": marks that the cash for one entry on one day is at hand.
--
-- A row means "got it". The key is the id of the calendar item (or task) plus the day, because a weekly item
-- repeats and each day needs its own mark. No foreign key to the source: it can be an item or a task, and the
-- mark simply stays unused if the source is deleted. Same access as the other family tables: admin and family.

create table public.cash_ready (
  family_id uuid not null references public.families (id) on delete cascade,
  source_id uuid not null,
  on_date date not null,
  created_at timestamptz not null default now(),
  primary key (family_id, source_id, on_date)
);

alter table public.cash_ready enable row level security;

create policy cash_ready_select on public.cash_ready
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy cash_ready_insert on public.cash_ready
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy cash_ready_update on public.cash_ready
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy cash_ready_delete on public.cash_ready
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

revoke all on public.cash_ready from anon, authenticated;
grant select, insert, update, delete on public.cash_ready to authenticated;
grant select on public.cash_ready to service_role;

create trigger cash_ready_audit after insert or update or delete on public.cash_ready
  for each row execute function private.log_change();

notify pgrst, 'reload schema';

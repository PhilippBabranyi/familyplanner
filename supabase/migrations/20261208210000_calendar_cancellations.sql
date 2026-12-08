-- "Ausgefallen": marks that one appointment is cancelled on one day.
--
-- A row means "cancelled". The key is the id of the calendar item plus the day, because a weekly item repeats
-- and only one day of it may be cancelled. The appointment stays in the list, marked. No foreign key to the item:
-- the mark simply stays unused if the item is deleted. Same access as the other family tables: admin and family.

create table public.calendar_cancellations (
  family_id uuid not null references public.families (id) on delete cascade,
  item_id uuid not null,
  on_date date not null,
  created_at timestamptz not null default now(),
  primary key (family_id, item_id, on_date)
);

alter table public.calendar_cancellations enable row level security;

create policy calendar_cancellations_select on public.calendar_cancellations
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy calendar_cancellations_insert on public.calendar_cancellations
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy calendar_cancellations_update on public.calendar_cancellations
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy calendar_cancellations_delete on public.calendar_cancellations
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

revoke all on public.calendar_cancellations from anon, authenticated;
grant select, insert, update, delete on public.calendar_cancellations to authenticated;
grant select on public.calendar_cancellations to service_role;

create trigger calendar_cancellations_audit after insert or update or delete on public.calendar_cancellations
  for each row execute function private.log_change();

notify pgrst, 'reload schema';

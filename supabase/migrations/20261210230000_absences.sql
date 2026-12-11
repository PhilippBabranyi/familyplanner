-- Absences: a holiday trip or other time away of some people (or the whole family).
--
-- people holds the ids of the persons as the app writes them (family member id, or "person:<id>" for a child
-- without account); an empty array means the whole family. No foreign key on purpose: an absence must survive a
-- removed person. An absence of a child takes the pickup of that child away on those days. Appointments are
-- not touched here; the app asks the person what to do with them. Same access as the other family tables:
-- admin and family read and write, guests see nothing.

create table public.absences (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families (id) on delete cascade,
  label text not null default '',
  starts_on date not null,
  ends_on date not null,
  people text[] not null default '{}',
  created_at timestamptz not null default now(),
  check (ends_on >= starts_on)
);

create index absences_family_id_idx on public.absences (family_id);

alter table public.absences enable row level security;

create policy absences_select on public.absences
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy absences_insert on public.absences
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy absences_update on public.absences
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy absences_delete on public.absences
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

revoke all on public.absences from anon, authenticated;
grant select, insert, update, delete on public.absences to authenticated;
grant select on public.absences to service_role;

create trigger absences_audit after insert or update or delete on public.absences
  for each row execute function private.log_change();

notify pgrst, 'reload schema';

-- Named places of a family ("Zuhause", "Schule", ...) for the weather in the pushes.
--
-- `name` is what a person writes as the place of an appointment; `search` is what the weather service looks up
-- (a town or district). The real places live only here in the database, never in the repository. The place named
-- "Zuhause" is the default for the weather; an appointment with a place of its own uses that place.
-- Same access as the other family tables: admin and family read and write, guests see nothing.

create table public.family_places (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 60),
  search text not null check (char_length(btrim(search)) between 1 and 100),
  created_at timestamptz not null default now()
);

create unique index family_places_name_idx on public.family_places (family_id, lower(btrim(name)));

alter table public.family_places enable row level security;

create policy family_places_select on public.family_places
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy family_places_insert on public.family_places
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy family_places_update on public.family_places
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy family_places_delete on public.family_places
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

revoke all on public.family_places from anon, authenticated;
grant select, insert, update, delete on public.family_places to authenticated;
grant select on public.family_places to service_role;

create trigger family_places_audit after insert or update or delete on public.family_places
  for each row execute function private.log_change();

notify pgrst, 'reload schema';

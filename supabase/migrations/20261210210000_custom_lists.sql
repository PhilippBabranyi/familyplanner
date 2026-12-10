-- Free-form lists (packing list, to-do list for a party, ...) with items that can be ticked off.
--
-- A list belongs to a family. An item belongs to a list and carries the family id too, so row-level security
-- needs no join; the composite foreign key makes sure both always name the same family. Deleting a list deletes
-- its items. assignee is the id of a family member or of a person without an account (as the app writes it);
-- it has no foreign key on purpose, an item must survive a removed person. Same access as the other family
-- tables: admin and family read and write, guests see nothing.

create table public.custom_lists (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families (id) on delete cascade,
  name text not null check (length(trim(name)) > 0),
  created_at timestamptz not null default now(),
  unique (id, family_id)
);

create table public.custom_list_items (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null,
  list_id uuid not null,
  name text not null check (length(trim(name)) > 0),
  quantity text not null default '',
  note text not null default '',
  section text not null default '',
  assignee text,
  done boolean not null default false,
  created_at timestamptz not null default now(),
  foreign key (list_id, family_id) references public.custom_lists (id, family_id) on delete cascade
);

create index custom_lists_family_id_idx on public.custom_lists (family_id);
create index custom_list_items_list_idx on public.custom_list_items (list_id);

alter table public.custom_lists enable row level security;
alter table public.custom_list_items enable row level security;

create policy custom_lists_select on public.custom_lists
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy custom_lists_insert on public.custom_lists
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy custom_lists_update on public.custom_lists
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy custom_lists_delete on public.custom_lists
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

create policy custom_list_items_select on public.custom_list_items
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy custom_list_items_insert on public.custom_list_items
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy custom_list_items_update on public.custom_list_items
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy custom_list_items_delete on public.custom_list_items
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

revoke all on public.custom_lists, public.custom_list_items from anon, authenticated;
grant select, insert, update, delete on public.custom_lists, public.custom_list_items to authenticated;
grant select on public.custom_lists, public.custom_list_items to service_role;

create trigger custom_lists_audit after insert or update or delete on public.custom_lists
  for each row execute function private.log_change();
create trigger custom_list_items_audit after insert or update or delete on public.custom_list_items
  for each row execute function private.log_change();

notify pgrst, 'reload schema';

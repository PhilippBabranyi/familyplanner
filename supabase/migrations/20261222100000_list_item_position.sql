-- The order of the items of a list. Until now they came in the order they were created; now they can be moved.
-- Existing items keep their order. A new item goes to the end of its list. reorder_list_items writes the order
-- in one step: the first id gets position 1, the next 2, and so on. It runs with the rights of the caller, so
-- row-level security decides which items can be changed (items of another family cannot).

alter table public.custom_list_items add column position integer not null default 0;

update public.custom_list_items item
set position = ranked.number
from (
  select id, row_number() over (partition by list_id order by created_at, id) as number
  from public.custom_list_items
) ranked
where ranked.id = item.id;

create function private.set_list_item_position() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.position = 0 then
    new.position := coalesce(
      (select max(position) from public.custom_list_items where list_id = new.list_id), 0
    ) + 1;
  end if;
  return new;
end;
$$;

create trigger custom_list_items_position before insert on public.custom_list_items
  for each row execute function private.set_list_item_position();

create function public.reorder_list_items(p_ids uuid[]) returns void
language sql
security invoker
set search_path = ''
as $$
  update public.custom_list_items item
  set position = wanted.place
  from unnest(p_ids) with ordinality as wanted (id, place)
  where item.id = wanted.id;
$$;

revoke all on function public.reorder_list_items(uuid[]) from public, anon;
grant execute on function public.reorder_list_items(uuid[]) to authenticated;

notify pgrst, 'reload schema';

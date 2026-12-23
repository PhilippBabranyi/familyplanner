-- Reminder push the day before a task is due (at 18:00).
--
-- - push_preferences gets the switch `tasks` (everybody chooses for themselves; on until switched off).
-- - set_push_preference() knows the new kind.
-- - digest_log learns the slot 'task:<task id>' (one reminder per task and day).

alter table public.push_preferences add column tasks boolean not null default true;

create or replace function public.set_push_preference(kind text, enabled boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  member_family uuid;
begin
  if kind is null or kind not in ('morning', 'evening', 'entries', 'pickup', 'recap', 'events', 'tasks') then
    raise exception 'unknown kind of push' using errcode = '22023';
  end if;
  if enabled is null then
    raise exception 'enabled must be true or false' using errcode = '22023';
  end if;

  select m.family_id into member_family
  from public.family_members m
  where m.user_id = auth.uid() and m.role in ('admin', 'family')
  limit 1;

  if member_family is null then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  insert into public.push_preferences (user_id, family_id)
  values (auth.uid(), member_family)
  on conflict (user_id) do nothing;

  update public.push_preferences set
    morning = case when kind = 'morning' then enabled else morning end,
    evening = case when kind = 'evening' then enabled else evening end,
    entries = case when kind = 'entries' then enabled else entries end,
    pickup = case when kind = 'pickup' then enabled else pickup end,
    recap = case when kind = 'recap' then enabled else recap end,
    events = case when kind = 'events' then enabled else events end,
    tasks = case when kind = 'tasks' then enabled else tasks end,
    updated_at = now()
  where user_id = auth.uid();
end;
$$;

revoke all on function public.set_push_preference(text, boolean) from public, anon;
grant execute on function public.set_push_preference(text, boolean) to authenticated;

alter table public.digest_log drop constraint digest_log_slot_check;
alter table public.digest_log
  add constraint digest_log_slot_check check (
    slot in ('morning', 'evening', 'leave', 'recap')
    or slot ~ '^(pickup|event|task):[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  );

notify pgrst, 'reload schema';

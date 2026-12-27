-- Occasions that come back every year: birthdays, days of remembrance, anniversaries.
--
-- One row per occasion with month and day (the year is only the year of birth, optional, for "turns 40").
-- Real names and dates live only here in the database, never in the repository.
-- Same access as the other family tables: admin and family read and write, guests see nothing.
-- `remind_days` = how many days before the occasion the reminder comes (0 = only on the day itself); the reminder
-- on the day itself always comes.
-- push_preferences gets the switch `occasions`; digest_log learns the slot 'occasion:<id>'.

create table public.family_occasions (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  kind text not null default 'birthday' check (kind in ('birthday', 'deathday', 'anniversary', 'other')),
  month smallint not null check (month between 1 and 12),
  day smallint not null check (
    day between 1 and case month when 2 then 29 when 4 then 30 when 6 then 30 when 9 then 30 when 11 then 30 else 31 end
  ),
  birth_year smallint check (birth_year between 1800 and 2200),
  remind_days smallint not null default 7 check (remind_days between 0 and 60),
  created_at timestamptz not null default now()
);

create index family_occasions_family_idx on public.family_occasions (family_id);

alter table public.family_occasions enable row level security;

create policy family_occasions_select on public.family_occasions
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy family_occasions_insert on public.family_occasions
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy family_occasions_update on public.family_occasions
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy family_occasions_delete on public.family_occasions
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

revoke all on public.family_occasions from anon, authenticated;
grant select, insert, update, delete on public.family_occasions to authenticated;
grant select on public.family_occasions to service_role;

create trigger family_occasions_audit after insert or update or delete on public.family_occasions
  for each row execute function private.log_change();

alter table public.push_preferences add column occasions boolean not null default true;

create or replace function public.set_push_preference(kind text, enabled boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  member_family uuid;
begin
  if kind is null or kind not in ('morning', 'evening', 'entries', 'pickup', 'recap', 'events', 'tasks', 'occasions') then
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
    occasions = case when kind = 'occasions' then enabled else occasions end,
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
    or slot ~ '^(pickup|event|task|occasion):[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  );

notify pgrst, 'reload schema';

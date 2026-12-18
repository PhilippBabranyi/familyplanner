-- Push settings per person: everybody chooses for themselves which kinds of pushes arrive on their phones.
--
-- One row per account, created when the first switch is changed; no row means everything is on. A kind that is
-- switched off here is skipped by the daily-digest function for this account only. Writing goes only through
-- set_push_preference() (so that the family cannot be chosen freely); a person reads only their own row.
--   morning: the morning list    evening: the look at tomorrow (Sunday: the week)
--   entries: "somebody entered something"    pickup: pickup reminder and "time to leave"    recap: monthly recap

create table public.push_preferences (
  user_id uuid primary key,
  family_id uuid not null,
  morning boolean not null default true,
  evening boolean not null default true,
  entries boolean not null default true,
  pickup boolean not null default true,
  recap boolean not null default true,
  updated_at timestamptz not null default now(),
  foreign key (family_id, user_id)
    references public.family_members (family_id, user_id) on delete cascade
);

alter table public.push_preferences enable row level security;

create policy push_preferences_select_own on public.push_preferences
  for select to authenticated
  using (user_id = auth.uid());

revoke all on public.push_preferences from anon, authenticated;
grant select on public.push_preferences to authenticated;
grant select on public.push_preferences to service_role;

create function public.set_push_preference(kind text, enabled boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  member_family uuid;
begin
  if kind is null or kind not in ('morning', 'evening', 'entries', 'pickup', 'recap') then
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
    updated_at = now()
  where user_id = auth.uid();
end;
$$;

revoke all on function public.set_push_preference(text, boolean) from public, anon;
grant execute on function public.set_push_preference(text, boolean) to authenticated;

notify pgrst, 'reload schema';

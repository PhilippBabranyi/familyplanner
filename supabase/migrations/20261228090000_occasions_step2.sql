-- Occasions, step 2: a gift task per occasion and the reminder time per person.
--
-- - family_occasions.gift_task: if on, the reminder `remind_days` before the occasion also puts a task
--   "🎁 Geschenk: <name>" on the list (due on the day of the occasion). `gift_task_year` remembers the year for
--   which that task was made, so there is one task per year however often the timer runs.
-- - push_preferences.occasion_days: how many days before a person wants the reminder for occasions (null = as the
--   occasion says). On the day itself everybody gets the reminder.
-- - The Edge Function (service_role) may add tasks and note the year of the gift task.

alter table public.family_occasions
  add column gift_task boolean not null default false,
  add column gift_task_year smallint check (gift_task_year between 2000 and 2200);

alter table public.push_preferences
  add column occasion_days smallint check (occasion_days between 0 and 60);

grant update (gift_task_year) on public.family_occasions to service_role;
grant insert on public.tasks to service_role;

create or replace function public.set_occasion_days(days integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  member_family uuid;
begin
  if days is not null and (days < 0 or days > 60) then
    raise exception 'days must be between 0 and 60' using errcode = '22023';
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

  update public.push_preferences set occasion_days = days, updated_at = now()
  where user_id = auth.uid();
end;
$$;

revoke all on function public.set_occasion_days(integer) from public, anon;
grant execute on function public.set_occasion_days(integer) to authenticated;

notify pgrst, 'reload schema';

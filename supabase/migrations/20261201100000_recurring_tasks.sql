-- Recurring tasks.
--
-- A series (task_series) describes a rhythm: every day, on chosen weekdays, or on a day of the month. The database
-- creates the real tasks of a series up to 8 weeks ahead, fixed by the calendar: they exist whether or not the
-- previous one was done, so they show up when scrolling through the weeks. Every created task is an ordinary task
-- that can be changed or deleted on its own (for example another person, another day).
--
-- - Saving a series creates its tasks right away.
-- - Changing a series replaces its future tasks that are still open; done and started ones stay.
-- - Deleting a series removes its future open tasks; the others stay as normal tasks.
-- - A daily timer (see docs/recurring-tasks.md) adds the days that came into reach.
-- - A task that was deleted by hand is not created again: every series remembers how far it has been filled.

create table public.task_series (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families (id) on delete cascade,
  title text not null check (length(trim(title)) > 0),
  assignee uuid,
  assignee_person uuid,
  due_time time,
  cash_cents integer check (cash_cents is null or cash_cents >= 0),
  rhythm text not null check (rhythm in ('daily', 'weekly', 'monthly')),
  -- Weekdays 1 (Monday) to 7 (Sunday), for the weekly rhythm.
  weekdays smallint[] not null default '{}',
  -- 1 to 31, for the monthly rhythm. In a shorter month the last day of the month is used.
  day_of_month smallint check (day_of_month between 1 and 31),
  starts_on date not null,
  repeat_until date,
  -- The last day for which tasks were created.
  generated_until date,
  created_by uuid,
  created_at timestamptz not null default now(),
  unique (family_id, id),
  constraint task_series_one_assignee check (assignee is null or assignee_person is null),
  constraint task_series_weekdays_valid check (weekdays <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]),
  constraint task_series_weekly_needs_days check (rhythm <> 'weekly' or cardinality(weekdays) > 0),
  constraint task_series_monthly_needs_day check (rhythm <> 'monthly' or day_of_month is not null),
  constraint task_series_until_valid check (repeat_until is null or repeat_until >= starts_on),
  foreign key (family_id, assignee)
    references public.family_members (family_id, user_id) on delete set null (assignee),
  foreign key (family_id, assignee_person)
    references public.household_people (family_id, id) on delete set null (assignee_person)
);

create index task_series_family_id_idx on public.task_series (family_id);

alter table public.tasks
  add column series_id uuid,
  add constraint tasks_series_fkey foreign key (family_id, series_id)
    references public.task_series (family_id, id) on delete set null (series_id);

create unique index tasks_series_day_key on public.tasks (series_id, due_on) where series_id is not null;

alter table public.task_series enable row level security;

revoke all on public.task_series from anon, authenticated;
grant select, insert, update, delete on public.task_series to authenticated;

-- Admin and family manage series; guests see none.
create policy task_series_select on public.task_series
  for select to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));
create policy task_series_insert on public.task_series
  for insert to authenticated
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy task_series_update on public.task_series
  for update to authenticated
  using (private.family_role(family_id) in ('admin', 'family'))
  with check (private.family_role(family_id) in ('admin', 'family'));
create policy task_series_delete on public.task_series
  for delete to authenticated
  using (private.family_role(family_id) in ('admin', 'family'));

create trigger task_series_stamp_created_by
  before insert on public.task_series
  for each row execute function private.stamp_created_by();

create trigger task_series_audit after insert or update or delete on public.task_series
  for each row execute function private.log_change();

-- Today in the family's time zone.
create function private.berlin_today() returns date
language sql
stable
set search_path = ''
as $$ select (now() at time zone 'Europe/Berlin')::date $$;

-- Creates the missing tasks of one series, up to 8 weeks from today.
create function private.fill_task_series(p_series uuid) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.task_series;
  first_day date;
  last_day date;
begin
  select * into s from public.task_series where id = p_series;
  if not found then
    return;
  end if;
  first_day := greatest(s.starts_on, coalesce(s.generated_until + 1, private.berlin_today()), private.berlin_today());
  last_day := least(coalesce(s.repeat_until, 'infinity'::date), private.berlin_today() + 56);
  if first_day > last_day then
    return;
  end if;

  insert into public.tasks (family_id, title, assignee, assignee_person, due_on, due_time, cash_cents, series_id, created_by)
  select s.family_id, s.title, s.assignee, s.assignee_person, d::date, s.due_time, s.cash_cents, s.id, s.created_by
  from generate_series(first_day, last_day, interval '1 day') as d
  where case s.rhythm
    when 'daily' then true
    when 'weekly' then extract(isodow from d)::smallint = any (s.weekdays)
    else extract(day from d)::int = least(
      s.day_of_month,
      extract(day from (date_trunc('month', d) + interval '1 month - 1 day'))::int
    )
  end
  -- A day that already has a task of the series (one that is done and was kept) is left alone.
  on conflict (series_id, due_on) where series_id is not null do nothing;

  update public.task_series set generated_until = last_day where id = s.id;
end;
$$;

-- A new or changed series: replace the future tasks that are still open, then fill up.
create function private.task_series_saved() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    delete from public.tasks
      where series_id = new.id and status = 'open' and due_on >= private.berlin_today();
    update public.task_series set generated_until = null where id = new.id;
  end if;
  perform private.fill_task_series(new.id);
  return null;
end;
$$;

-- Only changes to the rule itself restart the series, not the bookkeeping of generated_until.
create trigger task_series_fill
  after insert or update of title, assignee, assignee_person, due_time, cash_cents, rhythm, weekdays,
    day_of_month, starts_on, repeat_until
  on public.task_series
  for each row execute function private.task_series_saved();

create function private.task_series_removed() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.tasks
    where series_id = old.id and status = 'open' and due_on >= private.berlin_today();
  return old;
end;
$$;

create trigger task_series_cleanup
  before delete on public.task_series
  for each row execute function private.task_series_removed();

-- For the daily timer.
create function private.fill_all_task_series() returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  one uuid;
begin
  for one in select id from public.task_series loop
    perform private.fill_task_series(one);
  end loop;
end;
$$;

revoke all on function private.berlin_today() from public, anon, authenticated;
revoke all on function private.fill_task_series(uuid) from public, anon, authenticated;
revoke all on function private.task_series_saved() from public, anon, authenticated;
revoke all on function private.task_series_removed() from public, anon, authenticated;
revoke all on function private.fill_all_task_series() from public, anon, authenticated;

notify pgrst, 'reload schema';

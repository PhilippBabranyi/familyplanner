-- Tests for recurring tasks (pgTAP). All people and data are invented.
begin;
select plan(18);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a2', 'sam@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'guest@example.test'),
  ('00000000-0000-0000-0000-0000000000a9', 'stranger@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a2', 'Sam', 'family'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Guest', 'guest'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a9', 'Stranger', 'admin');

-- Daily: today and the 56 days after it, every day once, with the data of the series.
insert into public.task_series (id, family_id, title, assignee, due_time, cash_cents, rhythm, starts_on)
values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000f1', 'Water the plants',
        '00000000-0000-0000-0000-0000000000a2', '18:30', 250, 'daily', private.berlin_today());
select is(
  (select count(*)::int from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e1'),
  57, 'a daily series fills 8 weeks ahead, today included'
);
select is(
  (select count(distinct due_on)::int from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e1'),
  57, 'no day twice'
);
select is(
  (select max(due_on) from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e1'),
  private.berlin_today() + 56, 'it reaches 56 days ahead'
);
select results_eq(
  $$select title, assignee, due_time, cash_cents from public.tasks
    where series_id = '00000000-0000-0000-0000-0000000000e1' limit 1$$,
  $$values ('Water the plants'::text, '00000000-0000-0000-0000-0000000000a2'::uuid, '18:30'::time, 250)$$,
  'every task carries title, person, time and amount of the series'
);

-- Weekly on Mondays and Thursdays.
insert into public.task_series (id, family_id, title, rhythm, weekdays, starts_on)
values ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000f1', 'Bins out',
        'weekly', array[1, 4], private.berlin_today());
select is(
  (select count(*)::int from public.tasks
   where series_id = '00000000-0000-0000-0000-0000000000e2' and extract(isodow from due_on) not in (1, 4)),
  0, 'a weekly series only creates tasks on its weekdays'
);
select ok(
  (select count(*) from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e2') in (16, 17),
  'two weekdays over 8 weeks are 16 or 17 tasks'
);

-- Monthly on the 31st: in shorter months the last day of the month.
insert into public.task_series (id, family_id, title, rhythm, day_of_month, starts_on)
values ('00000000-0000-0000-0000-0000000000e3', '00000000-0000-0000-0000-0000000000f1', 'Pay the club',
        'monthly', 31, private.berlin_today());
select ok(
  (select count(*) from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e3') >= 1
  and not exists (
    select 1 from public.tasks
    where series_id = '00000000-0000-0000-0000-0000000000e3'
      and extract(day from due_on)::int <>
        extract(day from (date_trunc('month', due_on) + interval '1 month - 1 day'))::int
  ),
  'on the 31st every month ends on its last day, however short it is'
);

-- A series with an end date and one that starts later.
insert into public.task_series (id, family_id, title, rhythm, starts_on, repeat_until)
values ('00000000-0000-0000-0000-0000000000e4', '00000000-0000-0000-0000-0000000000f1', 'Short run',
        'daily', private.berlin_today(), private.berlin_today() + 2);
select is(
  (select count(*)::int from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e4'),
  3, 'the end date is respected'
);
insert into public.task_series (id, family_id, title, rhythm, starts_on)
values ('00000000-0000-0000-0000-0000000000e5', '00000000-0000-0000-0000-0000000000f1', 'Later',
        'daily', private.berlin_today() + 10);
select is(
  (select min(due_on) from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e5'),
  private.berlin_today() + 10, 'nothing is created before the start day'
);

-- A task deleted by hand does not come back when the timer adds new days.
delete from public.tasks
  where series_id = '00000000-0000-0000-0000-0000000000e1' and due_on = private.berlin_today() + 3;
do $$ begin perform private.fill_all_task_series(); end $$;
select is(
  (select count(*)::int from public.tasks
   where series_id = '00000000-0000-0000-0000-0000000000e1' and due_on = private.berlin_today() + 3),
  0, 'a deleted occurrence stays deleted'
);
select is(
  (select count(*)::int from public.tasks where series_id = '00000000-0000-0000-0000-0000000000e1'),
  56, 'and the timer does not create anything twice'
);

-- Changing the series replaces the future open tasks; a task that is done stays.
update public.tasks set status = 'done'
  where series_id = '00000000-0000-0000-0000-0000000000e1' and due_on = private.berlin_today() + 1;
update public.task_series set title = 'Water the herbs' where id = '00000000-0000-0000-0000-0000000000e1';
select is(
  (select count(*)::int from public.tasks
   where series_id = '00000000-0000-0000-0000-0000000000e1' and title = 'Water the herbs'),
  56, 'open future tasks get the new title'
);
select is(
  (select title from public.tasks
   where series_id = '00000000-0000-0000-0000-0000000000e1' and due_on = private.berlin_today() + 1),
  'Water the plants', 'a task that is done keeps what it was'
);

-- Deleting the series removes the open future tasks and keeps the done one as a normal task.
delete from public.task_series where id = '00000000-0000-0000-0000-0000000000e1';
select is(
  (select count(*)::int from public.tasks where title in ('Water the herbs', 'Water the plants')), 1,
  'only the finished task is left after the series is deleted'
);
select is(
  (select series_id from public.tasks where title = 'Water the plants'), null,
  'and it no longer belongs to a series'
);

-- Who may do what.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.task_series), 0, 'a guest sees no series');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
select lives_ok(
  $$insert into public.task_series (family_id, title, rhythm, starts_on)
    values ('00000000-0000-0000-0000-0000000000f1', 'Family made', 'daily', current_date + 400)$$,
  'a family member can create a series'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a9","role":"authenticated"}', true);
select throws_ok(
  $$insert into public.task_series (family_id, title, rhythm, starts_on)
    values ('00000000-0000-0000-0000-0000000000f1', 'Not my family', 'daily', current_date + 400)$$,
  '42501', null, 'somebody from another family cannot create a series'
);

select * from finish();
rollback;

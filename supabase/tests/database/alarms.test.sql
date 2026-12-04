-- Tests for the alarm lead times (pgTAP). All people and data are invented.
begin;
select plan(10);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a2', 'sam@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'helper@example.test');

insert into public.families (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Test Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a2', 'Sam', 'family'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Helper', 'guest');

insert into public.calendar_items (id, family_id, title, starts_on, at_time, assignee) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', 'Dentist', '2026-12-03', '09:00',
   '00000000-0000-0000-0000-0000000000a2');
insert into public.tasks (id, family_id, title, due_on, due_time) values
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1', 'Call school', '2026-12-03', '08:00');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select is(
  (select alarm_minutes from public.calendar_items where title = 'Dentist'), null,
  'there is no alarm unless one is set'
);
select lives_ok(
  $$update public.calendar_items set alarm_minutes = 60 where title = 'Dentist'$$,
  'a family member can set an alarm on an appointment'
);
select is((select alarm_minutes::int from public.calendar_items where title = 'Dentist'), 60, 'the lead time is kept');
select lives_ok(
  $$update public.tasks set alarm_minutes = 30 where title = 'Call school'$$,
  'a family member can set an alarm on a task'
);
select lives_ok(
  $$update public.calendar_items set alarm_minutes = null where title = 'Dentist'$$,
  'the alarm can be switched off again'
);
select lives_ok(
  $$update public.tasks set alarm_minutes = 0 where title = 'Call school'$$,
  'the alarm may ring at the time itself (zero minutes before)'
);
select throws_ok(
  $$update public.tasks set alarm_minutes = -1 where title = 'Call school'$$,
  '23514', null, 'the lead time is never negative'
);
update public.tasks set alarm_minutes = 30 where title = 'Call school';
select throws_ok(
  $$update public.tasks set alarm_minutes = 1441 where title = 'Call school'$$,
  '23514', null, 'the lead time is at most one day'
);

-- A guest cannot change anything.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
update public.tasks set alarm_minutes = 15 where title = 'Call school';
select is(
  (select count(*)::int from public.tasks), 0, 'a guest sees no tasks'
);

-- Sam still sees the value that Sam set: the guest changed nothing.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
select is(
  (select alarm_minutes::int from public.tasks where title = 'Call school'), 30,
  'a guest cannot change the alarm of a task'
);

select * from finish();
rollback;

-- Tests for the reminder the day before a task is due (pgTAP). All people and data are invented.
begin;
select plan(8);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a2', 'sam@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'helper@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a2', 'Sam', 'family'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Helper', 'guest');

-- The server remembers one reminder per task and day.
select lives_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'task:00000000-0000-0000-0000-00000000c001')$$,
  'the slot of a task reminder can be remembered'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'task:00000000-0000-0000-0000-00000000c001')$$,
  '23505', null, 'the same task on the same day is remembered only once'
);
select lives_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-08', 'task:00000000-0000-0000-0000-00000000c001')$$,
  'the same task on another day (a series of tasks) gets its own reminder'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'task:not-an-id')$$,
  '23514', null, 'a slot that is not a task id is refused'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select lives_ok($$select public.set_push_preference('tasks', false)$$, 'a family member can switch the task reminder off');
select is((select tasks from public.push_preferences), false, 'it is off afterwards');
select is(
  (select morning and evening and entries and pickup and recap and events from public.push_preferences), true,
  'all other kinds stay on'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select throws_ok(
  $$select public.set_push_preference('tasks', false)$$, '42501', null, 'a guest cannot change the settings'
);

select * from finish();
rollback;

-- Tests for the reminder time of an appointment (pgTAP). All people and data are invented.
begin;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a4', 'stranger@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a4', 'Stranger', 'admin');

insert into public.calendar_items (id, family_id, title, starts_on, at_time) values
  ('00000000-0000-0000-0000-00000000c001', '00000000-0000-0000-0000-0000000000f1', 'Old appointment',
   '2026-12-03', '09:00');

select is(
  (select remind_minutes from public.calendar_items where id = '00000000-0000-0000-0000-00000000c001'), 60,
  'an appointment that exists already is reminded 60 minutes before, as it always was'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.calendar_items (family_id, title, starts_on, at_time, remind_minutes)
    values ('00000000-0000-0000-0000-0000000000f1', 'Dentist', '2026-12-04', '15:30', 1440)$$,
  'a family member can choose one day before'
);
select lives_ok(
  $$update public.calendar_items set remind_minutes = -1
    where id = '00000000-0000-0000-0000-00000000c001'$$,
  'the reminder can be switched off with -1'
);
select is(
  (select remind_minutes from public.calendar_items where id = '00000000-0000-0000-0000-00000000c001'), -1,
  'the switched-off reminder is stored'
);
select lives_ok(
  $$update public.calendar_items set remind_minutes = 15
    where id = '00000000-0000-0000-0000-00000000c001'$$,
  '15 minutes is allowed'
);
select throws_ok(
  $$update public.calendar_items set remind_minutes = 45
    where id = '00000000-0000-0000-0000-00000000c001'$$,
  '23514', null,
  'a value the app does not offer is refused'
);
select throws_ok(
  $$update public.calendar_items set remind_minutes = null
    where id = '00000000-0000-0000-0000-00000000c001'$$,
  '23502', null,
  'null is refused: every appointment has a reminder setting'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.calendar_items where remind_minutes is not null), 0,
  'another family cannot see the appointments at all'
);
select results_eq(
  $$update public.calendar_items set remind_minutes = 120 returning 1$$,
  $$select 1 where false$$,
  'another family cannot change the reminder either'
);

select * from finish();
rollback;

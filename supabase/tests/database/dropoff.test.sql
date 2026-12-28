-- Tests for the drop-off (Wegbringen) (pgTAP). All people are invented.
begin;
select plan(21);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a2', 'sam@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'helper@example.test'),
  ('00000000-0000-0000-0000-0000000000a4', 'stranger@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a2', 'Sam', 'family'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Helper', 'guest'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a4', 'Stranger', 'admin');

insert into public.household_people (id, family_id, display_name, has_pickup) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000f1', 'Kim', true),
  ('00000000-0000-0000-0000-0000000000c9', '00000000-0000-0000-0000-0000000000f2', 'Other Kid', true);

insert into public.dropoff_times (family_id, person_id, weekday, dropoff_time) values
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000c9', 1, '08:30');

-- The server remembers one reminder per child and day.
select lives_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'dropoff:00000000-0000-0000-0000-0000000000c1')$$,
  'the slot of a drop-off reminder can be remembered'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'dropoff:00000000-0000-0000-0000-0000000000c1')$$,
  '23505', null, 'the same drop-off on the same day is remembered only once'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'dropoff:nope')$$,
  '23514', null, 'a slot that is not a child id is refused'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.dropoff_times (family_id, person_id, weekday, dropoff_time)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 1, '08:30')$$,
  'a family member can enter a drop-off time'
);
select throws_ok(
  $$insert into public.dropoff_times (family_id, person_id, weekday, dropoff_time)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 8, '08:30')$$,
  '23514', null, 'there is no eighth weekday'
);
select throws_ok(
  $$insert into public.dropoff_times (family_id, person_id, weekday, dropoff_time)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 1, '08:00')$$,
  '23505', null, 'one time per child and weekday'
);
select throws_ok(
  $$insert into public.dropoff_times (family_id, person_id, weekday, dropoff_time)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c9', 2, '08:30')$$,
  '23503', null, 'a child of another family is refused'
);
select lives_ok(
  $$insert into public.dropoff_drivers (family_id, person_id, day, driver)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-02',
            '00000000-0000-0000-0000-0000000000a1')$$,
  'somebody can be entered for a day'
);
select throws_ok(
  $$insert into public.dropoff_drivers (family_id, person_id, day, driver)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-03',
            '00000000-0000-0000-0000-0000000000a4')$$,
  '23503', null, 'a person of another family cannot be the driver'
);
select lives_ok(
  $$insert into public.dropoff_overrides (family_id, person_id, day, dropoff_time)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-04', '08:00')$$,
  'a day can have another time'
);
select lives_ok(
  $$insert into public.dropoff_overrides (family_id, person_id, day, dropoff_time)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-05', null)$$,
  'a day can have no drop-off (null)'
);
select lives_ok(
  $$insert into public.dropoff_settings (family_id, person_id, default_driver)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1',
            '00000000-0000-0000-0000-0000000000a1')$$,
  'a standing driver can be entered'
);
select is(
  (select remind_minutes from public.dropoff_settings), 30::smallint, 'the reminder is 30 minutes before by default'
);
select throws_ok(
  $$update public.dropoff_settings set remind_minutes = 2$$,
  '23514', null, 'a reminder lead of 2 minutes is refused'
);
select is(
  (select count(*) from public.dropoff_times), 1::bigint, 'only the own family is visible'
);

-- A guest sees and writes nothing.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is((select count(*) from public.dropoff_times), 0::bigint, 'a guest sees no drop-off times');
select throws_ok(
  $$insert into public.dropoff_times (family_id, person_id, weekday, dropoff_time)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 3, '08:30')$$,
  '42501', null, 'a guest cannot enter a time'
);

-- Somebody of another family sees nothing of ours.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}', true);
select is((select count(*) from public.dropoff_drivers), 0::bigint, 'another family sees no drivers');

-- The server may read all four tables, and nothing else.
reset role;
select ok(
  has_table_privilege('service_role', 'public.dropoff_settings', 'select')
  and has_table_privilege('service_role', 'public.dropoff_times', 'select')
  and has_table_privilege('service_role', 'public.dropoff_drivers', 'select')
  and has_table_privilege('service_role', 'public.dropoff_overrides', 'select'),
  'the server may read the drop-off tables'
);
select ok(
  not has_table_privilege('service_role', 'public.dropoff_times', 'insert'),
  'the server may not write them'
);
select ok(
  not has_table_privilege('anon', 'public.dropoff_times', 'select'),
  'nobody without a login sees them'
);

select * from finish();
rollback;

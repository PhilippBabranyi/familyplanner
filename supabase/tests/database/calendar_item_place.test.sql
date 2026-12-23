-- Tests for the place of an appointment (pgTAP). All people and data are invented.
begin;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'helper@example.test'),
  ('00000000-0000-0000-0000-0000000000a4', 'stranger@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Helper', 'guest'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a4', 'Stranger', 'admin');

insert into public.calendar_items (id, family_id, title, starts_on, at_time) values
  ('00000000-0000-0000-0000-00000000c001', '00000000-0000-0000-0000-0000000000f1', 'Old appointment',
   '2026-12-03', '09:00');

select is(
  (select place from public.calendar_items where id = '00000000-0000-0000-0000-00000000c001'), '',
  'an appointment that exists already has an empty place, not null'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.calendar_items (family_id, title, starts_on, at_time, place)
    values ('00000000-0000-0000-0000-0000000000f1', 'Swimming', '2026-12-04', '15:30', 'Test Pool')$$,
  'a family member can write an appointment with a place'
);
select lives_ok(
  $$update public.calendar_items set place = 'School'
    where id = '00000000-0000-0000-0000-00000000c001'$$,
  'the place of an existing appointment can be changed'
);
select is(
  (select place from public.calendar_items where id = '00000000-0000-0000-0000-00000000c001'), 'School',
  'the changed place is stored'
);
select lives_ok(
  $$update public.calendar_items set place = ''
    where id = '00000000-0000-0000-0000-00000000c001'$$,
  'the place can be removed again with empty text'
);
select throws_ok(
  $$insert into public.calendar_items (family_id, title, starts_on, at_time, place)
    values ('00000000-0000-0000-0000-0000000000f1', 'Too long', '2026-12-04', '10:00', repeat('x', 101))$$,
  '23514', null, 'a place longer than 100 characters is refused'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.calendar_items where place <> ''), 0,
  'a guest sees no appointments and therefore no places'
);

select * from finish();
rollback;

-- Tests for occasions that come back every year (birthdays, days of remembrance; also the push switch) (pgTAP). All people are invented.
begin;
select plan(28);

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

insert into public.family_occasions (family_id, name, month, day) values
  ('00000000-0000-0000-0000-0000000000f2', 'Stranger Birthday', 3, 3);

-- The server remembers one reminder per occasion and day.
select lives_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'occasion:00000000-0000-0000-0000-00000000d001')$$,
  'the slot of an occasion reminder can be remembered'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'occasion:00000000-0000-0000-0000-00000000d001')$$,
  '23505', null, 'the same occasion on the same day is remembered only once'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'occasion:not-an-id')$$,
  '23514', null, 'a slot that is not an occasion id is refused'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.family_occasions (family_id, name, kind, month, day, birth_year)
    values ('00000000-0000-0000-0000-0000000000f1', 'Anna Test', 'birthday', 5, 17, 1980)$$,
  'a family member can enter a birthday'
);
select lives_ok(
  $$insert into public.family_occasions (family_id, name, kind, month, day)
    values ('00000000-0000-0000-0000-0000000000f1', 'Oma Test', 'deathday', 11, 2)$$,
  'a day of remembrance without a year is fine'
);
select lives_ok(
  $$insert into public.family_occasions (family_id, name, month, day)
    values ('00000000-0000-0000-0000-0000000000f1', 'Leap Test', 2, 29)$$,
  'the 29th of February is allowed (it is celebrated on the 28th in other years)'
);
select throws_ok(
  $$insert into public.family_occasions (family_id, name, month, day)
    values ('00000000-0000-0000-0000-0000000000f1', 'Nope', 2, 30)$$,
  '23514', null, 'the 30th of February does not exist'
);
select throws_ok(
  $$insert into public.family_occasions (family_id, name, month, day)
    values ('00000000-0000-0000-0000-0000000000f1', 'Nope', 4, 31)$$,
  '23514', null, 'the 31st of April does not exist'
);
select throws_ok(
  $$insert into public.family_occasions (family_id, name, kind, month, day)
    values ('00000000-0000-0000-0000-0000000000f1', 'Nope', 'party', 4, 1)$$,
  '23514', null, 'an unknown kind is refused'
);
select throws_ok(
  $$insert into public.family_occasions (family_id, name, month, day)
    values ('00000000-0000-0000-0000-0000000000f1', '   ', 4, 1)$$,
  '23514', null, 'an occasion without a name is refused'
);
select throws_ok(
  $$insert into public.family_occasions (family_id, name, month, day, remind_days)
    values ('00000000-0000-0000-0000-0000000000f1', 'Nope', 4, 1, 61)$$,
  '23514', null, 'a reminder more than 60 days ahead is refused'
);
select is(
  (select count(*)::int from public.family_occasions), 3,
  'a family sees its own occasions and not those of another family'
);
select throws_ok(
  $$insert into public.family_occasions (family_id, name, month, day)
    values ('00000000-0000-0000-0000-0000000000f2', 'Intruder', 4, 1)$$,
  '42501', null, 'nobody can write an occasion into another family'
);
select lives_ok($$select public.set_push_preference('occasions', false)$$, 'the reminder for occasions can be switched off');
select is(
  (select occasions from public.push_preferences), false, 'it is off afterwards'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.family_occasions), 0,
  'a guest sees no occasions'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
select lives_ok(
  $$insert into public.family_occasions (family_id, name, month, day, gift_task)
    values ('00000000-0000-0000-0000-0000000000f1', 'Gift Test', 6, 6, true)$$,
  'an occasion can ask for a gift task'
);
select is(
  (select gift_task_year from public.family_occasions where name = 'Gift Test'), null::smallint,
  'no gift task has been made yet'
);
select is(
  (select gift_task from public.family_occasions where name = 'Anna Test'), false,
  'the gift task is off unless it is asked for'
);
select lives_ok($$select public.set_occasion_days(14)$$, 'a family member can choose the reminder time for occasions');
select is((select occasion_days from public.push_preferences), 14::smallint, 'it is saved');
select lives_ok($$select public.set_occasion_days(null)$$, 'and can go back to "as the occasion says"');
select is((select occasion_days from public.push_preferences), null::smallint, 'which is saved as nothing');
select throws_ok($$select public.set_occasion_days(61)$$, '22023', null, 'more than 60 days is refused');
select throws_ok($$select public.set_occasion_days(-1)$$, '22023', null, 'a negative number is refused');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select throws_ok($$select public.set_occasion_days(3)$$, '42501', null, 'a guest cannot change the setting');

select ok(has_table_privilege('service_role', 'public.tasks', 'INSERT'), 'the server may add the gift task');
select ok(
  has_column_privilege('service_role', 'public.family_occasions', 'gift_task_year', 'UPDATE'),
  'the server may note the year of the gift task'
);

select * from finish();
rollback;

-- Tests for the push settings per person (pgTAP). All people and data are invented.
begin;
select plan(11);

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

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select is((select count(*)::int from public.push_preferences), 0, 'nobody has a row before changing a switch');

select lives_ok($$select public.set_push_preference('morning', false)$$, 'a family member can switch a kind off');
select is(
  (select morning from public.push_preferences), false, 'the kind is off afterwards'
);
select is(
  (select evening and entries and pickup and recap from public.push_preferences), true,
  'all other kinds stay on'
);

select public.set_push_preference('evening', false);
select public.set_push_preference('morning', true);
select is(
  (select array[morning, evening]::text[] from public.push_preferences), array['true', 'false'],
  'switches change one by one, and a second change does not make a second row'
);
select is((select count(*)::int from public.push_preferences), 1, 'still one row for the person');

select throws_ok(
  $$select public.set_push_preference('everything', false)$$, '22023', null, 'an unknown kind is refused'
);
select throws_ok(
  $$insert into public.push_preferences (user_id, family_id)
    values ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000f1')$$,
  '42501', null, 'the table cannot be written directly'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
select is((select count(*)::int from public.push_preferences), 0, 'another person does not see the row of Sam');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select throws_ok(
  $$select public.set_push_preference('morning', false)$$, '42501', null, 'a guest cannot change push settings'
);

reset role;
set local role service_role;
select is(
  (select count(*)::int from public.push_preferences where evening = false), 1,
  'the push function can read what people switched off'
);

select * from finish();
rollback;

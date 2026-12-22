-- Tests for the named places of a family (pgTAP). All people and places are invented.
begin;
select plan(9);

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

insert into public.family_places (family_id, name, search) values
  ('00000000-0000-0000-0000-0000000000f2', 'Zuhause', 'Testhausen');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.family_places (family_id, name, search)
    values ('00000000-0000-0000-0000-0000000000f1', 'Zuhause', 'Musterstadt')$$,
  'a family member can enter a place'
);
select lives_ok(
  $$insert into public.family_places (family_id, name, search)
    values ('00000000-0000-0000-0000-0000000000f1', 'Schule', 'Beispielburg')$$,
  'a second place with another name is fine'
);
select throws_ok(
  $$insert into public.family_places (family_id, name, search)
    values ('00000000-0000-0000-0000-0000000000f1', ' zuhause ', 'Anderswo')$$,
  '23505', null, 'the same name twice is refused, whatever the case or the blanks'
);
select throws_ok(
  $$insert into public.family_places (family_id, name, search)
    values ('00000000-0000-0000-0000-0000000000f1', '   ', 'Anderswo')$$,
  '23514', null, 'a place without a name is refused'
);
select throws_ok(
  $$insert into public.family_places (family_id, name, search)
    values ('00000000-0000-0000-0000-0000000000f1', 'Far', repeat('x', 101))$$,
  '23514', null, 'a search text longer than 100 characters is refused'
);
select is(
  (select count(*)::int from public.family_places), 2,
  'a family sees its own places and not those of another family'
);
select throws_ok(
  $$insert into public.family_places (family_id, name, search)
    values ('00000000-0000-0000-0000-0000000000f2', 'Intruder', 'Nowhere')$$,
  '42501', null, 'nobody can write a place into another family'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.family_places), 0,
  'a guest sees no places'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}', true);
select is(
  (select search from public.family_places where name = 'Zuhause'), 'Testhausen',
  'the stranger sees only the place of the own family'
);

select * from finish();
rollback;

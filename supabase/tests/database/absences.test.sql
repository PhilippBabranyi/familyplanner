-- Tests for absences (pgTAP). All people and data are invented.
begin;
select plan(8);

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

select lives_ok(
  $$insert into public.absences (family_id, label, starts_on, ends_on, people)
    values ('00000000-0000-0000-0000-0000000000f1', 'Holiday', '2026-12-20', '2026-12-30',
            array['00000000-0000-0000-0000-0000000000a1', 'person:test-kid'])$$,
  'a family member can enter an absence of some people'
);
select lives_ok(
  $$insert into public.absences (family_id, label, starts_on, ends_on)
    values ('00000000-0000-0000-0000-0000000000f1', 'Whole family away', '2027-01-02', '2027-01-02')$$,
  'no people means the whole family, and one day is fine'
);
select is(
  (select people from public.absences where label = 'Whole family away'), '{}'::text[],
  'an absence without people is stored as empty list'
);
select throws_ok(
  $$insert into public.absences (family_id, label, starts_on, ends_on)
    values ('00000000-0000-0000-0000-0000000000f1', 'Backwards', '2026-12-30', '2026-12-20')$$,
  '23514', null, 'an absence cannot end before it starts'
);
select throws_ok(
  $$insert into public.absences (family_id, label, starts_on, ends_on)
    values ('00000000-0000-0000-0000-0000000000f2', 'Not mine', '2026-12-20', '2026-12-21')$$,
  '42501', null, 'nobody can enter an absence for another family'
);
delete from public.absences where label = 'Holiday';
select is((select count(*)::int from public.absences), 1, 'an absence can be removed again');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is((select count(*)::int from public.absences), 0, 'a guest sees no absences');
select throws_ok(
  $$insert into public.absences (family_id, label, starts_on, ends_on)
    values ('00000000-0000-0000-0000-0000000000f1', 'Guest', '2026-12-20', '2026-12-21')$$,
  '42501', null, 'a guest cannot enter an absence'
);

select * from finish();
rollback;

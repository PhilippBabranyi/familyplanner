-- Tests for "cash is at hand" marks (pgTAP). All people and data are invented.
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

-- Sam (family) can mark an entry, and the same entry on another day separately.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.cash_ready (family_id, source_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b1', '2026-12-01')$$,
  'a family member can mark cash as at hand'
);
select lives_ok(
  $$insert into public.cash_ready (family_id, source_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b1', '2026-12-08')$$,
  'a weekly entry is marked per day'
);
select throws_ok(
  $$insert into public.cash_ready (family_id, source_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b1', '2026-12-01')$$,
  '23505', null, 'the same entry on the same day cannot be marked twice'
);
select is((select count(*)::int from public.cash_ready), 2, 'a family member sees the marks');
select throws_ok(
  $$insert into public.cash_ready (family_id, source_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000b1', '2026-12-02')$$,
  '42501', null, 'nobody can mark cash for another family'
);

delete from public.cash_ready where on_date = '2026-12-08';
select is((select count(*)::int from public.cash_ready), 1, 'a mark can be removed again');

-- A guest sees nothing and cannot mark.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is((select count(*)::int from public.cash_ready), 0, 'a guest sees no marks');
select throws_ok(
  $$insert into public.cash_ready (family_id, source_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b2', '2026-12-02')$$,
  '42501', null, 'a guest cannot mark cash'
);

select * from finish();
rollback;

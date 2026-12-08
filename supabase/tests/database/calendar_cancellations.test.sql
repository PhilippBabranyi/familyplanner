-- Tests for "an appointment is cancelled" marks (pgTAP). All people and data are invented.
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

-- Sam (family) can mark an appointment, and the same one on another day separately.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.calendar_cancellations (family_id, item_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b1', '2026-12-01')$$,
  'a family member can mark an appointment as cancelled'
);
select lives_ok(
  $$insert into public.calendar_cancellations (family_id, item_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b1', '2026-12-08')$$,
  'a weekly appointment is cancelled per day'
);
select throws_ok(
  $$insert into public.calendar_cancellations (family_id, item_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b1', '2026-12-01')$$,
  '23505', null, 'the same appointment on the same day cannot be marked twice'
);
select is((select count(*)::int from public.calendar_cancellations), 2, 'a family member sees the marks');
select throws_ok(
  $$insert into public.calendar_cancellations (family_id, item_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000b1', '2026-12-02')$$,
  '42501', null, 'nobody can mark an appointment of another family'
);

delete from public.calendar_cancellations where on_date = '2026-12-08';
select is((select count(*)::int from public.calendar_cancellations), 1, 'the mark can be removed again, the appointment happens after all');

-- A guest sees nothing and cannot mark.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is((select count(*)::int from public.calendar_cancellations), 0, 'a guest sees no marks');
select throws_ok(
  $$insert into public.calendar_cancellations (family_id, item_id, on_date)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b2', '2026-12-02')$$,
  '42501', null, 'a guest cannot mark an appointment'
);

select * from finish();
rollback;

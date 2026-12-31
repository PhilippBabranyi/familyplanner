-- A signed-in account that belongs to no family at all is inert (pgTAP). All people and data are invented.
--
-- Belt and suspenders for the "sign-ups off" setting: even if a stranger ever managed to create an account
-- (or sign-ups were turned back on by mistake), an account with no family membership must see nothing and must
-- not be able to use any of the privileged functions. The database, not the dashboard setting, is the guarantee.
begin;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a0', 'nobody@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin');

insert into public.tasks (id, family_id, title) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', 'Buy a gift');
insert into public.shopping_items (family_id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Tomatoes');
insert into public.calendar_items (family_id, title, starts_on) values
  ('00000000-0000-0000-0000-0000000000f1', 'Swimming', '2026-12-04');

-- a0 is signed in but is in no family at all (a fresh sign-up).
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a0","role":"authenticated"}', true);
set local role authenticated;

select is((select count(*)::int from public.tasks), 0, 'an account without a family sees no tasks');
select is((select count(*)::int from public.shopping_items), 0, 'an account without a family sees no shopping list');
select is((select count(*)::int from public.calendar_items), 0, 'an account without a family sees no calendar');
select is((select count(*)::int from public.families), 0, 'an account without a family sees no family');
select is((select count(*)::int from public.family_members), 0, 'an account without a family sees no members');

select throws_ok(
  $$select public.register_device('device-token-aaaaaaaaaaaaaaaaaaaaaa')$$,
  '42501', null, 'an account without a family cannot register a push token');
select throws_ok(
  $$select public.set_push_preference('morning', false)$$,
  '42501', null, 'an account without a family cannot change push settings');
select throws_ok(
  $$select public.set_occasion_days(7)$$,
  '42501', null, 'an account without a family cannot change the occasion lead time');
select throws_ok(
  $$select public.set_task_status('00000000-0000-0000-0000-0000000000b1', 'done')$$,
  '42501', null, 'an account without a family cannot change another family''s task');

reset role;
select * from finish();
rollback;

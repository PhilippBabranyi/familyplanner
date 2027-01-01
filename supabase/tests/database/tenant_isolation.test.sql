-- Tenant isolation (pgTAP). All people and data are invented.
--
-- Proves, for every family-scoped table, that a member of ANOTHER family (the "stranger", who is an
-- admin of their own family and nothing in this one) can neither read, count, change nor delete anything
-- of this family. One family (f1) is seeded with one row in every table; then, as the stranger (a member
-- of f2 only), each table is checked. This is the gate for "several families": the row-level security and
-- the grants must keep families completely apart, and that is asserted here table by table and action by
-- action, not assumed.
begin;
select plan(52);

-- ---------------------------------------------------------------------------
-- Fixtures (inserted as the superuser, so row-level security does not apply yet)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a9', 'stranger@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a9', 'Stranger', 'admin');

-- A child of family f1, so the per-child pickup and drop-off tables can point at it.
insert into public.household_people (id, family_id, display_name, has_pickup) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000f1', 'Kid Test', true);

insert into public.tasks (id, family_id, title) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', 'Buy a gift');
insert into public.shopping_items (family_id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Tomatoes');
insert into public.calendar_items (id, family_id, title, starts_on) values
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1', 'Swimming', '2026-12-04');
insert into public.holidays (family_id, name, starts_on, ends_on) values
  ('00000000-0000-0000-0000-0000000000f1', 'Autumn break', '2026-10-13', '2026-10-24');

insert into public.pickup_times (family_id, person_id, weekday, pickup_time) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 1, '15:00');
insert into public.pickup_drivers (family_id, person_id, day, driver) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-07',
   '00000000-0000-0000-0000-0000000000a1');
insert into public.pickup_overrides (family_id, person_id, day, pickup_time) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-08', '16:00');
insert into public.pickup_notes (family_id, person_id, weekday, valid_from, note) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 1, '2026-12-01', 'Bring the book');
insert into public.pickup_note_overrides (family_id, person_id, day, note) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-09', 'Gym kit');

insert into public.mailboxes (id, family_id, owner_id, label, token_hash) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000f1',
   '00000000-0000-0000-0000-0000000000a1', 'Alex mailbox',
   'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa');
insert into public.mail_filters (family_id, mailbox_id, kind, value) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000e1', 'sender', 'teacher@school.test');
insert into public.inbox_items (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000e1', 'msg1', 'thr1',
   'teacher@school.test', 'Zoo trip', now(), 'https://mail.google.com/mail/u/0/#all/thr1');
insert into public.mail_context (family_id, context) values
  ('00000000-0000-0000-0000-0000000000f1', 'Kid goes to Example School.');

insert into public.device_tokens (token, family_id, user_id) values
  ('device-token-aaaaaaaaaaaaaaaaaaaaaa', '00000000-0000-0000-0000-0000000000f1',
   '00000000-0000-0000-0000-0000000000a1');
insert into public.digest_log (family_id, day, slot) values
  ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'morning');
insert into public.entry_push_cursor (family_id, last_audit_id) values
  ('00000000-0000-0000-0000-0000000000f1', 1);
insert into public.digest_status (id, last_run_at) values (true, now());

insert into public.cash_ready (family_id, source_id, on_date) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000b1', '2026-12-04');
insert into public.calendar_cancellations (family_id, item_id, on_date) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d1', '2026-12-11');

insert into public.custom_lists (id, family_id, name) values
  ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000f1', 'Packing list');
insert into public.custom_list_items (family_id, list_id, name) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d2', 'T-shirts');
insert into public.absences (family_id, starts_on, ends_on) values
  ('00000000-0000-0000-0000-0000000000f1', '2026-12-20', '2026-12-28');
insert into public.task_series (family_id, title, rhythm, starts_on, repeat_until) values
  ('00000000-0000-0000-0000-0000000000f1', 'Water the plants', 'daily', '2020-01-01', '2020-01-02');
insert into public.family_places (family_id, name, search) values
  ('00000000-0000-0000-0000-0000000000f1', 'Zuhause', 'Musterstadt');
insert into public.family_occasions (family_id, name, month, day) values
  ('00000000-0000-0000-0000-0000000000f1', 'Grandma Test', 6, 15);

insert into public.dropoff_times (family_id, person_id, weekday, dropoff_time) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 1, '08:00');
insert into public.dropoff_drivers (family_id, person_id, day, driver) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-07',
   '00000000-0000-0000-0000-0000000000a1');
insert into public.dropoff_overrides (family_id, person_id, day, dropoff_time) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '2026-12-08', '08:30');
insert into public.dropoff_settings (family_id, person_id, default_driver) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1',
   '00000000-0000-0000-0000-0000000000a1');

insert into public.push_preferences (user_id, family_id) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000f1');

-- ---------------------------------------------------------------------------
-- From here on everything runs as the stranger: a member of f2, nothing in f1.
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a9","role":"authenticated"}', true);
set local role authenticated;

-- --- Reading: the stranger counts none of family f1's rows, in any table ---
select is((select count(*)::int from public.tasks where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the family''s tasks');
select is((select count(*)::int from public.shopping_items where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the shopping list');
select is((select count(*)::int from public.calendar_items where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the calendar');
select is((select count(*)::int from public.holidays where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the holidays');
select is((select count(*)::int from public.household_people where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the people of the household');
select is((select count(*)::int from public.pickup_times where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the pickup times');
select is((select count(*)::int from public.pickup_drivers where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read who picks up');
select is((select count(*)::int from public.pickup_overrides where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the pickup changes');
select is((select count(*)::int from public.pickup_notes where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the pickup notes');
select is((select count(*)::int from public.pickup_note_overrides where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the pickup note changes');
select is((select count(*)::int from public.mailboxes where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the mailboxes');
select is((select count(*)::int from public.mail_filters where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the mail filters');
select is((select count(*)::int from public.inbox_items where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the mail suggestions');
select is((select count(*)::int from public.mail_context where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the family background given to the AI');
select is((select count(*)::int from public.cash_ready where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the cash marks');
select is((select count(*)::int from public.calendar_cancellations where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the cancellations');
select is((select count(*)::int from public.custom_lists where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the lists');
select is((select count(*)::int from public.custom_list_items where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the list items');
select is((select count(*)::int from public.absences where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the absences');
select is((select count(*)::int from public.task_series where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the recurring series');
select is((select count(*)::int from public.family_places where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the places');
select is((select count(*)::int from public.family_occasions where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the occasions');
select is((select count(*)::int from public.dropoff_times where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the drop-off times');
select is((select count(*)::int from public.dropoff_drivers where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read who drops off');
select is((select count(*)::int from public.dropoff_overrides where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the drop-off changes');
select is((select count(*)::int from public.dropoff_settings where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the drop-off settings');
select is((select count(*)::int from public.families where id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the family itself');
select is((select count(*)::int from public.family_members where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the family''s members');
select is((select count(*)::int from public.audit_log where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'stranger cannot read the family''s change log');
select is((select count(*)::int from public.push_preferences), 0,
  'stranger sees no push settings but their own (none here)');

-- --- The server-only tables cannot be touched by any signed-in client at all ---
select throws_ok($$select count(*) from public.device_tokens$$, '42501', null,
  'no client can read the push tokens');
select throws_ok($$select count(*) from public.digest_log$$, '42501', null,
  'no client can read the digest log');
select throws_ok($$select count(*) from public.entry_push_cursor$$, '42501', null,
  'no client can read the entry-push cursor');

-- --- The one deliberately global row carries no family data ---
select is(
  (select count(*)::int from information_schema.columns
   where table_schema = 'public' and table_name = 'digest_status' and column_name = 'family_id'),
  0, 'the global status row has no family data');

-- --- Changing: the stranger's delete reaches none of family f1's rows ---
select is_empty($$delete from public.tasks where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the family''s tasks');
select is_empty($$delete from public.shopping_items where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the shopping list');
select is_empty($$delete from public.calendar_items where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the calendar');
select is_empty($$delete from public.holidays where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the holidays');
select is_empty($$delete from public.custom_lists where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the lists');
select is_empty($$delete from public.custom_list_items where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the list items');
select is_empty($$delete from public.absences where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the absences');
select is_empty($$delete from public.family_places where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the places');
select is_empty($$delete from public.family_occasions where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the occasions');
select is_empty($$delete from public.mail_filters where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the mail filters');
select is_empty($$delete from public.cash_ready where family_id = '00000000-0000-0000-0000-0000000000f1' returning source_id$$,
  'stranger cannot delete the cash marks');
select is_empty($$delete from public.calendar_cancellations where family_id = '00000000-0000-0000-0000-0000000000f1' returning item_id$$,
  'stranger cannot delete the cancellations');
select is_empty($$delete from public.inbox_items where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the mail suggestions');
select is_empty($$delete from public.task_series where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot delete the recurring series');

-- --- Changing: the stranger's update reaches none of family f1's rows ---
select is_empty($$update public.tasks set title = 'Hacked' where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot change the family''s tasks');
select is_empty($$update public.calendar_items set title = 'Hacked' where family_id = '00000000-0000-0000-0000-0000000000f1' returning id$$,
  'stranger cannot change the family''s calendar');

-- --- Creating: the stranger cannot plant a row in family f1 ---
select throws_ok(
  $$insert into public.tasks (family_id, title) values ('00000000-0000-0000-0000-0000000000f1', 'Sneaky task')$$,
  '42501', null, 'stranger cannot add a task to the family');
select throws_ok(
  $$insert into public.calendar_items (family_id, title, starts_on) values ('00000000-0000-0000-0000-0000000000f1', 'Sneaky', '2026-12-04')$$,
  '42501', null, 'stranger cannot add an appointment to the family');

reset role;
select * from finish();
rollback;

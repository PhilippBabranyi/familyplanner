-- Tests for the change-log retention and erasure (pgTAP). All people and data are invented.
--
-- Proves that removing a family also removes its change log (right to erasure), that another family's log is
-- untouched, and that only the server (service role) may prune old rows, never a client.
begin;
select plan(5);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a9', 'stranger@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a9', 'Stranger', 'admin');

-- A change in each family writes a change-log row (the task tables are logged by trigger).
insert into public.tasks (family_id, title) values
  ('00000000-0000-0000-0000-0000000000f1', 'Buy a gift'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other family task');

select isnt((select count(*)::int from public.audit_log where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'the family has change-log rows to begin with');

-- Remove the family. The cascade deletes its tables (writing more change-log rows); the deferred trigger then
-- clears the whole log of that family. SET CONSTRAINTS forces the deferred trigger to run now, inside the test.
delete from public.families where id = '00000000-0000-0000-0000-0000000000f1';
set constraints all immediate;

select is((select count(*)::int from public.audit_log where family_id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'removing a family erases its change log');
select isnt((select count(*)::int from public.audit_log where family_id = '00000000-0000-0000-0000-0000000000f2'), 0,
  'another family''s change log is untouched');

select ok(has_table_privilege('service_role', 'public.audit_log', 'DELETE'),
  'the nightly cleanup (service role) may prune old change-log rows');
select ok(not has_table_privilege('authenticated', 'public.audit_log', 'DELETE'),
  'a signed-in client cannot delete from the change log');

select * from finish();
rollback;

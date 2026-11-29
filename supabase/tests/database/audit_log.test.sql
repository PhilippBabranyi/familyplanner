-- Tests for the change log (pgTAP). All people and data are invented.
begin;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a2', 'sam@example.test');

insert into public.families (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Test Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a2', 'Sam', 'family');

-- Changes made as Sam are logged with Sam as the author.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

insert into public.tasks (id, family_id, title)
values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1', 'Buy gift');
update public.tasks set title = 'Buy gift and card' where id = '00000000-0000-0000-0000-0000000000d1';
delete from public.tasks where id = '00000000-0000-0000-0000-0000000000d1';

select is(
  (select count(*)::int from public.audit_log), 0, 'a regular family member cannot read the log'
);
select throws_ok(
  $$insert into public.audit_log (family_id, table_name, action)
    values ('00000000-0000-0000-0000-0000000000f1', 'tasks', 'insert')$$,
  '42501', null, 'a client cannot write to the log'
);
select throws_ok(
  $$delete from public.audit_log$$, '42501', null, 'a client cannot delete from the log'
);

-- The admin can read it.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);

select is(
  (select array_agg(action order by id) from public.audit_log where table_name = 'tasks'),
  array['insert', 'update', 'delete'], 'insert, update and delete are all logged'
);
select is(
  (select changed_by from public.audit_log where table_name = 'tasks' and action = 'update'),
  '00000000-0000-0000-0000-0000000000a2'::uuid, 'the log records who made the change'
);
select is(
  (select old_data ->> 'title' from public.audit_log where table_name = 'tasks' and action = 'update'),
  'Buy gift', 'an update keeps the previous values'
);
select is(
  (select new_data ->> 'title' from public.audit_log where table_name = 'tasks' and action = 'update'),
  'Buy gift and card', 'an update keeps the new values'
);
select is(
  (select old_data ->> 'title' from public.audit_log where table_name = 'tasks' and action = 'delete'),
  'Buy gift and card', 'a deleted entry can be recovered from the log'
);
select is(
  (select record_id from public.audit_log where table_name = 'tasks' and action = 'insert'),
  '00000000-0000-0000-0000-0000000000d1', 'the entry id is stored'
);

select * from finish();
rollback;

-- Tests for the push cursor (pgTAP). All people and data are invented.
begin;
select plan(5);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test');
insert into public.families (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Test Family');
insert into public.family_members (family_id, user_id, display_name, role)
values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin');

select ok(
  has_table_privilege('service_role', 'public.entry_push_cursor', 'SELECT')
  and has_table_privilege('service_role', 'public.entry_push_cursor', 'INSERT')
  and has_table_privilege('service_role', 'public.entry_push_cursor', 'UPDATE'),
  'the Edge Function can keep its place'
);
select ok(
  has_table_privilege('service_role', 'public.audit_log', 'SELECT'),
  'the Edge Function can read the change log'
);
select ok(
  not has_table_privilege('authenticated', 'public.entry_push_cursor', 'SELECT')
  and not has_table_privilege('authenticated', 'public.entry_push_cursor', 'INSERT')
  and not has_table_privilege('anon', 'public.entry_push_cursor', 'SELECT'),
  'no client can read or write the cursor'
);

-- A new task made by the app shows up in the change log with its author: that is what the push is built from.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
insert into public.tasks (id, family_id, title, due_on)
values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1', 'Buy gift', '2026-12-05');

select is(
  (select changed_by from public.audit_log where table_name = 'tasks' and action = 'insert'),
  '00000000-0000-0000-0000-0000000000a1'::uuid, 'a new task is logged with its author'
);
select is(
  (select new_data ->> 'due_on' from public.audit_log where table_name = 'tasks' and action = 'insert'),
  '2026-12-05', 'the log keeps the day of the new task'
);

select * from finish();
rollback;

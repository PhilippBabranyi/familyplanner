-- Tests for the note on tasks (pgTAP). All people and data are invented.
begin;
select plan(6);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'helper@example.test'),
  ('00000000-0000-0000-0000-0000000000a4', 'stranger@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Helper', 'guest'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a4', 'Stranger', 'admin');

insert into public.tasks (id, family_id, title) values
  ('00000000-0000-0000-0000-00000000c001', '00000000-0000-0000-0000-0000000000f1', 'Old task without note');

select is(
  (select note from public.tasks where id = '00000000-0000-0000-0000-00000000c001'), '',
  'a task that exists already has an empty note, not null'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.tasks (family_id, title, note)
    values ('00000000-0000-0000-0000-0000000000f1', 'Sign form', 'Bring a pen')$$,
  'a family member can write a task with a note'
);
select lives_ok(
  $$update public.tasks set note = 'Ask Grandma first'
    where id = '00000000-0000-0000-0000-00000000c001'$$,
  'the note of an existing task can be changed'
);
select is(
  (select note from public.tasks where id = '00000000-0000-0000-0000-00000000c001'), 'Ask Grandma first',
  'the changed note is stored'
);
select throws_ok(
  $$insert into public.tasks (family_id, title, note)
    values ('00000000-0000-0000-0000-0000000000f1', 'Too long', repeat('x', 501))$$,
  '23514', null, 'a note longer than 500 characters is refused'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.tasks where note <> ''), 0,
  'a guest sees no tasks and therefore no notes'
);

select * from finish();
rollback;

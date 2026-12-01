-- Tests for finished and archived tasks (pgTAP). All people and data are invented.
begin;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'helper@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Helper', 'guest');

insert into public.tasks (id, family_id, title, status) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000f1', 'Water plants', 'open'),
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000f1', 'Wash car', 'done');

select isnt(
  (select done_at from public.tasks where id = '00000000-0000-0000-0000-0000000000c2'), null,
  'a task inserted as done gets a finish time'
);
select is(
  (select done_at from public.tasks where id = '00000000-0000-0000-0000-0000000000c1'), null,
  'an open task has no finish time'
);

update public.tasks set status = 'done' where id = '00000000-0000-0000-0000-0000000000c1';
select isnt(
  (select done_at from public.tasks where id = '00000000-0000-0000-0000-0000000000c1'), null,
  'finishing a task records when'
);

update public.tasks set archived_at = now() where id = '00000000-0000-0000-0000-0000000000c1';
update public.tasks set status = 'open' where id = '00000000-0000-0000-0000-0000000000c1';
select is(
  (select done_at from public.tasks where id = '00000000-0000-0000-0000-0000000000c1'), null,
  'reopening a task clears the finish time'
);
select is(
  (select archived_at from public.tasks where id = '00000000-0000-0000-0000-0000000000c1'), null,
  'reopening an archived task brings it back'
);

-- Archiving all finished tasks at once, as the app does.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$update public.tasks set archived_at = now() where status = 'done' and archived_at is null$$,
  'a family member can archive finished tasks'
);
select isnt(
  (select archived_at from public.tasks where id = '00000000-0000-0000-0000-0000000000c2'), null,
  'the finished task is archived'
);
select is(
  (select count(*)::int from public.tasks where id = '00000000-0000-0000-0000-0000000000c2'), 1,
  'an archived task is kept, not deleted'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
update public.tasks set archived_at = null where id = '00000000-0000-0000-0000-0000000000c2';
reset role;
select isnt(
  (select archived_at from public.tasks where id = '00000000-0000-0000-0000-0000000000c2'), null,
  'a guest cannot change tasks directly'
);

select * from finish();
rollback;

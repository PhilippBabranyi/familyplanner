-- Tests for the digest status row (pgTAP). All people and data are invented.
begin;
select plan(4);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a9', 'stranger@example.test');
insert into public.families (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Test Family');
insert into public.family_members (family_id, user_id, display_name, role)
values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin');
insert into public.digest_status (id, last_run_at) values (true, now());

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.digest_status), 1, 'a family member can read the status');
select throws_ok(
  $$update public.digest_status set last_error = 'x'$$, '42501', null, 'a family member cannot change it'
);

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a9","role":"authenticated"}', true);
select is((select count(*)::int from public.digest_status), 0, 'someone outside every family sees nothing');

reset role;
select throws_ok(
  $$insert into public.digest_status (id, last_error) values (false, 'x')$$, '23514', null, 'only one row is possible'
);

select * from finish();
rollback;

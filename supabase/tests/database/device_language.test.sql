-- Tests for the language of a push device (pgTAP). All people and data are invented.
begin;
select plan(11);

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

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$select public.register_device(repeat('a', 64), 'en')$$, 'a family member registers a phone in English');
select lives_ok($$select public.register_device(repeat('b', 64))$$, 'the old one-argument call still works');
select lives_ok($$select public.register_device(repeat('c', 64), 'fr')$$, 'an unknown language is accepted and becomes German');
reset role;

select is((select language from public.device_tokens where token = repeat('a', 64)), 'en', 'English is stored');
select is((select language from public.device_tokens where token = repeat('b', 64)), 'de', 'a phone without a language is German');
select is((select language from public.device_tokens where token = repeat('c', 64)), 'de', 'an unknown language is stored as German');

-- Switching the language in the app registers the same phone again
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
select public.register_device(repeat('a', 64), 'de');
select public.register_device(repeat('b', 64), 'en');
reset role;
select is((select language from public.device_tokens where token = repeat('a', 64)), 'de', 'switching to German is stored');
select is((select language from public.device_tokens where token = repeat('b', 64)), 'en', 'switching to English is stored');

-- An older app build registering again does not reset a language that is already known
set local role authenticated;
select public.register_device(repeat('b', 64));
reset role;
select is((select language from public.device_tokens where token = repeat('b', 64)), 'en', 'an older build keeps the stored language');

-- Guest and anon cannot register, with the new function either
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$select public.register_device(repeat('d', 64), 'en')$$, '42501', null, 'a guest cannot register a device');
reset role;
set local role anon;
select throws_ok($$select public.register_device(repeat('e', 64), 'en')$$, '42501', null, 'anon cannot register a device');
reset role;

select * from finish();
rollback;

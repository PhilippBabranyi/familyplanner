-- Tests for the monthly recap slot in digest_log (pgTAP). All data is invented.
begin;
select plan(3);

insert into public.families (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Test Family');

select lives_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'recap')$$,
  'the recap can be logged'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'recap')$$,
  '23505', null, 'the recap is logged once per day'
);
select throws_ok(
  $$insert into public.digest_log (family_id, day, slot)
    values ('00000000-0000-0000-0000-0000000000f1', '2026-12-01', 'weekly')$$,
  '23514', null, 'unknown slots are still refused'
);

select * from finish();
rollback;

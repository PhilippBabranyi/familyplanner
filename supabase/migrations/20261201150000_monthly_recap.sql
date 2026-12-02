-- The monthly recap push is sent once on the 1st; digest_log learns the slot 'recap' to remember that.

alter table public.digest_log drop constraint digest_log_slot_check;
alter table public.digest_log
  add constraint digest_log_slot_check check (
    slot in ('morning', 'evening', 'leave', 'recap')
    or slot ~ '^pickup:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  );

-- The recap reads finished tasks and the names of people.
grant select on public.tasks, public.family_members, public.household_people to service_role;

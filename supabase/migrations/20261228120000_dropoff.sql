-- Drop-off ("Wegbringen"): the way to school, with the same functions as the pickup.
--
-- For the children that have a pickup (`household_people.has_pickup`): a time per weekday, who brings the child on
-- a day, changes for single days (or "no drop-off that day") and a standing driver that counts when nobody is
-- entered for a day. Holidays and absences are handled like for the pickup.
-- The reminder "time to leave" and the line in the daily push come from the Edge Function.

create table public.dropoff_times (
  family_id uuid not null references public.families (id) on delete cascade,
  person_id uuid not null,
  weekday smallint not null check (weekday between 1 and 7),
  dropoff_time time not null,
  primary key (family_id, person_id, weekday),
  foreign key (family_id, person_id) references public.household_people (family_id, id) on delete cascade
);

create table public.dropoff_drivers (
  family_id uuid not null references public.families (id) on delete cascade,
  person_id uuid not null,
  day date not null,
  driver uuid not null,
  primary key (family_id, person_id, day),
  foreign key (family_id, person_id) references public.household_people (family_id, id) on delete cascade,
  foreign key (family_id, driver) references public.family_members (family_id, user_id) on delete cascade
);

create table public.dropoff_overrides (
  family_id uuid not null references public.families (id) on delete cascade,
  person_id uuid not null,
  day date not null,
  dropoff_time time,
  primary key (family_id, person_id, day),
  foreign key (family_id, person_id) references public.household_people (family_id, id) on delete cascade
);

-- Per child: the standing driver (null = nobody) and the minutes before the drop-off for the reminder.
create table public.dropoff_settings (
  family_id uuid not null references public.families (id) on delete cascade,
  person_id uuid not null,
  default_driver uuid,
  remind_minutes smallint not null default 30 check (remind_minutes between 5 and 180),
  primary key (family_id, person_id),
  foreign key (family_id, person_id) references public.household_people (family_id, id) on delete cascade,
  foreign key (family_id, default_driver)
    references public.family_members (family_id, user_id) on delete set null (default_driver)
);

alter table public.dropoff_times enable row level security;
alter table public.dropoff_drivers enable row level security;
alter table public.dropoff_overrides enable row level security;
alter table public.dropoff_settings enable row level security;

do $$
declare
  t text;
begin
  foreach t in array array['dropoff_times', 'dropoff_drivers', 'dropoff_overrides', 'dropoff_settings'] loop
    execute format('create policy %I on public.%I for select to authenticated using (private.family_role(family_id) in (''admin'', ''family''))', t || '_select', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (private.family_role(family_id) in (''admin'', ''family''))', t || '_insert', t);
    execute format('create policy %I on public.%I for update to authenticated using (private.family_role(family_id) in (''admin'', ''family'')) with check (private.family_role(family_id) in (''admin'', ''family''))', t || '_update', t);
    execute format('create policy %I on public.%I for delete to authenticated using (private.family_role(family_id) in (''admin'', ''family''))', t || '_delete', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('grant select on public.%I to service_role', t);
  end loop;
end $$;

alter table public.digest_log drop constraint digest_log_slot_check;
alter table public.digest_log
  add constraint digest_log_slot_check check (
    slot in ('morning', 'evening', 'leave', 'recap')
    or slot ~ '^(pickup|dropoff|event|task|occasion):[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  );

notify pgrst, 'reload schema';

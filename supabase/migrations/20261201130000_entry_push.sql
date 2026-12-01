-- Push when someone enters something new: where the Edge Function stopped reading the change log.
--
-- The function `daily-digest` reads the new inserts of tasks and calendar items from audit_log every few
-- minutes and tells the other people. This table remembers, per family, the last change log row it has handled.
-- Only the Edge Function (service_role) touches it; no client can read or write it.

create table public.entry_push_cursor (
  family_id uuid primary key references public.families (id) on delete cascade,
  last_audit_id bigint not null
);

alter table public.entry_push_cursor enable row level security;

revoke all on public.entry_push_cursor from anon, authenticated;
grant select, insert, update on public.entry_push_cursor to service_role;

-- The function also needs to read the change log.
grant select on public.audit_log to service_role;

notify pgrst, 'reload schema';

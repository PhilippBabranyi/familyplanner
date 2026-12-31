-- Retention and erasure for the change log (audit_log).
--
-- The change log keeps the whole row of every change (old_data, new_data), including titles and notes, so
-- it holds personal data. Until now it was kept forever and, on purpose, had no link to the family so that it
-- would survive a family being removed. Both are wrong once the data belongs to other families: personal data
-- must not be kept longer than needed, and must go when the family goes.
--
-- Two changes, no new data stored:
--   1. Retention. The `daily-digest` function, in its nightly cleanup slot, deletes rows older than 90 days
--      (see supabase/functions/daily-digest, AUDIT_KEEP_DAYS). It runs with the service role and now may delete
--      from the log.
--   2. Erasure. When a family is removed, its change-log rows are removed too. The log deliberately has no
--      foreign key to `families` (an INSERT during the family's own cascade delete would otherwise fail against
--      the already-removed family), so the rows are cleared by a trigger that fires at the end of the
--      transaction, after the cascade has written its last delete rows.

-- 1. Retention: the nightly cleanup may delete old rows (it could only read the log before).
grant delete on public.audit_log to service_role;

-- 2. Erasure: clear a removed family's change log. Runs with the rights of its owner, so no client needs
--    delete rights on the log.
create function private.erase_family_audit() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.audit_log where family_id = old.id;
  return old;
end;
$$;

revoke all on function private.erase_family_audit() from public, anon, authenticated;

-- Deferred to the end of the transaction: by then the cascade deletes of the family's tables have fired their
-- own change-log inserts, and this removes those too.
create constraint trigger families_erase_audit
  after delete on public.families
  deferrable initially deferred
  for each row execute function private.erase_family_audit();

notify pgrst, 'reload schema';

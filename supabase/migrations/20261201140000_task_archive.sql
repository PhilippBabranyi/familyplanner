-- Finished tasks: remember when a task was finished (done_at) and when it was archived by hand (archived_at).
--
-- The app hides a done task from the lists once it was archived, or once it has been done for 7 days, so the
-- 7-day rule needs no job: it is computed from done_at. Archived tasks are never deleted. Moving a task back to
-- open or doing clears both columns, so a reopened task shows up as an ordinary task again.

alter table public.tasks
  add column done_at timestamptz,
  add column archived_at timestamptz;

-- Tasks that are already done start their 7 days now, so nothing disappears at once.
update public.tasks set done_at = now() where status = 'done';

create function private.track_task_done()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'done' then
    if tg_op = 'INSERT' or old.status is distinct from 'done' then
      new.done_at := now();
      new.archived_at := null;
    end if;
  else
    new.done_at := null;
    new.archived_at := null;
  end if;
  return new;
end;
$$;

create trigger tasks_track_done before insert or update of status on public.tasks
  for each row execute function private.track_task_done();

notify pgrst, 'reload schema';

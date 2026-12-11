-- A free note on a task (like the note of an appointment): "bring the form", "ask Grandma first".
-- Empty text means no note. Access is the same as for the rest of the task (admin and family only).

alter table public.tasks
  add column note text not null default '' check (char_length(note) <= 500);

notify pgrst, 'reload schema';

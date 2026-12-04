-- An alarm may ring at the time itself: zero minutes before is allowed now (it was 1 to 1440).
-- Safe to run twice.

alter table public.calendar_items drop constraint if exists calendar_items_alarm_minutes_check;
alter table public.calendar_items
  add constraint calendar_items_alarm_minutes_check check (alarm_minutes between 0 and 1440);

alter table public.tasks drop constraint if exists tasks_alarm_minutes_check;
alter table public.tasks
  add constraint tasks_alarm_minutes_check check (alarm_minutes between 0 and 1440);

alter table public.pickup_times drop constraint if exists pickup_times_alarm_minutes_check;
alter table public.pickup_times
  add constraint pickup_times_alarm_minutes_check check (alarm_minutes between 0 and 1440);

notify pgrst, 'reload schema';

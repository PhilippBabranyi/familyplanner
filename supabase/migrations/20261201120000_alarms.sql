-- Real alarms (AlarmKit) for appointments, tasks and the pickup.
--
-- The database only stores whether an alarm is wanted and how many minutes before the time it rings. The alarm
-- itself is set on the phone of the person it is for (the assigned person, or the person who picks up that day).
-- Null means no alarm.

alter table public.calendar_items
  add column alarm_minutes smallint check (alarm_minutes between 1 and 1440);

alter table public.tasks
  add column alarm_minutes smallint check (alarm_minutes between 1 and 1440);

-- Per child, like the reminder: the same lead time for every pickup day of that child.
alter table public.pickup_times
  add column alarm_minutes smallint check (alarm_minutes between 1 and 1440);

notify pgrst, 'reload schema';

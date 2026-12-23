-- How long before an appointment the reminder push comes (set per appointment in the form).
--
-- 60 is what every appointment had so far, so nothing changes for existing ones.
-- -1 means no reminder. The app offers exactly these values: 15, 30, 60, 120 minutes and 1440 (one day).

alter table public.calendar_items
  add column remind_minutes integer not null default 60
  check (remind_minutes in (-1, 15, 30, 60, 120, 1440));

notify pgrst, 'reload schema';

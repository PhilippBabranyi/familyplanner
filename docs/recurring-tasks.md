# Recurring tasks

A series describes a rhythm (every day, chosen weekdays, or a day of the month). The database creates the real
tasks of a series **8 weeks ahead**, fixed by the calendar: they exist whether or not the previous one is done, so
they show up when scrolling through the weeks.

## Behaviour

- Saving a series creates its tasks at once.
- Every created task is an ordinary task: change the person, the day or the text of one occurrence, or delete it.
  A deleted occurrence does not come back.
- Changing the series (title, person, time, rhythm, end date) replaces its future tasks that are still open.
  Done or started tasks stay as they are. Edits made to single open occurrences are replaced too.
- Deleting a series removes its future open tasks. Done and started ones stay as normal tasks.
- Monthly on the 29th to 31st: in a shorter month the last day of the month is used.

## One-time setup: the daily timer

The tasks of the coming days are added by a timer in the database (same pg_cron as the daily digest). Run once in
the SQL editor, after the migration `20261201100000_recurring_tasks.sql`:

```sql
select cron.schedule(
  'fill-task-series',
  '10 1 * * *',
  $$select private.fill_all_task_series()$$
);
```

Without the timer a series stops after its first 8 weeks. To remove it again:
`select cron.unschedule('fill-task-series');`

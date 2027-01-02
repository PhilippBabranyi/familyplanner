# Daily digest push

Every morning and evening the family gets one push with the day.

| When | What |
|---|---|
| 7:00 Monday to Friday, 8:30 Saturday and Sunday | what is on **today** |
| 19:00 Monday to Saturday | what is on **tomorrow** |
| 19:00 Sunday | a look at the **whole coming week**, one line per day (pickup and who, appointments, tasks, cash), open pickups first |

Content: holiday, pickup time, calendar items, tasks due, overdue tasks (morning only) and the cash to take along.
Times are Berlin time. They are fixed in `supabase/functions/daily-digest/digest.ts`.

## Pickup: who and when to leave

- On the week screen the card "Abholung" has a menu "Wer holt ab?". Nobody is entered by default (table
  `pickup_drivers`, one row per day). If a day with a pickup has nobody, the first line of the morning and evening
  push says so ("🚗 Abholung Kim 15:20: noch niemand eingetragen").
- The person who is entered gets the push "Zeit zum Losfahren" `remind_minutes` before the pickup (30 by default,
  set in "Abholung & Ferien"). Only that person's phones get it. It is sent once per day (slot `pickup`).
- A single day can differ from the weekly time (table `pickup_overrides`): the card has "Nur dieser Tag" with a
  changed time, "Abholung entfällt" and "Auf normale Zeit zurücksetzen". The digest and the reminder use it.
- Setup: apply `supabase/migrations/20261127160000_pickup_driver.sql` and
  `supabase/migrations/20261127180000_pickup_overrides.sql`, then deploy the new version of the function.

## Bell and cleanup

- The bell also lists today's (if not over) and tomorrow's pickup when nobody is entered, with a button per person.
- Every night between 3:00 and 4:00 the function deletes mail suggestions (`inbox_items`) older than 30 days,
  whether they were decided or not. The response then has a field `cleaned` with the number. No setup needed.

## How it works

A timer in the database (pg_cron) calls the Edge Function `daily-digest` every 5 minutes. The function checks the
Berlin clock; if a slot is due and has not been sent today (table `digest_log`), it sends the push to all registered
phones of the family. A tick that is missed is made up for within 90 minutes.

## Setup (once, by the owner)

1. Apply the migration `supabase/migrations/20261127140000_daily_digest.sql` in the SQL Editor.
2. Create the Edge Function `daily-digest` (Edge Functions, "Via Editor"), with the files `index.ts`, `digest.ts`
   and `push.ts` from `supabase/functions/daily-digest/`. Switch **Verify JWT off**.
3. Add the secret `DIGEST_SECRET` (a long random string, at least 20 characters). The push uses the same secrets
   as `mail-intake` (`APNS_KEY_P8`, `APNS_KEY_ID`, `APNS_TEAM_ID`).
4. Enable the extensions **pg_cron** and **pg_net** (Dashboard, Integrations).
5. Create the timer in the SQL Editor. Replace the two placeholders; do not commit the real values anywhere:

```sql
select cron.schedule(
  'daily-digest',
  '*/5 * * * *',
  $$select net.http_post(
    url := 'https://<PROJECT-REF>.supabase.co/functions/v1/daily-digest',
    headers := jsonb_build_object('content-type', 'application/json', 'x-digest-secret', '<DIGEST_SECRET>'),
    body := '{}'::jsonb
  )$$
);
```

To stop it: `select cron.unschedule('daily-digest');`

## Checking

- The call returns JSON such as `{"date":"2026-12-01","due":["morning"],"sent":["morning"]}`; see the Edge Function
  logs. `"due":[]` outside the slots is normal.
- To send a slot again on the same day, delete its row: `delete from public.digest_log where day = current_date;`

## Pickup notes ("Mitnehmen") and the 7:30 nudge

- In "Abholung & Ferien" each weekday can have a text of what to take along. The notes are a rhythm: a note counts from
  its start day until a later note for the same weekday starts (table `pickup_notes`). A new rhythm is stored as new
  rows with a new start day, old rows stay as history. An empty note ends an earlier one.
- A note for a single day (menu "Nur dieser Tag" on the day card) is stored in `pickup_note_overrides` and wins over the
  rhythm. An empty one means nothing that day. There are no notes in holidays.
- The note appears on the day card, on the start card and as a line "🎒 Mitnehmen: …" in the morning and evening push.
- At 7:30 (made up for until 9:00) everyone gets the push "🎒 Gleich geht's los" with the note, once per day (slot
  `leave`), only on days that have a note.
- `families.pickup_label` is how the family calls the pickup in the app and in the pushes. It is set in the SQL editor,
  e.g. `update public.families set pickup_label = '...';`, so that no name is part of the repository.

## Push for new entries and cancelled appointments

Whenever someone enters a new task or appointment, everybody else in the family gets a push (at the latest five minutes
later, because the timer above calls the function every five minutes):

- A new entry goes to everybody except the one who entered it, whoever the entry is for: for the other person, for
  the family, or for oneself. So the partner always knows what was added.
- When someone cancels ("Fällt aus") an appointment, the person it belongs to gets a push ("🚫 Termin fällt aus von …").
  An appointment of the whole family goes to everybody except the one who cancelled. Cancelling one's own appointment
  tells nobody: the person sees it in their own bell.
- Several new entries in one run are one push per person ("3 neue Einträge von …", or "2 Änderungen von …" if a
  cancellation is among them). Tapping a single one opens its day.
- The function reads the new rows from the change log (`audit_log`: the tables `tasks`, `calendar_items` and
  `calendar_cancellations`) and remembers where it stopped in `entry_push_cursor`. The first run only notes the end of
  the log, so old entries are not announced; entries older than 30 minutes are skipped (for example after an outage).
- The tasks of a recurring series are made by the database weeks ahead and never produce a push.
- Each person can switch these pushes off in "Mehr > Benachrichtigungen" (new entries).

Needs the migration `supabase/migrations/20261201130000_entry_push.sql` and the files of the function
(`index.ts`, `digest.ts`, `entries.ts`, `push.ts`). The cancellation part needs only a redeploy, no new SQL.

## Language of the pushes (per device)

Each phone tells the server its language: the app sends `de` or `en` when it registers its push address and again
whenever the language is switched in the app (`register_device(device_token, device_language)`, stored in
`device_tokens.language`). Anything that is not `en` counts as German, and so does a phone that has not told yet
(older app build, or the SQL `20270102150000_device_language.sql` has not been run; the function then reads no
language column and sends German).

`lang.ts` splits the push addresses of a person by language, so one person with a German and an English phone gets
each push in the right language. Done so far: new entries and cancelled appointments (`entries.ts`), the reminders (pickup, drop-off,
appointments, tasks, leaving the house), occasions and the monthly recap, and the morning, evening and Sunday push with the weather and family council
lines. The suggestion push of `mail-intake` and `text-intake` uses the same language per device (`_shared/lang.ts`).
Nothing on the server side is German-only any more; the list of what is left is in `docs/BACKLOG.md`, item 73.

## Monthly recap

On the 1st of each month at 9:00 (Berlin) the whole family gets one push, e.g. "5 Aufgaben erledigt (Sam 3, Alex 2),
2 noch offen." It counts the tasks finished in the month before (`tasks.done_at`) per person and the tasks that are
open now. A month without finished tasks sends nothing. The slot `recap` in `digest_log` makes sure it is sent once.
Needs the migrations `20261201140000_task_archive.sql` and `20261201150000_monthly_recap.sql`, and a redeploy of
`daily-digest` (`index.ts`, `digest.ts`, `recap.ts`).

## Push settings per person

"Mehr > Benachrichtigungen" lets each person switch five kinds of push off for themselves: morning list, evening look
ahead (on Sunday the week), new entries, pickup (reminder and "time to leave") and the monthly recap. The choice
is stored in `push_preferences` (one row per account, no row = everything on) and written only through
`set_push_preference()`. The function asks `loadPushOptOuts` before every send and leaves those accounts out. The
times stay the same for everybody. If the SQL has not been run yet, nobody has switched anything off and all pushes
go out as before.

Order for a release: run `supabase/migrations/20261218170000_push_preferences.sql` in Supabase, deploy `daily-digest`
from `main`, then install the new app build.

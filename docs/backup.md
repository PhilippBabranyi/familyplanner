# Backup

Two kinds of backup, for two different risks.

## 1. File from the app (what you can read and keep)

"Mehr > Backup erstellen" reads everything the signed-in person can see (calendar, tasks including finished ones,
lists with their items, pickup times, holidays) and writes one readable JSON file, `familienplaner-backup-<day>.json`. Then
"Backup sichern" opens the share sheet: save it to Files (iCloud Drive), AirDrop it, or mail it to yourself.

- The app also does this by itself: when you open it and the newest backup is a week old, it saves a file into
  "Familienplaner > Backups" (Files app, "Auf meinem iPhone"). The last 8 are kept. They are part of the iPhone's
  iCloud device backup, but they stay on the phone: copy one to iCloud Drive now and then.
- Do this once a month, and before a big change. Keep the last few files.
- The file contains real family data. **Never put it into this repository** (it is public). Keep it in iCloud Drive.
- It is made for reading and for rebuilding by hand. There is no "load backup" button.
- Not in the file: mail suggestions (they are deleted after 30 days anyway), login data, devices.

## 2. Copy of the whole database (against losing the Supabase project)

The free Supabase plan has no automatic backups you can rely on. Once in a while, from a computer with the Supabase CLI:

```
supabase db dump --db-url "<connection string from Supabase: Project settings > Database>" -f familyplanner.sql
supabase db dump --db-url "<connection string>" --data-only -f familyplanner-data.sql
```

Keep these files out of the repository too. To restore into a fresh project: run the migrations from
`supabase/migrations/` in order, then load `familyplanner-data.sql`.

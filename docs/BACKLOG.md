# Backlog

The single list of what is open, in progress, done and dropped. It is the base of our work: every new idea is
added here, every finished item is ticked here **in the same pull request that finishes it**, and at the start of a
session the next item is taken from the top of "Next".

Numbers are stable (they never change, gaps are fine), so "do 22, then 21" always means the same thing.
Items marked ★ were chosen first by the owner. Public repository: no personal data in this file.

## In progress

| # | Item | State |
|---|------|-------|
| 4 | Watch updates itself without opening the phone app | PR #109: every push wakes the app, which sends the week to the watch and widget. A force-quit app is not woken (iOS rule). |

## Next (proposed order, the owner decides)

1. **22 ★ Siri and shortcuts**, with the Action button on the Ultra opening dictation. Goes through the existing text inbox. Also solves the microphone question (2).
2. **21 ★ Photo or PDF of a school letter** becomes suggestions in the bell (third inbox next to mail and text).
3. **App Group bundle: 5, 8 (lock screen part), 9.** One Apple developer portal visit for all three. Needs the owner at the portal.
4. **23 Deadlines from mails** ("register by 15.12.") as their own deadline with a reminder two days before.
5. **26 Appointment collision**: warning when someone entered for pickup has an appointment at the same time.
6. **34 Week outlook with gaps** ("Tuesday: nobody entered for pickup") in the Sunday digest.
7. **30 Weather in the morning push** ("rain, bring a rain jacket").
8. **28 Shopping list with repeating items** and a reminder at the supermarket.

## Later / needs a decision first

- **10 "Ask the family" (Family Brain).** Screen is a placeholder. Open: what it should do, which sources, may the AI create entries itself. Owner decides before anything is built.
- **16 "Time to leave" push with traffic and location.** The plain nudge before pickup exists; traffic and location do not.
- **15 Home Assistant connection** (watering plants, garbage). Only demo data so far.
- **14 Google Calendar connection** (may be replaced by the app itself).
- **11 Birthdays and occasions** with gift ideas and "what to bring".
- **12 Trips linked to tasks.** (Absences with packing lists exist; trips as their own thing do not.)
- **13 Documents and deadlines library.**
- **25 Search** over entries, tasks and suggestions.
- **31 Contacts and emergency page** (school, pediatrician, babysitter). Data only in Supabase, never in the repo.
- **32 Fairness overview** (pickups and tasks per person and month; a calm number, no ranking).
- **33 Suggest who can pick up** (never decides by itself; pickup stays a manual entry).
- **17 / 37 More users with limited view and invitation link with a role.** Touches access rules: needs explicit owner approval and RLS tests.
- **6b Backup straight into iCloud Drive** (needs a developer portal setup; the weekly backup into the Files app folder exists).
- **3 Watch screenshots in CI** (needs a watch test target; not sure it is possible).

## Check and observe (no building)

| # | What | How we know |
|---|------|-------------|
| 1 | Watch build with the smaller bar and readable time looks good | Owner looks at the next TestFlight build |
| 2 | Watch microphone while dictating | Owner tests; dictated text arrives as a suggestion in the bell |
| 18 | Sunday week outlook | Look at the push on a Sunday |
| 19 | Mail inbox after the shared files were moved | Next real mail shows up |
| 20 | Push for dictated texts arrives with the red 1 | First real dictation from the watch |
| – | Offline mode in flight mode, push switches, Files-app backup folder, second phone | Owner checks on the device |

## Done

- 6 Shopping list on the watch (#106)
- 7 Pickup on the watch
- 8 Home Screen widget (the lock screen widget waits for the App Group bundle)
- 24 ★ Push settings per account, five kinds on or off (#105); times and quiet hours are not configurable yet
- 27 Templates and checklists: free lists, packing list offer when an absence is created (#104)
- 29 Notes on appointments and tasks: form, watch and morning/evening push (#90, #108)
- 35 ★ Offline mode with the last loaded state and a notice (#99)
- 36 Automatic weekly backup into the Files app folder (#102)
- 38 Old mail suggestions are cleaned up after 30 days (nightly job)
- Absences (tasks, holidays, week digest, watch), digest alert banner (#107), undo after delete, alarm hints,
  empty-view texts, status page and backup, task filter and archive, monthly review, alarm "at the time",
  text inbox for WhatsApp

## Dropped

- Dark mode and large type.

## Rules for this file

- New idea: add it with the next free number, in "Later" unless the owner says otherwise.
- Finished: move it to "Done" in the same PR, with the PR number.
- Anything touching login, access rules, migrations or real data needs the owner's explicit approval and a test first.

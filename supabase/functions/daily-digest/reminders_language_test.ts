// The small pushes (reminders, occasions) in English for an English phone; German stays as it was.
// All people and places are invented. 2026-12-01 is a Tuesday.
import { assertEquals } from "jsr:@std/assert@1";
import {
  type CalendarItem,
  type ChildData,
  type Clock,
  dropoffReminders,
  eventReminders,
  type FamilyData,
  leaveNudge,
  type OpenTask,
  pickupReminders,
  taskReminders,
} from "./digest.ts";
import { occasionMessage, occasionReminders, type Occasion } from "./occasions.ts";

const TUESDAY = "2026-12-01";
const at = (hours: number, minutes = 0, date = TUESDAY, weekday = 2): Clock => ({
  date,
  weekday,
  minutes: hours * 60 + minutes,
});
const SAM = { id: "u-sam", name: "Sam" };

const kim = (extra: Partial<ChildData> = {}): ChildData => ({
  id: "c-kim", name: "Kim", pickupNotes: [{ weekday: 2, validFrom: "2026-09-01", note: "Ballet bag" }],
  pickupNoteOverrides: {}, pickups: { 2: "15:20:00" }, pickupRemind: { 2: 30 },
  pickupOverrides: {}, pickupDrivers: { [TUESDAY]: SAM },
  dropoffs: { 2: "08:30:00" }, dropoffRemind: 30, dropoffOverrides: {}, dropoffDrivers: {}, dropoffDefaultDriver: SAM,
  ...extra,
});
const family = (extra: Partial<FamilyData> = {}): FamilyData => ({
  children: [kim()], items: [], holidays: [], tasks: [], ...extra,
});

Deno.test("the pickup reminder says the same in English as in German, with the child's name", () => {
  const [reminder] = pickupReminders(family(), at(15, 0));
  assertEquals(reminder.text("en"), {
    title: "🚗 Time to leave",
    body: "Pickup Kim at 15:20. You're doing the pickup today.",
  });
  assertEquals(reminder.text("de"), reminder.message);
  assertEquals(reminder.message.title, "🚗 Zeit zum Losfahren");
});

Deno.test("the drop-off reminder reads English too", () => {
  const [reminder] = dropoffReminders(family(), at(8, 10));
  assertEquals(reminder.text("en"), {
    title: "🏫 Time to leave",
    body: "Drop-off Kim at 08:30. You're doing the drop-off today.",
  });
  assertEquals(reminder.text("de"), reminder.message);
});

Deno.test("the nudge at leaving the house reads English, and keeps the note as the family wrote it", () => {
  const nudge = leaveNudge(family(), at(7, 30), "en");
  assertEquals(nudge, { title: "🎒 Almost time to go", body: "Did you remember to pack ...? Ballet bag" });
  assertEquals(leaveNudge(family(), at(7, 30))?.title, "🎒 Gleich geht's los");
  const twoKids = family({ children: [kim(), kim({ id: "c-robin", name: "Robin" })] });
  assertEquals(leaveNudge(twoKids, at(7, 30), "en")?.body, "Did you remember to pack ...?\nKim: Ballet bag\nRobin: Ballet bag");
  assertEquals(leaveNudge(family(), at(7, 29), "en"), null);
});

const dentist = (extra: Partial<CalendarItem> = {}): CalendarItem => ({
  id: "i-dentist", title: "Dentist", startsOn: TUESDAY, atTime: "16:00:00", weekdays: [], repeatUntil: null,
  skipHolidays: false, assignee: "Sam", assigneeId: "u-sam", cashCents: null, ...extra,
});

Deno.test("the appointment reminder says when in English and keeps place and note", () => {
  const [soon] = eventReminders(family({ children: [], items: [dentist({ place: "Main Street 1", note: "Bring card" })] }), at(15, 0));
  assertEquals(soon.text("en"), { title: "⏰ Soon: Dentist", body: "16:00 · Main Street 1 · Bring card" });
  assertEquals(soon.text("de").body, "16:00 Uhr · Main Street 1 · Bring card");
  assertEquals(soon.text("de"), soon.message);
});

Deno.test("an appointment with a long lead time says hours, tomorrow and days in English", () => {
  const lead = (remindMinutes: number, clock: Clock) =>
    eventReminders(family({ children: [], items: [dentist({ remindMinutes })] }), clock)[0]?.text("en").title;
  assertEquals(lead(180, at(13, 0)), "⏰ In 3 hours: Dentist");
  assertEquals(lead(1440, at(16, 0, "2026-11-30", 1)), "⏰ Tomorrow: Dentist");
  assertEquals(lead(2880, at(16, 0, "2026-11-29", 7)), "⏰ In 2 days: Dentist");
});

const task = (extra: Partial<OpenTask> = {}): OpenTask => ({
  id: "t-1", title: "File taxes", assignee: "Sam", assigneeId: "u-sam", dueOn: "2026-12-02", dueTime: null,
  cashCents: null, ...extra,
});

Deno.test("the task reminder reads English: due tomorrow, with and without a time", () => {
  const plain = taskReminders(family({ children: [], tasks: [task()] }), at(18, 0))[0];
  assertEquals(plain.text("en"), { title: "📋 File taxes", body: "Due tomorrow" });
  assertEquals(plain.text("de").body, "Morgen fällig");
  const timed = taskReminders(family({ children: [], tasks: [task({ dueTime: "09:30:00" })] }), at(18, 0))[0];
  assertEquals(timed.text("en").body, "Due tomorrow at 09:30");
  assertEquals(timed.text("de").body, "Morgen um 09:30 Uhr fällig");
});

Deno.test("an overdue task reads English: since yesterday and for several days", () => {
  const overdue = (dueOn: string) =>
    taskReminders(family({ children: [], tasks: [task({ dueOn })] }), at(18, 0))[0].text("en");
  assertEquals(overdue("2026-11-30"), { title: "⚠️ File taxes", body: "Overdue since yesterday" });
  assertEquals(overdue("2026-11-28").body, "Overdue for 3 days");
});

const birthday = (extra: Partial<Occasion> = {}): Occasion => ({
  id: "o-1", name: "Anna Test", kind: "birthday", month: 12, day: 8, year: 1980, remindDays: 1, ...extra,
});

Deno.test("occasions read English: birthday, day of remembrance, anniversary, other", () => {
  const msg = (occasion: Occasion, days: number) => occasionMessage(occasion, "2026-12-08", days, "en");
  assertEquals(msg(birthday(), 0), { title: "🎂 Anna Test", body: "Today is a birthday, 46 years" });
  assertEquals(msg(birthday({ year: null }), 1).body, "Tomorrow is a birthday");
  assertEquals(msg(birthday({ kind: "deathday", name: "Grandma Test" }), 0).body, "Today we think of you");
  assertEquals(msg(birthday({ kind: "deathday" }), 7).body, "In 7 days is the anniversary of the death");
  assertEquals(msg(birthday({ kind: "anniversary", year: 2016 }), 0).body, "Today is an anniversary, 10 years");
  assertEquals(msg(birthday({ kind: "other", name: "Move" }), 0), { title: "📅 Move", body: "Today" });
});

Deno.test("an occasion reminder carries both languages and German stays the default", () => {
  const [reminder] = occasionReminders([birthday()], at(8, 30, "2026-12-07", 1));
  assertEquals(reminder.message.body, "Morgen Geburtstag, 46 Jahre");
  assertEquals(reminder.text("en").body, "Tomorrow is a birthday, 46 years");
  assertEquals(reminder.text("de"), reminder.message);
});

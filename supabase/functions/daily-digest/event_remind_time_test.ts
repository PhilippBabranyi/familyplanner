// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals } from "jsr:@std/assert@1";
import { type CalendarItem, type Clock, eventReminders, type FamilyData } from "./digest.ts";

// "For each appointment I choose how long before it the push comes." 2026-12-02 is a Wednesday (weekday 3).
const at = (date: string, weekday: number, hours: number, minutes = 0): Clock => ({
  date,
  weekday,
  minutes: hours * 60 + minutes,
});

const item = (extra: Partial<CalendarItem> = {}): CalendarItem => ({
  id: "e-1", title: "Zahnarzt", note: null, startsOn: "2026-12-02", atTime: "15:30:00", weekdays: [],
  repeatUntil: null, skipHolidays: false, assignee: null, assigneeId: null, cashCents: null, ...extra,
});

const family = (items: CalendarItem[], extra: Partial<FamilyData> = {}): FamilyData => ({
  children: [], items, holidays: [], tasks: [], ...extra,
});

const ids = (data: FamilyData, clock: Clock) => eventReminders(data, clock).map((r) => r.itemId);

Deno.test("without a choice it is still one hour before", () => {
  assertEquals(ids(family([item()]), at("2026-12-02", 3, 14, 30)), ["e-1"]);
  assertEquals(ids(family([item()]), at("2026-12-02", 3, 14, 29)), []);
});

Deno.test("15 minutes before: not earlier, not after the start", () => {
  const data = family([item({ remindMinutes: 15 })]);
  assertEquals(ids(data, at("2026-12-02", 3, 15, 14)), []);
  assertEquals(ids(data, at("2026-12-02", 3, 15, 15)), ["e-1"]);
  assertEquals(ids(data, at("2026-12-02", 3, 15, 29)), ["e-1"]);
  assertEquals(ids(data, at("2026-12-02", 3, 15, 30)), []);
});

Deno.test("2 hours before: it comes at 13:30 and the hour after", () => {
  const data = family([item({ remindMinutes: 120 })]);
  assertEquals(ids(data, at("2026-12-02", 3, 13, 29)), []);
  assertEquals(ids(data, at("2026-12-02", 3, 13, 30)), ["e-1"]);
  assertEquals(ids(data, at("2026-12-02", 3, 14, 29)), ["e-1"]);
  assertEquals(ids(data, at("2026-12-02", 3, 14, 30)), []);
});

Deno.test("one day before: the evening before at the same time of day", () => {
  const data = family([item({ remindMinutes: 1440 })]);
  assertEquals(ids(data, at("2026-12-01", 2, 15, 29)), []);
  assertEquals(ids(data, at("2026-12-01", 2, 15, 30)), ["e-1"]);
  assertEquals(ids(data, at("2026-12-01", 2, 16, 29)), ["e-1"]);
  assertEquals(ids(data, at("2026-12-01", 2, 16, 30)), []);
  assertEquals(ids(data, at("2026-12-02", 3, 15, 30)), [], "not again on the day itself");
});

Deno.test("one day before crosses the end of the month", () => {
  const data = family([item({ remindMinutes: 1440, startsOn: "2027-01-01" })]);
  assertEquals(ids(data, at("2026-12-31", 4, 15, 30)), ["e-1"]);
});

Deno.test("a reminder that reaches into the previous day (2 hours before 01:00)", () => {
  const data = family([item({ remindMinutes: 120, atTime: "01:00:00" })]);
  assertEquals(ids(data, at("2026-12-01", 2, 23, 0)), ["e-1"]);
});

Deno.test("no reminder: nothing is sent", () => {
  const data = family([item({ remindMinutes: -1 })]);
  assertEquals(ids(data, at("2026-12-02", 3, 14, 30)), []);
  assertEquals(ids(data, at("2026-12-01", 2, 15, 30)), []);
});

Deno.test("a series is reminded the day before only if it happens that day", () => {
  const series = item({ remindMinutes: 1440, weekdays: [3] }); // Wednesdays
  assertEquals(ids(family([series]), at("2026-12-09", 3, 15, 30)), [], "the day before a Thursday: no appointment");
  assertEquals(ids(family([series]), at("2026-12-08", 2, 15, 30)), ["e-1"], "the day before a Wednesday");
});

Deno.test("an appointment on a holiday that skips holidays gets no reminder the day before", () => {
  const holiday = { name: "Ferien", startsOn: "2026-12-02", endsOn: "2026-12-05" };
  const series = item({ remindMinutes: 1440, weekdays: [3], skipHolidays: true });
  assertEquals(ids(family([series], { holidays: [holiday] }), at("2026-12-01", 2, 15, 30)), []);
});

Deno.test("a person who is away on the day of the appointment is not reminded the day before", () => {
  const away = { startsOn: "2026-12-02", endsOn: "2026-12-04", people: ["u-sam"], names: ["Sam"] };
  const data = family([item({ remindMinutes: 1440, assigneeId: "u-sam", assignee: "Sam" })], { absences: [away] });
  assertEquals(ids(data, at("2026-12-01", 2, 15, 30)), []);
});

Deno.test("the wording says how long it is until the start", () => {
  const title = (minutes: number, clock: Clock) =>
    eventReminders(family([item({ remindMinutes: minutes })]), clock)[0].message.title;
  assertEquals(title(15, at("2026-12-02", 3, 15, 15)), "⏰ Gleich: Zahnarzt");
  assertEquals(title(60, at("2026-12-02", 3, 14, 30)), "⏰ Gleich: Zahnarzt");
  assertEquals(title(120, at("2026-12-02", 3, 13, 30)), "⏰ In 2 Stunden: Zahnarzt");
  assertEquals(title(1440, at("2026-12-01", 2, 15, 30)), "⏰ Morgen: Zahnarzt");
});

Deno.test("the message still carries the time", () => {
  const data = family([item({ remindMinutes: 1440, place: "Praxis Beispiel" })]);
  const due = eventReminders(data, at("2026-12-01", 2, 15, 30));
  assertEquals(due[0].message.body, "15:30 Uhr · Praxis Beispiel");
});

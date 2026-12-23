// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { type CalendarItem, type Clock, eventReminders, type FamilyData } from "./digest.ts";

// "An hour before an appointment I get a push. For an appointment of both of us, both get it; for an
// appointment of one person only that person." 2026-12-01 is a Tuesday.
const TUESDAY = "2026-12-01";
const at = (hours: number, minutes = 0): Clock => ({ date: TUESDAY, weekday: 2, minutes: hours * 60 + minutes });

const dentist = (extra: Partial<CalendarItem> = {}): CalendarItem => ({
  id: "i-dentist", title: "Zahnarzt", startsOn: TUESDAY, atTime: "16:00:00", weekdays: [], repeatUntil: null,
  skipHolidays: false, assignee: "Sam", assigneeId: "u-sam", cashCents: null, ...extra,
});

const family = (items: CalendarItem[], extra: Partial<FamilyData> = {}): FamilyData => ({
  children: [], items, holidays: [], tasks: [], ...extra,
});

Deno.test("an appointment for one person is reminded an hour before, to that person only", () => {
  const due = eventReminders(family([dentist()]), at(15, 0));
  assertEquals(due.length, 1);
  assertEquals(due[0].userId, "u-sam");
  assertEquals(due[0].message.title, "⏰ Gleich: Zahnarzt");
});

Deno.test("an appointment for everybody goes to the whole family", () => {
  const due = eventReminders(family([dentist({ assignee: null, assigneeId: null })]), at(15, 0));
  assertEquals(due.length, 1);
  assertEquals(due[0].userId, null);
});

Deno.test("an appointment for a child without an account goes to the whole family", () => {
  const due = eventReminders(family([dentist({ assignee: "Kim", assigneeId: null })]), at(15, 0));
  assertEquals(due[0].userId, null);
});

Deno.test("it is too early before the hour and too late once the appointment has started", () => {
  assertEquals(eventReminders(family([dentist()]), at(14, 59)), []);
  assertEquals(eventReminders(family([dentist()]), at(15, 0)).length, 1);
  assertEquals(eventReminders(family([dentist()]), at(15, 59)).length, 1);
  assertEquals(eventReminders(family([dentist()]), at(16, 0)), []);
  assertEquals(eventReminders(family([dentist()]), at(17, 0)), []);
});

Deno.test("an appointment early in the morning is reminded too", () => {
  const early = dentist({ atTime: "00:30:00" });
  assertEquals(eventReminders(family([early]), at(0, 0)).length, 1);
});

Deno.test("an appointment on another day is not reminded", () => {
  assertEquals(eventReminders(family([dentist({ startsOn: "2026-12-02" })]), at(15, 0)), []);
});

Deno.test("a weekly appointment is reminded on its weekday and not on the others", () => {
  const weekly = dentist({ startsOn: "2026-11-01", weekdays: [2] });
  assertEquals(eventReminders(family([weekly]), at(15, 0)).length, 1);
  assertEquals(eventReminders(family([{ ...weekly, weekdays: [3] }]), at(15, 0)), []);
});

Deno.test("a cancelled appointment is not reminded", () => {
  assertEquals(eventReminders(family([dentist({ cancelledOn: [TUESDAY] })]), at(15, 0)), []);
});

Deno.test("an appointment of a person who is away that day is not reminded", () => {
  const away = family([dentist()], {
    absences: [{ startsOn: "2026-11-30", endsOn: "2026-12-02", people: ["u-sam"] }],
  });
  assertEquals(eventReminders(away, at(15, 0)), []);
});

Deno.test("an appointment for everybody is still reminded when one person is away", () => {
  const away = family([dentist({ assignee: null, assigneeId: null })], {
    absences: [{ startsOn: "2026-11-30", endsOn: "2026-12-02", people: ["u-sam"] }],
  });
  assertEquals(eventReminders(away, at(15, 0)).length, 1);
});

Deno.test("a series that skips holidays is not reminded in the holidays", () => {
  const weekly = dentist({ startsOn: "2026-11-01", weekdays: [2], skipHolidays: true });
  const holiday = family([weekly], { holidays: [{ name: "Winter Break", startsOn: "2026-11-28", endsOn: "2026-12-05" }] });
  assertEquals(eventReminders(holiday, at(15, 0)), []);
});

Deno.test("the message names time, place and note", () => {
  const due = eventReminders(family([dentist({ place: "Praxis Beispiel", note: "Karte mitnehmen" })]), at(15, 0));
  assertEquals(due[0].message.body, "16:00 Uhr · Praxis Beispiel · Karte mitnehmen");
});

Deno.test("without place and note the message is just the time", () => {
  assertEquals(eventReminders(family([dentist()]), at(15, 0))[0].message.body, "16:00 Uhr");
  assertStringIncludes(eventReminders(family([dentist({ place: "   " })]), at(15, 0))[0].message.body, "16:00 Uhr");
  assertEquals(eventReminders(family([dentist({ place: "   " })]), at(15, 0))[0].message.body, "16:00 Uhr");
});

Deno.test("an appointment without an id is skipped, because it could not be sent only once", () => {
  assertEquals(eventReminders(family([dentist({ id: undefined })]), at(15, 0)), []);
});

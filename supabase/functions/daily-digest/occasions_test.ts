// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals } from "jsr:@std/assert@1";
import type { Clock } from "./digest.ts";
import { dateIn, daysBetween, nextDate, type Occasion, occasionMessage, occasionReminders } from "./occasions.ts";

// "Birthdays, days of remembrance and anniversaries come back every year; I get a push on the day and a few days
// before." All names are invented. 2026-12-01 is a Tuesday.
const at = (hours: number, minutes = 0, date = "2026-12-01"): Clock => ({ date, weekday: 2, minutes: hours * 60 + minutes });

const occasion = (extra: Partial<Occasion> = {}): Occasion => ({
  id: "o-1", name: "Anna Test", kind: "birthday", month: 12, day: 8, year: 1980, remindDays: 7, ...extra,
});

Deno.test("a birthday is reminded the set number of days before and on the day itself", () => {
  assertEquals(occasionReminders([occasion()], at(8, 30)).length, 1); // 7 days before
  assertEquals(occasionReminders([occasion()], at(8, 30, "2026-12-08")).length, 1); // on the day
  assertEquals(occasionReminders([occasion()], at(8, 30, "2026-12-05")), []); // 3 days before: not asked for
  assertEquals(occasionReminders([occasion()], at(8, 30, "2026-12-09")), []); // the day after
});

Deno.test("with 0 days before only the day itself is reminded", () => {
  const only = occasion({ remindDays: 0 });
  assertEquals(occasionReminders([only], at(8, 30)), []);
  assertEquals(occasionReminders([only], at(8, 30, "2026-12-08")).length, 1);
});

Deno.test("it is too early before 08:30 and too late after the catch-up time", () => {
  const today = "2026-12-08";
  assertEquals(occasionReminders([occasion()], at(8, 29, today)), []);
  assertEquals(occasionReminders([occasion()], at(8, 30, today)).length, 1);
  assertEquals(occasionReminders([occasion()], at(9, 59, today)).length, 1);
  assertEquals(occasionReminders([occasion()], at(10, 0, today)), []);
});

Deno.test("an occasion in the new year is found from December on", () => {
  const january = occasion({ month: 1, day: 3, remindDays: 7 });
  assertEquals(occasionReminders([january], at(8, 30, "2026-12-27")).length, 1);
  assertEquals(occasionReminders([january], at(8, 30, "2026-12-27"))[0].date, "2027-01-03");
});

Deno.test("the birthday says how old a person turns, if the year of birth is known", () => {
  assertEquals(occasionMessage(occasion(), "2026-12-08", 0), { title: "🎂 Anna Test", body: "Heute Geburtstag, 46 Jahre" });
  assertEquals(occasionMessage(occasion({ year: null }), "2026-12-08", 1), { title: "🎂 Anna Test", body: "Morgen Geburtstag" });
});

Deno.test("a day of remembrance is worded quietly and has no cake", () => {
  const oma = occasion({ name: "Oma Test", kind: "deathday", year: 1940 });
  assertEquals(occasionMessage(oma, "2026-12-08", 0), { title: "🕯️ Oma Test", body: "Heute denken wir an dich" });
  assertEquals(occasionMessage(oma, "2026-12-08", 7), { title: "🕯️ Oma Test", body: "In 7 Tagen jährt sich der Todestag" });
});

Deno.test("an anniversary and any other occasion have their own symbol", () => {
  assertEquals(occasionMessage(occasion({ kind: "anniversary", year: 2016 }), "2026-12-08", 0).body, "Heute Jahrestag, 10 Jahre");
  assertEquals(occasionMessage(occasion({ kind: "other", name: "Umzug" }), "2026-12-08", 0), { title: "📅 Umzug", body: "Heute" });
});

Deno.test("the 29th of February is celebrated on the 28th in years without one", () => {
  const leap = occasion({ month: 2, day: 29 });
  assertEquals(dateIn(2027, leap), "2027-02-28");
  assertEquals(dateIn(2028, leap), "2028-02-29");
  assertEquals(dateIn(2100, leap), "2100-02-28"); // 2100 is no leap year
  assertEquals(nextDate(leap, "2027-02-28"), "2027-02-28");
  assertEquals(nextDate(leap, "2027-03-01"), "2028-02-29");
});

Deno.test("days between two dates, also over a change of the year and a leap day", () => {
  assertEquals(daysBetween("2026-12-31", "2027-01-01"), 1);
  assertEquals(daysBetween("2028-02-28", "2028-03-01"), 2);
  assertEquals(daysBetween("2026-12-08", "2026-12-08"), 0);
});

Deno.test("several occasions on one day each get their own reminder", () => {
  const due = occasionReminders([occasion(), occasion({ id: "o-2", name: "Ben Test" })], at(8, 30, "2026-12-08"));
  assertEquals(due.map((r) => r.occasionId), ["o-1", "o-2"]);
});

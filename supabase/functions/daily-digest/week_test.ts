// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { Absence, ChildData, FamilyData } from "./digest.ts";
import { awayLines, buildWeekDigest, weekAhead } from "./week.ts";

// "On Sunday evening I see the whole coming week in one push" (2026-12-06 is a Sunday).
const kim: ChildData = {
  id: "c-kim", name: "Kim", pickupNotes: [], pickupNoteOverrides: {},
  pickups: { 1: "15:20:00", 4: "16:20:00" }, pickupRemind: {},
  pickupDrivers: { "2026-12-07": { id: "u-alex", name: "Alex" } }, pickupOverrides: {},
};
const data: FamilyData = {
  children: [kim],
  items: [
    {
      title: "Zahnarzt", startsOn: "2026-12-08", atTime: "09:30:00", weekdays: [], repeatUntil: null,
      skipHolidays: false, assignee: null, cashCents: 2000,
    },
    {
      title: "Klavier", startsOn: "2026-11-01", atTime: "07:30:00", weekdays: [3, 5], repeatUntil: null,
      skipHolidays: false, assignee: "Kim", cashCents: null,
    },
  ],
  holidays: [],
  tasks: [
    { title: "Kostümtag", assignee: "Kim", dueOn: "2026-12-09", dueTime: null, cashCents: 500 },
    { title: "Steuer", assignee: null, dueOn: "2026-12-01", dueTime: null, cashCents: null },
  ],
};

Deno.test("the week starts on Monday, the day after the Sunday evening", () => {
  assertEquals(weekAhead(data, "2026-12-06").map((day) => day.date), [
    "2026-12-07", "2026-12-08", "2026-12-09", "2026-12-10", "2026-12-11", "2026-12-12", "2026-12-13",
  ]);
});

Deno.test("each day with something on it gets one line with pickup, appointments and tasks", () => {
  const { body } = buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0);
  assertStringIncludes(body, "Mo: 🚗 15:20 (Alex)");
  assertStringIncludes(body, "Di: 1 Termin · 💶 20 €");
  assertStringIncludes(body, "Mi: 1 Termin · 1 Aufgabe · 💶 5 €");
});

Deno.test("days without anything are summed up in one line", () => {
  const { body } = buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0);
  assertStringIncludes(body, "Frei: Sa, So");
});

Deno.test("a pickup without a driver is called out first, and puts a one on the icon", () => {
  const message = buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0);
  assertEquals(message.body.split("\n")[0], "🚗 Noch niemand eingetragen: Do");
  assertEquals(message.badge, 1);
  assertStringIncludes(message.body, "Do: 🚗 16:20 (niemand)");
});

Deno.test("with every pickup covered there is no number on the icon", () => {
  const covered: FamilyData = {
    ...data,
    children: [{ ...kim, pickupDrivers: { "2026-12-07": kim.pickupDrivers["2026-12-07"], "2026-12-10": { id: "u-sam", name: "Sam" } } }],
  };
  const message = buildWeekDigest(weekAhead(covered, "2026-12-06"), () => 0);
  assertEquals(message.badge, undefined);
  assertEquals(message.body.includes("Noch niemand"), false);
});

Deno.test("overdue tasks are counted once", () => {
  const { body } = buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0);
  assertStringIncludes(body, "1 Aufgabe überfällig");
});

Deno.test("an empty week says so", () => {
  const empty: FamilyData = { children: [], items: [], holidays: [], tasks: [] };
  assertEquals(buildWeekDigest(weekAhead(empty, "2026-12-06"), () => 0).body, "Die Woche ist noch leer. Einen guten Start!");
});

Deno.test("holidays are named on their days", () => {
  const holiday: FamilyData = { ...data, holidays: [{ name: "Winterferien", startsOn: "2026-12-11", endsOn: "2026-12-13" }] };
  assertStringIncludes(buildWeekDigest(weekAhead(holiday, "2026-12-06"), () => 0).body, "Fr: Ferien: Winterferien");
});

// ---- "Who is away when": one line per absence that touches the week ----

Deno.test("an absence in the week is named with its people and days", () => {
  const trip: Absence = { startsOn: "2026-12-08", endsOn: "2026-12-10", people: ["u-alex"], names: ["Alex"] };
  assertStringIncludes(buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0, [trip]).body, "✈️ Alex weg: Di–Do");
});

Deno.test("an absence that begins before or ends after the week only shows its days in the week", () => {
  const long: Absence = { startsOn: "2026-12-01", endsOn: "2026-12-24", people: ["u-alex", "u-sam"], names: ["Alex", "Sam"] };
  assertStringIncludes(buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0, [long]).body, "✈️ Alex, Sam weg: Mo–So");
});

Deno.test("one day away is named with one day", () => {
  const day: Absence = { startsOn: "2026-12-09", endsOn: "2026-12-09", people: ["u-sam"], names: ["Sam"] };
  assertStringIncludes(buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0, [day]).body, "✈️ Sam weg: Mi");
});

Deno.test("when nobody is named the whole family is away", () => {
  const family: Absence = { startsOn: "2026-12-08", endsOn: "2026-12-09", people: [] };
  assertStringIncludes(buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0, [family]).body, "✈️ Familie weg: Di–Mi");
});

Deno.test("people without a known name are called somebody instead of leaving a hole", () => {
  const unknown: Absence = { startsOn: "2026-12-08", endsOn: "2026-12-08", people: ["u-x"], names: [""] };
  assertStringIncludes(buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0, [unknown]).body, "✈️ Jemand weg: Di");
});

Deno.test("absences outside the week and without any are not mentioned", () => {
  const later: Absence = { startsOn: "2026-12-20", endsOn: "2026-12-22", people: [], names: [] };
  const earlier: Absence = { startsOn: "2026-11-01", endsOn: "2026-11-05", people: [] };
  assertEquals(buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0, [later, earlier]).body.includes("weg:"), false);
  assertEquals(awayLines(weekAhead(data, "2026-12-06"), []), []);
});

Deno.test("the weather line of the week comes after the warnings and before the days", () => {
  const body = buildWeekDigest(weekAhead(data, "2026-12-06"), () => 0, [], "🌦️ Regen: Di, Mi").body.split("\n");
  assertEquals(body[0], "🚗 Noch niemand eingetragen: Do");
  assertEquals(body[1], "🌦️ Regen: Di, Mi");
  assertStringIncludes(body[2], "Mo:");
});

Deno.test("an empty week with weather still says that the week is empty", () => {
  const empty = { children: [], items: [], holidays: [], tasks: [] };
  const body = buildWeekDigest(weekAhead(empty, "2026-12-06"), () => 0, [], "🌤️ Die ganze Woche trocken").body;
  assertEquals(body, "🌤️ Die ganze Woche trocken\nDie Woche ist noch leer. Einen guten Start!");
});

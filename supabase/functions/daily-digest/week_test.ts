// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { ChildData, FamilyData } from "./digest.ts";
import { buildWeekDigest, weekAhead } from "./week.ts";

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

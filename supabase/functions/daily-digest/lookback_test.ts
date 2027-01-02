// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { ChildData, FamilyData } from "./digest.ts";
import { councilLine, lookbackLine, lookbackRange, weekBehind } from "./lookback.ts";
import { buildWeekDigest } from "./week.ts";

const SAM = { id: "u-sam", name: "Sam" };
// 2026-12-06 is a Sunday: the week that is over is Monday 30 Nov to Sunday 6 Dec.
const SUNDAY = "2026-12-06";
const kim: ChildData = {
  id: "c-kim", name: "Kim", pickupNotes: [], pickupNoteOverrides: {},
  // pickup and drop-off every weekday
  pickups: { 1: "15:20:00", 2: "15:20:00", 3: "15:20:00", 4: "15:20:00", 5: "15:20:00" },
  pickupRemind: {}, pickupOverrides: {}, pickupDrivers: {},
  dropoffs: { 1: "08:30:00", 2: "08:30:00", 3: "08:30:00", 4: "08:30:00", 5: "08:30:00" },
};
const family = (child: Partial<ChildData>): FamilyData => ({
  children: [{ ...kim, ...child }], items: [], holidays: [], tasks: [],
});

Deno.test("the look back range is the seven days up to and including today", () => {
  assertEquals(lookbackRange(SUNDAY), { start: "2026-11-30", end: "2026-12-07", name: "Woche", nameEn: "Week" });
});

Deno.test("only pickups with somebody entered are counted", () => {
  const data = family({ pickupDrivers: { "2026-12-01": SAM, "2026-12-03": SAM } });
  assertEquals(weekBehind(data, SUNDAY).pickups, 2);
});

Deno.test("a standing drop-off driver counts for every day with a drop-off", () => {
  const data = family({ dropoffDefaultDriver: SAM });
  assertEquals(weekBehind(data, SUNDAY).dropoffs, 5);
});

Deno.test("a drop-off that was cancelled for a day does not count", () => {
  const data = family({ dropoffDefaultDriver: SAM, dropoffOverrides: { "2026-12-02": null } });
  assertEquals(weekBehind(data, SUNDAY).dropoffs, 4);
});

Deno.test("days of the week before the seven days are not counted", () => {
  const data = family({ pickupDrivers: { "2026-11-27": SAM, "2026-12-01": SAM } });
  assertEquals(weekBehind(data, SUNDAY).pickups, 1);
});

Deno.test("a pickup nobody was entered for is not counted", () => {
  assertEquals(weekBehind(family({}), SUNDAY), { pickups: 0, dropoffs: 0 });
});

Deno.test("the look back thanks and names counts only", () => {
  const line = lookbackLine({ tasksDone: 9, pickups: 4, dropoffs: 5 });
  assertEquals(line, "🌼 Diese Woche: 9 Aufgaben erledigt, 4× abgeholt, 5× weggebracht. Danke euch!");
});

Deno.test("one task reads in the singular and zero parts are left out", () => {
  assertEquals(lookbackLine({ tasksDone: 1, pickups: 0, dropoffs: 0 }), "🌼 Diese Woche: 1 Aufgabe erledigt. Danke euch!");
});

Deno.test("a week without anything to look back on gets no line", () => {
  assertEquals(lookbackLine({ tasksDone: 0, pickups: 0, dropoffs: 0 }), null);
});

Deno.test("the family council line names what waits, and nothing if nothing waits", () => {
  assertEquals(councilLine(2, 3), "🗒️ Familienrat: 2 Vorschläge offen, 3 Aufgaben überfällig");
  assertEquals(councilLine(1, 1), "🗒️ Familienrat: 1 Vorschlag offen, 1 Aufgabe überfällig");
  assertEquals(councilLine(0, 2), "🗒️ Familienrat: 2 Aufgaben überfällig");
  assertEquals(councilLine(3, 0), "🗒️ Familienrat: 3 Vorschläge offen");
  assertEquals(councilLine(0, 0), null);
});

Deno.test("the week push ends with the council and the look back, and says overdue only once", () => {
  const plan = {
    date: "2026-12-07", holiday: null, children: [], items: [], tasksDue: [], overdue: 2, cashCents: 0,
  };
  const body = buildWeekDigest(
    [plan], () => 0, [], null, [], ["🗒️ Familienrat: 2 Aufgaben überfällig", "🌼 Diese Woche: 1 Aufgabe erledigt. Danke euch!"],
  ).body;
  assertStringIncludes(body, "🗒️ Familienrat: 2 Aufgaben überfällig");
  assertEquals(body.split("überfällig").length - 1, 1, "overdue is named once");
  assertEquals(body.endsWith("Danke euch!"), true);
});

Deno.test("without the extra lines the week push stays as it was", () => {
  const plan = {
    date: "2026-12-07", holiday: null, children: [], items: [], tasksDue: [], overdue: 2, cashCents: 0,
  };
  assertStringIncludes(buildWeekDigest([plan], () => 0).body, "2 Aufgaben überfällig");
});

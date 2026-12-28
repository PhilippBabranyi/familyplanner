// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { buildDigest, type CalendarItem, type ChildData, type FamilyData, planDay } from "./digest.ts";
import { buildWeekDigest } from "./week.ts";

// "Sam is entered for the pickup but has the dentist at the same time: the push warns me."
// 2026-12-03 is a Thursday.
const THURSDAY = "2026-12-03";

const kim = (driver: { id: string; name: string } | null = { id: "u-sam", name: "Sam" }): ChildData => ({
  id: "c-kim", name: "Kim", pickupNotes: [], pickupNoteOverrides: {},
  pickups: { 4: "15:20:00" }, pickupRemind: {}, pickupOverrides: {},
  pickupDrivers: driver ? { [THURSDAY]: driver } : {},
});

const appointment = (time: string, assignee: string | null, extra: Partial<CalendarItem> = {}): CalendarItem => ({
  title: "Zahnarzt", startsOn: THURSDAY, atTime: `${time}:00`, weekdays: [], repeatUntil: null,
  skipHolidays: false, assignee, cashCents: null, ...extra,
});

const family = (items: CalendarItem[], children: ChildData[] = [kim()]): FamilyData => ({
  children, items, holidays: [], tasks: [],
});

type Clash = { title: string; time: string } | undefined;
const clashOf = (data: FamilyData, child = 0): Clash =>
  (planDay(data, THURSDAY).children[child] as unknown as { clash?: Clash }).clash;

Deno.test("an appointment of the driver shortly before the pickup is a collision", () => {
  assertEquals(clashOf(family([appointment("15:00", "Sam")])), { title: "Zahnarzt", time: "15:00" });
});

Deno.test("an appointment at the very time of the pickup is a collision", () => {
  assertEquals(clashOf(family([appointment("15:20", "Sam")]))?.time, "15:20");
});

Deno.test("an appointment that starts a little after the pickup still collides (the way back)", () => {
  assertEquals(clashOf(family([appointment("15:30", "Sam")]))?.time, "15:30");
});

Deno.test("the window: from 90 minutes before to 15 minutes after the pickup", () => {
  assertEquals(clashOf(family([appointment("13:51", "Sam")]))?.time, "13:51");
  assertEquals(clashOf(family([appointment("13:50", "Sam")])), undefined, "90 minutes before is early enough");
  assertEquals(clashOf(family([appointment("15:35", "Sam")]))?.time, "15:35");
  assertEquals(clashOf(family([appointment("15:36", "Sam")])), undefined, "after the window");
  assertEquals(clashOf(family([appointment("09:00", "Sam")])), undefined);
  assertEquals(clashOf(family([appointment("18:00", "Sam")])), undefined);
});

Deno.test("an appointment of somebody else is no collision", () => {
  assertEquals(clashOf(family([appointment("15:00", "Alex")])), undefined);
});

Deno.test("an appointment for nobody in particular is no collision", () => {
  assertEquals(clashOf(family([appointment("15:00", null)])), undefined);
});

Deno.test("the name is compared without regard to upper and lower case", () => {
  assertEquals(clashOf(family([appointment("15:00", "sam")]))?.time, "15:00");
});

Deno.test("without an entered driver there is nothing to collide", () => {
  assertEquals(clashOf(family([appointment("15:00", "Sam")], [kim(null)])), undefined);
});

Deno.test("a cancelled appointment is no collision", () => {
  assertEquals(clashOf(family([appointment("15:00", "Sam", { cancelledOn: [THURSDAY] })])), undefined);
});

Deno.test("an appointment on another day is no collision", () => {
  assertEquals(clashOf(family([appointment("15:00", "Sam", { startsOn: "2026-12-10" })])), undefined);
});

Deno.test("a weekly appointment collides on its weekday", () => {
  const weekly = appointment("15:00", "Sam", { startsOn: "2026-09-01", weekdays: [4] });
  assertEquals(clashOf(family([weekly]))?.time, "15:00");
});

Deno.test("with several appointments the earliest colliding one is named", () => {
  const found = clashOf(family([appointment("15:30", "Sam", { title: "Chor" }), appointment("15:00", "Sam")]));
  assertEquals(found, { title: "Zahnarzt", time: "15:00" });
});

Deno.test("a second child with a pickup far from the appointment has no collision", () => {
  const lena: ChildData = { ...kim(), id: "c-lena", name: "Lena", pickups: { 4: "12:00:00" } };
  const data = family([appointment("15:00", "Sam")], [kim(), lena]);
  assertEquals(clashOf(data, 0)?.time, "15:00");
  assertEquals(clashOf(data, 1), undefined);
});

Deno.test("the morning and the evening push warn right below the pickup", () => {
  const plan = planDay(family([appointment("15:00", "Sam")]), THURSDAY);
  for (const slot of ["morning", "evening"] as const) {
    const lines = buildDigest(slot, plan, () => 0).body.split("\n");
    assertEquals(lines[0], "Abholung Kim 15:20 (Sam)");
    assertEquals(lines[1], "⚠️ Sam: 15:00 Zahnarzt kollidiert mit Abholung Kim 15:20");
  }
});

Deno.test("no collision, no warning line", () => {
  const plan = planDay(family([appointment("09:00", "Sam")]), THURSDAY);
  assertEquals(buildDigest("morning", plan, () => 0).body.includes("kollidiert"), false);
});

Deno.test("the look at the week names the days with a collision", () => {
  const plan = planDay(family([appointment("15:00", "Sam")]), THURSDAY);
  assertStringIncludes(buildWeekDigest([plan], () => 0).body, "⚠️ Abholung kollidiert mit einem Termin: Do");
});

Deno.test("the look at the week without a collision has no such line", () => {
  const plan = planDay(family([appointment("09:00", "Sam")]), THURSDAY);
  assertEquals(buildWeekDigest([plan], () => 0).body.includes("kollidiert"), false);
});

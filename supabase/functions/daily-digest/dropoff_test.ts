// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
// "The way to school": the drop-off, with the same functions as the pickup. All people are invented.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  type Absence,
  buildDigest,
  type ChildData,
  type Clock,
  dropoffReminders,
  dropoffSlot,
  type FamilyData,
  planDay,
} from "./digest.ts";
import { loadDropoff } from "./index.ts";

const SAM = { id: "u-sam", name: "Sam" };
const ALEX = { id: "u-alex", name: "Alex" };
const EVERY_DAY = { 1: "08:30:00", 2: "08:30:00", 3: "08:30:00", 4: "08:30:00", 5: "08:30:00" };

const kim = (extra: Partial<ChildData> = {}): ChildData => ({
  id: "c-kim", name: "Kim", pickupNotes: [], pickupNoteOverrides: {},
  pickups: {}, pickupRemind: {}, pickupDrivers: {}, pickupOverrides: {},
  dropoffs: EVERY_DAY, dropoffRemind: 30, dropoffOverrides: {}, dropoffDrivers: {}, dropoffDefaultDriver: SAM,
  ...extra,
});
const family = (child: ChildData, extra: Partial<FamilyData> = {}): FamilyData => ({
  children: [child], items: [], holidays: [], tasks: [], ...extra,
});
// 2026-12-01 is a Tuesday.
const TUESDAY = "2026-12-01";
const dayOf = (data: FamilyData, date = TUESDAY) => planDay(data, date).children[0];
const clock = (minutes: number, date = TUESDAY, weekday = 2): Clock => ({ date, weekday, minutes });
const at = (hours: number, minutes: number) => hours * 60 + minutes;

Deno.test("every school day has a drop-off at 8:30, brought by the standing driver", () => {
  const day = dayOf(family(kim()));
  assertEquals(day.dropoff, "08:30");
  assertEquals(day.dropoffDriver, "Sam");
  assertEquals(day.dropoffDriverId, "u-sam");
});

Deno.test("a driver entered for the day beats the standing driver", () => {
  const day = dayOf(family(kim({ dropoffDrivers: { [TUESDAY]: ALEX } })));
  assertEquals(day.dropoffDriver, "Alex");
});

Deno.test("with nobody entered and no standing driver the drop-off is open", () => {
  const day = dayOf(family(kim({ dropoffDefaultDriver: null })));
  assertEquals(day.dropoff, "08:30");
  assertEquals(day.dropoffDriver, null);
  assertEquals(day.dropoffDriverId, undefined);
});

Deno.test("no drop-off at the weekend", () => {
  assertEquals(dayOf(family(kim()), "2026-12-05").dropoff, undefined);
  assertEquals(dayOf(family(kim()), "2026-12-06").dropoff, undefined);
});

Deno.test("a changed time and a cancelled day are respected", () => {
  assertEquals(dayOf(family(kim({ dropoffOverrides: { [TUESDAY]: "08:00:00" } }))).dropoff, "08:00");
  assertEquals(dayOf(family(kim({ dropoffOverrides: { [TUESDAY]: null } }))).dropoff, undefined);
});

Deno.test("no drop-off in the holidays", () => {
  const data = family(kim(), { holidays: [{ name: "Winterferien", startsOn: "2026-11-30", endsOn: "2026-12-04" }] });
  assertEquals(dayOf(data).dropoff, undefined);
  assertEquals(dayOf(data, "2026-12-07").dropoff, "08:30");
});

Deno.test("no drop-off while the child is away", () => {
  const away: Absence = { startsOn: TUESDAY, endsOn: TUESDAY, people: ["person:c-kim"] };
  assertEquals(dayOf(family(kim(), { absences: [away] })).dropoff, undefined);
});

Deno.test("a driver who is away cannot bring the child: the day is open and says why", () => {
  const away: Absence = { startsOn: TUESDAY, endsOn: TUESDAY, people: ["u-sam"], names: ["Sam"] };
  const day = dayOf(family(kim(), { absences: [away] }));
  assertEquals(day.dropoffDriver, null);
  assertEquals(day.dropoffDriverAway, "Sam");
  assertEquals(day.dropoffDriverId, undefined);
});

Deno.test("a child without drop-off data is planned as before", () => {
  const plain = kim();
  delete plain.dropoffs;
  const day = dayOf(family(plain));
  assertEquals("dropoff" in day, false);
});

Deno.test("the morning push names the drop-off, before the pickup", () => {
  const data = family(kim({ pickups: { 2: "15:20:00" } }));
  const body = buildDigest("morning", planDay(data, TUESDAY), () => 0).body.split("\n");
  assertEquals(body[0], "🏫 Wegbringen Kim 08:30 (Sam)");
  assertStringIncludes(body[1], "Abholung Kim 15:20");
});

Deno.test("an open drop-off is said so and puts a one on the icon in the evening", () => {
  const data = family(kim({ dropoffDefaultDriver: null }));
  const evening = buildDigest("evening", planDay(data, TUESDAY), () => 0);
  assertStringIncludes(evening.body, "🏫 Wegbringen Kim 08:30: noch niemand eingetragen");
  assertEquals(evening.badge, 1);
  const covered = buildDigest("evening", planDay(family(kim()), TUESDAY), () => 0);
  assertEquals(covered.badge, undefined);
});

Deno.test("a driver who is away is named in the push", () => {
  const away: Absence = { startsOn: TUESDAY, endsOn: TUESDAY, people: ["u-sam"], names: ["Sam"] };
  const body = buildDigest("morning", planDay(family(kim(), { absences: [away] }), TUESDAY), () => 0).body;
  assertStringIncludes(body, "Sam ist abwesend, noch niemand eingetragen");
});

Deno.test("the reminder comes 30 minutes before, to the driver", () => {
  const due = dropoffReminders(family(kim()), clock(at(8, 0)));
  assertEquals(due.length, 1);
  assertEquals(due[0].driverId, "u-sam");
  assertEquals(due[0].childId, "c-kim");
  assertEquals(due[0].message.title, "🏫 Zeit zum Losfahren");
  assertEquals(due[0].message.body, "Wegbringen Kim um 08:30. Du bringst heute weg.");
});

Deno.test("the reminder is not early, not after the time, and a missed tick is made up for", () => {
  assertEquals(dropoffReminders(family(kim()), clock(at(7, 59))).length, 0);
  assertEquals(dropoffReminders(family(kim()), clock(at(8, 29))).length, 1);
  assertEquals(dropoffReminders(family(kim()), clock(at(8, 30))).length, 0);
});

Deno.test("the lead time of the child counts", () => {
  const data = family(kim({ dropoffRemind: 45 }));
  assertEquals(dropoffReminders(data, clock(at(7, 45))).length, 1);
  assertEquals(dropoffReminders(data, clock(at(7, 44))).length, 0);
});

Deno.test("a changed time moves the reminder", () => {
  const data = family(kim({ dropoffOverrides: { [TUESDAY]: "08:00:00" } }));
  assertEquals(dropoffReminders(data, clock(at(7, 40))).length, 1);
  assertEquals(dropoffReminders(data, clock(at(8, 0))).length, 0);
});

Deno.test("no reminder when nobody is going, on holidays or on a cancelled day", () => {
  assertEquals(dropoffReminders(family(kim({ dropoffDefaultDriver: null })), clock(at(8, 10))).length, 0);
  const holiday = family(kim(), { holidays: [{ name: "Ferien", startsOn: TUESDAY, endsOn: TUESDAY }] });
  assertEquals(dropoffReminders(holiday, clock(at(8, 10))).length, 0);
  assertEquals(dropoffReminders(family(kim({ dropoffOverrides: { [TUESDAY]: null } })), clock(at(8, 10))).length, 0);
});

Deno.test("no reminder to a driver who is away", () => {
  const away: Absence = { startsOn: TUESDAY, endsOn: TUESDAY, people: ["u-sam"], names: ["Sam"] };
  assertEquals(dropoffReminders(family(kim(), { absences: [away] }), clock(at(8, 10))).length, 0);
});

Deno.test("each child gets its own reminder slot", () => {
  assertEquals(dropoffSlot("c-kim"), "dropoff:c-kim");
  assertEquals(dropoffSlot("c-lena") === dropoffSlot("c-kim"), false);
});

Deno.test("the rows of the database become the drop-off of the child", () => {
  const names = new Map([["u-sam", "Sam"], ["u-alex", "Alex"]]);
  const loaded = loadDropoff(
    [{ weekday: 1, dropoff_time: "08:30:00" }, { weekday: 2, dropoff_time: "08:00:00" }],
    [{ day: "2026-12-02", driver: "u-alex" }],
    [{ day: "2026-12-03", dropoff_time: null }, { day: "2026-12-04", dropoff_time: "09:00:00" }],
    { default_driver: "u-sam", remind_minutes: 20 },
    names,
  );
  assertEquals(loaded.dropoffs, { 1: "08:30:00", 2: "08:00:00" });
  assertEquals(loaded.dropoffDrivers, { "2026-12-02": ALEX });
  assertEquals(loaded.dropoffOverrides, { "2026-12-03": null, "2026-12-04": "09:00:00" });
  assertEquals(loaded.dropoffDefaultDriver, SAM);
  assertEquals(loaded.dropoffRemind, 20);
});

Deno.test("without settings there is no standing driver and 30 minutes of notice", () => {
  const loaded = loadDropoff([], [], [], null, new Map());
  assertEquals(loaded.dropoffDefaultDriver, null);
  assertEquals(loaded.dropoffRemind, 30);
  assertEquals(loaded.dropoffs, {});
});

// The morning, evening and Sunday push, the weather and the family council lines in English for an English phone.
// German stays the default and is tested elsewhere. All people and places are invented. 2026-12-01 is a Tuesday.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  type CalendarItem,
  type ChildData,
  type DayPlan,
  type FamilyData,
  formatEuro,
  type OpenTask,
  planDay,
} from "./digest.ts";
import { buildDigest } from "./digest.ts";
import { councilLine, lookbackLine } from "./lookback.ts";
import { type Occasion, weekOccasionLines } from "./occasions.ts";
import { buildWeekDigest, dayName, awayLines, weekAhead } from "./week.ts";
import { type DayWeather, type Hour, weatherLine, weekWeatherLine } from "./weather.ts";

const TUESDAY = "2026-12-01";
const SAM = { id: "u-sam", name: "Sam" };
const first = () => 0;

const kim = (extra: Partial<ChildData> = {}): ChildData => ({
  id: "c-kim", name: "Kim", pickupNotes: [{ weekday: 2, validFrom: "2026-09-01", note: "Ballet bag" }],
  pickupNoteOverrides: {}, pickups: { 2: "15:20:00" }, pickupRemind: {}, pickupOverrides: {},
  pickupDrivers: { [TUESDAY]: SAM },
  dropoffs: { 2: "08:30:00" }, dropoffRemind: 30, dropoffOverrides: {}, dropoffDrivers: {}, dropoffDefaultDriver: SAM,
  ...extra,
});
const dentist: CalendarItem = {
  id: "i-1", title: "Dentist", startsOn: TUESDAY, atTime: "15:00:00", weekdays: [], repeatUntil: null,
  skipHolidays: false, assignee: "Sam", assigneeId: "u-sam", cashCents: 2000, place: "Main Street 1", note: "Bring card",
};
const task = (id: string, title: string, dueOn: string): OpenTask => ({
  id, title, assignee: null, assigneeId: null, dueOn, dueTime: null, cashCents: null,
});
const family = (extra: Partial<FamilyData> = {}): FamilyData => ({
  children: [kim()], items: [dentist], holidays: [],
  tasks: [task("t-1", "File taxes", TUESDAY), task("t-2", "Old task", "2026-11-28")], ...extra,
});

Deno.test("the morning push reads English line by line, in the same order as the German one", () => {
  const plan = planDay(family(), TUESDAY);
  const en = buildDigest("morning", plan, first, "🌤️ 5° to 9°, dry", "en");
  assertEquals(en.title, "☀️ Good morning! Here's today");
  assertEquals(en.body.split("\n"), [
    "🌤️ 5° to 9°, dry",
    "🏫 Drop-off Kim 08:30 (Sam)",
    "Pickup Kim 15:20 (Sam)",
    "⚠️ Sam: 15:00 Dentist clashes with Pickup Kim 15:20",
    "🎒 Bring: Ballet bag",
    "15:00 Dentist (Sam) @ Main Street 1 – Bring card",
    "Tasks: File taxes",
    "1 task overdue",
    "Cash: €20",
  ]);
  const de = buildDigest("morning", plan, first, "🌤️ 5° bis 9°, trocken");
  assertEquals(de.title, "☀️ Guten Morgen! Das steht heute an");
  assertEquals(de.body.split("\n").length, en.body.split("\n").length);
  assertEquals(buildDigest("morning", plan, first, null, "de"), buildDigest("morning", plan, first, null));
});

Deno.test("the evening push has its own English titles and leaves out the overdue count", () => {
  const plan = planDay(family(), TUESDAY);
  const evening = buildDigest("evening", plan, first, null, "en");
  assertEquals(evening.title, "🌙 On the plan tomorrow");
  assertEquals(evening.body.includes("overdue"), false);
  assertEquals(buildDigest("evening", plan, () => 0.99, null, "en").title, "🌆 Good evening! Here's tomorrow");
});

Deno.test("open pickups say nobody is entered yet in English and keep the badge", () => {
  const open = planDay(family({ children: [kim({ pickupDrivers: {}, dropoffDefaultDriver: undefined })], items: [], tasks: [] }), TUESDAY);
  const evening = buildDigest("evening", open, first, null, "en");
  assertStringIncludes(evening.body, "🚗 Pickup Kim 15:20: nobody entered yet");
  assertStringIncludes(evening.body, "🏫 Drop-off Kim 08:30: nobody entered yet");
  assertEquals(evening.badge, 1);
});

Deno.test("an absent driver is named in English", () => {
  const away = planDay(
    family({ items: [], tasks: [], absences: [{ startsOn: TUESDAY, endsOn: TUESDAY, people: ["u-sam"], names: ["Sam"] }] }),
    TUESDAY,
  );
  const body = buildDigest("morning", away, first, null, "en").body;
  assertStringIncludes(body, "🚗 Pickup Kim 15:20: Sam is away, nobody entered yet");
});

Deno.test("more than four appointments and more than three tasks are cut off in English", () => {
  const many = Array.from({ length: 5 }, (_, index): CalendarItem => ({
    ...dentist, id: `i-${index}`, title: `Visit ${index}`, atTime: `1${index}:00:00`, cashCents: null, place: undefined, note: undefined,
  }));
  const tasks = ["a", "b", "c", "d", "e"].map((name, index) => task(`t-${index}`, `Task ${name}`, TUESDAY));
  const body = buildDigest("morning", planDay(family({ children: [], items: many, tasks }), TUESDAY), first, null, "en").body;
  assertStringIncludes(body, "… and 1 more appointment");
  assertStringIncludes(body, "Tasks: Task a, Task b, Task c and 2 more");
});

Deno.test("an empty day and a holiday read English", () => {
  const empty = planDay(family({ children: [], items: [], tasks: [] }), TUESDAY);
  assertEquals(buildDigest("morning", empty, first, null, "en").body, "Nothing planned today. Have a great day!");
  assertEquals(buildDigest("evening", empty, first, null, "en").body, "Nothing planned tomorrow. Good night!");
  const holiday = planDay(
    family({ children: [], items: [], tasks: [], holidays: [{ name: "Winter break", startsOn: TUESDAY, endsOn: TUESDAY }] }),
    TUESDAY,
  );
  assertEquals(buildDigest("morning", holiday, first, null, "en").body, "Holiday: Winter break");
});

Deno.test("money is written the English way", () => {
  assertEquals(formatEuro(2000, "en"), "€20");
  assertEquals(formatEuro(550, "en"), "€5.50");
  assertEquals(formatEuro(550), "5,50 €");
});

const hours = (temp: number, rainy: Record<number, true> = {}): Hour[] =>
  Array.from({ length: 24 }, (_, hour) => ({ hour, tempC: temp, rainMm: 0, rainChance: rainy[hour] ? 80 : 0 }));
const weather = (min: number, max: number, rainy: Record<number, true> = {}): DayWeather => ({
  minC: min, maxC: max, hours: hours(min, rainy),
});

Deno.test("the weather line reads English: dry, rain from an hour, all day, frost and heat", () => {
  assertEquals(weatherLine(weather(4, 11), "en"), "🌤️ 4° to 11°, dry");
  assertEquals(weatherLine(weather(9, 9), "en"), "🌤️ 9°, dry");
  assertEquals(weatherLine(weather(6, 9, { 14: true }), "en"), "☔ 6° to 9°, rain from 14:00 – pack a rain jacket");
  const allDay = Object.fromEntries(Array.from({ length: 10 }, (_, index) => [index + 8, true])) as Record<number, true>;
  assertEquals(weatherLine(weather(6, 9, allDay), "en"), "☔ 6° to 9°, rain all day – pack a rain jacket");
  assertEquals(weatherLine(weather(-3, 1), "en"), "🥶 -3° to 1°, frost – dress warmly");
  assertEquals(weatherLine(weather(20, 30), "en"), "🥵 20° to 30°, hot – pack sunscreen and water");
  assertEquals(weatherLine(null, "en"), null);
  assertEquals(weatherLine(weather(4, 11)), "🌤️ 4° bis 11°, trocken");
});

Deno.test("the week's weather reads English", () => {
  const rain = weather(6, 9, { 14: true });
  assertEquals(
    weekWeatherLine([{ name: "Mon", weather: weather(8, 12) }, { name: "Tue", weather: rain }, { name: "Wed", weather: weather(-2, 1) }], "en"),
    "🌦️ Rain: Tue · 🥶 Frost: Wed",
  );
  assertEquals(weekWeatherLine([{ name: "Mon", weather: weather(8, 12) }], "en"), "🌤️ Dry all week");
  assertEquals(weekWeatherLine([{ name: "Mon", weather: null }], "en"), null);
});

Deno.test("the Sunday push reads English with days, free days, absences and occasions", () => {
  const data = family({
    items: [], tasks: [],
    children: [kim({ pickupDrivers: {} })],
    absences: [{ startsOn: "2026-12-02", endsOn: "2026-12-03", people: ["u-sam"], names: ["Sam"] }],
  });
  const plans: DayPlan[] = weekAhead(data, "2026-11-29");
  const push = buildWeekDigest(plans, first, data.absences, "🌤️ Dry all week", ["🎂 Anna Test: Fri"], [], "en");
  assertEquals(push.title, "📅 The week at a glance");
  assertEquals(push.body.split("\n"), [
    "🚗 Nobody entered yet: Tue",
    "✈️ Sam away: Wed–Thu",
    "🎂 Anna Test: Fri",
    "🌤️ Dry all week",
    "Tue: 🚗 15:20 (nobody)",
    "Free: Mon, Wed, Thu, Fri, Sat, Sun",
  ]);
  assertEquals(push.badge, 1);
  assertEquals(dayName(plans[0], "en"), "Mon");
  assertEquals(dayName(plans[0]), "Mo");
});

Deno.test("an empty week, a whole-family absence and unknown names read English", () => {
  const empty = weekAhead(family({ children: [], items: [], tasks: [] }), "2026-11-29");
  assertEquals(buildWeekDigest(empty, first, [], null, [], [], "en").body, "The week is still empty. Have a good start!");
  const all = awayLines(empty, [{ startsOn: "2026-12-01", endsOn: "2026-12-01", people: [] }], "en");
  assertEquals(all, ["✈️ Family away: Tue"]);
  assertEquals(awayLines(empty, [{ startsOn: "2026-12-01", endsOn: "2026-12-01", people: ["u-x"] }], "en"), ["✈️ Someone away: Tue"]);
});

Deno.test("the overdue line is added in English unless the family council line says it", () => {
  const overdue = weekAhead(family({ children: [], items: [], tasks: [task("t-9", "Old", "2026-11-20")] }), "2026-11-29");
  assertStringIncludes(buildWeekDigest(overdue, first, [], null, [], [], "en").body, "1 task overdue");
  const council = councilLine(0, 1, "en") as string;
  const body = buildWeekDigest(overdue, first, [], null, [], [council], "en").body;
  assertEquals(body.split("overdue").length - 1, 1);
});

Deno.test("the family council and the look back read English", () => {
  assertEquals(councilLine(2, 1, "en"), "🗒️ Family council: 2 suggestions open, 1 task overdue");
  assertEquals(councilLine(1, 0, "en"), "🗒️ Family council: 1 suggestion open");
  assertEquals(councilLine(0, 0, "en"), null);
  assertEquals(lookbackLine({ tasksDone: 9, pickups: 4, dropoffs: 5 }, "en"), "🌼 This week: 9 tasks done, 4× picked up, 5× dropped off. Thank you all!");
  assertEquals(lookbackLine({ tasksDone: 1, pickups: 0, dropoffs: 0 }, "en"), "🌼 This week: 1 task done. Thank you all!");
  assertEquals(lookbackLine({ tasksDone: 0, pickups: 0, dropoffs: 0 }, "en"), null);
  assertEquals(councilLine(2, 0), "🗒️ Familienrat: 2 Vorschläge offen");
});

Deno.test("occasions of the week read English day names", () => {
  const anna: Occasion = { id: "o-1", name: "Anna Test", kind: "birthday", month: 12, day: 4, year: 1980, remindDays: 1 };
  const plans = weekAhead(family({ children: [], items: [], tasks: [] }), "2026-11-29");
  assertEquals(weekOccasionLines([anna], plans, "en"), ["🎂 Anna Test: Fri"]);
  assertEquals(weekOccasionLines([anna], plans), ["🎂 Anna Test: Fr"]);
});

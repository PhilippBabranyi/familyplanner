// What the morning and evening push says. Pure functions, no database and no network, so they are easy to test.
//
// The rules for "which items happen on a day" mirror WeekBuilder.swift in the app: a one-off item happens on its
// start day; a series happens on its weekdays from its start day until its end day, and not on holidays if it
// skips them. There is no pickup on holidays.

import type { Lang, Localized, Text } from "./lang.ts";

export type Slot = "morning" | "evening";

/**
 * The kinds of push a person can switch off for themselves: the morning list, the evening look ahead (on Sunday the
 * week), "somebody entered something", the pickup reminder with the nudge at leaving, and the monthly recap.
 */
export type PushKind = "morning" | "evening" | "entries" | "pickup" | "recap" | "events" | "tasks" | "occasions";

/** The slots that are written to digest_log: the two digests, the pickup reminder of a child and the nudge at leaving. */
export type LogSlot = Slot | "leave" | "recap" | `pickup:${string}` | `dropoff:${string}` | `event:${string}` | `task:${string}` | `occasion:${string}`;

export interface CalendarItem {
  /** The id in the database. Needed for the reminder before the appointment (one per appointment and day). */
  id?: string;
  title: string;
  startsOn: string;
  /** "07:30" or "07:30:00" */
  atTime: string;
  /** ISO weekdays, 1 = Monday ... 7 = Sunday. Empty for a one-off item. */
  weekdays: number[];
  repeatUntil: string | null;
  skipHolidays: boolean;
  assignee: string | null;
  /** The account the appointment is for. Missing or null: everybody (also for a child, who has no phone). */
  assigneeId?: string | null;
  cashCents: number | null;
  /** The free note of the appointment ("bring the book"). Missing or empty: none. */
  note?: string | null;
  /** Where it takes place ("Schwimmbad Essen", or the name of a family place like "Schule"). Missing or empty: none. */
  place?: string | null;
  /** Minutes before the start for the reminder push; -1 for none; missing means 60. */
  remindMinutes?: number | null;
  /** Days (`yyyy-MM-dd`) on which this appointment is marked as cancelled ("ausgefallen"). */
  cancelledOn?: string[];
}

export interface Holiday {
  name: string;
  startsOn: string;
  endsOn: string;
}

/**
 * A time away. `people` holds the ids as the app stores them: the account id of a family member, or
 * `person:<id>` for a child. Empty means the whole family.
 */
export interface Absence {
  startsOn: string;
  endsOn: string;
  people: string[];
  /** The names of `people`, for the texts. Missing or empty: the whole family, or names that are not known. */
  names?: string[];
}

export interface OpenTask {
  /** Missing in older data and tests: such a task gets no reminder. */
  id?: string;
  /** The account (user id) the task is for; null for everybody or for a child without an account. */
  assigneeId?: string | null;
  title: string;
  assignee: string | null;
  dueOn: string;
  dueTime: string | null;
  cashCents: number | null;
}

/** What has to be taken along on a weekday, from `validFrom` on. An empty note means nothing. */
export interface PickupNote {
  weekday: number;
  validFrom: string;
  note: string;
}

/** The pickup of one child: times, who picks up, changes for single days and what to take along. */
export interface ChildData {
  id: string;
  /** First name of the child; the pickup is called "Abholung <name>". */
  name: string;
  /** The "take along" rhythm: a note counts from its start day until a later one for the same weekday. */
  pickupNotes: PickupNote[];
  /** Notes for single days (`yyyy-MM-dd`); an empty one means nothing that day. */
  pickupNoteOverrides: Record<string, string>;
  /** Pickup time by ISO weekday. */
  pickups: Record<number, string>;
  /** Minutes before the pickup at which the reminder comes, by ISO weekday. */
  pickupRemind: Record<number, number>;
  /** Changes for single days (`yyyy-MM-dd`): the changed time, or null if there is no pickup that day. */
  pickupOverrides: Record<string, string | null>;
  /** Who picks up on which day (`yyyy-MM-dd`). A day that is missing has nobody entered yet. */
  pickupDrivers: Record<string, { id: string; name: string }>;
  /** The drop-off ("Wegbringen"), same shape as the pickup. An extra that needs its migration: missing = none. */
  dropoffs?: Record<number, string>;
  /** Minutes before the drop-off at which the reminder comes. */
  dropoffRemind?: number;
  dropoffOverrides?: Record<string, string | null>;
  dropoffDrivers?: Record<string, { id: string; name: string }>;
  /** Who brings the child when nobody is entered for a day. */
  dropoffDefaultDriver?: { id: string; name: string } | null;
}

export interface FamilyData {
  /** The children that have a pickup. */
  children: ChildData[];
  items: CalendarItem[];
  holidays: Holiday[];
  /** Times away. An extra that needs its migration: missing means no absences. */
  absences?: Absence[];
  /** Tasks that are not done and have a due date. */
  tasks: OpenTask[];
}

/** The pickup of one child on one day. */
export interface ChildDay {
  childId: string;
  /** "Abholung Kim" */
  label: string;
  pickup: string | null;
  /** Name of the person who picks up, or null if nobody is entered. */
  pickupDriver: string | null;
  /** What to take along that day, or null. */
  bring: string | null;
  /** Name of the entered driver if that person is away that day (then `pickupDriver` is null: nobody can go). */
  pickupDriverAway?: string;
  /** An appointment of the entered driver that collides with the pickup (the earliest one), if there is one. */
  clash?: { title: string; time: string };
  /** True if it rains around the pickup at the school. Only set when the weather there is known. */
  rain?: boolean;
  /** The drop-off of that day: only set if there is one. */
  dropoff?: string;
  /** Name of the person who brings the child, or null if nobody is entered. */
  dropoffDriver?: string | null;
  dropoffDriverId?: string;
  /** Name of the entered driver if that person is away that day (then `dropoffDriver` is null). */
  dropoffDriverAway?: string;
}

export interface DayPlan {
  date: string;
  /** One entry per child. */
  children: ChildDay[];
  holiday: string | null;
  items: { time: string; title: string; assignee: string | null; note?: string; place?: string; rain?: boolean }[];
  tasksDue: { title: string; time: string | null; assignee: string | null }[];
  overdue: number;
  cashCents: number;
}

export interface Clock {
  /** `yyyy-MM-dd` in Europe/Berlin */
  date: string;
  /** ISO weekday, 1 = Monday ... 7 = Sunday */
  weekday: number;
  minutes: number;
}

const BERLIN = new Intl.DateTimeFormat("en-GB", {
  timeZone: "Europe/Berlin",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  weekday: "short",
  hour: "2-digit",
  minute: "2-digit",
  hourCycle: "h23",
});

const WEEKDAYS: Record<string, number> = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };

/** The wall clock in Berlin for a moment in time. */
export function berlinClock(moment: Date): Clock {
  const parts: Record<string, string> = {};
  for (const part of BERLIN.formatToParts(moment)) parts[part.type] = part.value;
  return {
    date: `${parts.year}-${parts.month}-${parts.day}`,
    weekday: WEEKDAYS[parts.weekday] ?? 1,
    minutes: Number(parts.hour) * 60 + Number(parts.minute),
  };
}

/** Minutes after midnight at which a slot is due: 7:00 on weekdays and 8:30 on weekends, 19:00 every evening. */
export function slotMinutes(slot: Slot, weekday: number): number {
  if (slot === "evening") return 19 * 60;
  return weekday >= 6 ? 8 * 60 + 30 : 7 * 60;
}

/** A missed tick is made up for within this time; later the slot is skipped. */
export const CATCH_UP_MINUTES = 90;

/** Mail suggestions older than this many days are deleted, decided or not. */
export const SUGGESTION_KEEP_DAYS = 30;
/** The change log (audit_log) keeps entries this many days; older ones are pruned nightly. */
export const AUDIT_KEEP_DAYS = 90;

/** The cleanup runs in the night, from 3:00 for an hour. It is safe to run it more than once. */
export function cleanupDue(clock: Clock): boolean {
  return clock.minutes >= 3 * 60 && clock.minutes < 4 * 60;
}

/** Suggestions created before this moment are deleted. */
export function suggestionCutoff(moment: Date): string {
  return new Date(moment.getTime() - SUGGESTION_KEEP_DAYS * 24 * 3600 * 1000).toISOString();
}

/** Change-log rows older than this moment are pruned. */
export function auditCutoff(moment: Date): string {
  return new Date(moment.getTime() - AUDIT_KEEP_DAYS * 24 * 3600 * 1000).toISOString();
}

/** The slots that are due right now (usually none or one). */
export function dueSlots(clock: Clock): Slot[] {
  const due: Slot[] = [];
  for (const slot of ["morning", "evening"] as const) {
    const start = slotMinutes(slot, clock.weekday);
    if (clock.minutes >= start && clock.minutes < start + CATCH_UP_MINUTES) due.push(slot);
  }
  return due;
}

export function addDays(date: string, days: number): string {
  const [year, month, day] = date.split("-").map(Number);
  const moved = new Date(Date.UTC(year, month - 1, day + days));
  return moved.toISOString().slice(0, 10);
}

/** ISO weekday of a `yyyy-MM-dd` date. */
export function isoWeekday(date: string): number {
  const [year, month, day] = date.split("-").map(Number);
  const raw = new Date(Date.UTC(year, month - 1, day)).getUTCDay();
  return raw === 0 ? 7 : raw;
}

function hhmm(time: string): string {
  return time.slice(0, 5);
}

function occurs(item: CalendarItem, date: string, weekday: number, inHoliday: boolean): boolean {
  if (item.cancelledOn?.includes(date)) return false;
  if (item.weekdays.length === 0) return item.startsOn === date;
  if (!item.weekdays.includes(weekday) || item.startsOn > date) return false;
  if (item.repeatUntil && date > item.repeatUntil) return false;
  return !(item.skipHolidays && inHoliday);
}

/**
 * What a child takes along on a day: the rhythm plus the note for that single day ("Piano book & Jumper").
 * An empty single-day note means nothing that day. Nothing in the holidays.
 */
export function bringNote(child: ChildData, date: string, inHoliday: boolean): string | null {
  if (inHoliday) return null;
  const weekday = isoWeekday(date);
  let current: PickupNote | null = null;
  for (const note of child.pickupNotes) {
    if (note.weekday !== weekday || note.validFrom > date) continue;
    if (!current || note.validFrom > current.validFrom) current = note;
  }
  const usual = current?.note.trim() || null;
  const single = child.pickupNoteOverrides[date];
  if (single === undefined) return usual;
  const extra = single.trim();
  if (!extra) return null;
  return usual ? `${usual} & ${extra}` : extra;
}

/** How the pickup of a child is called. */
export function pickupLabel(child: ChildData): string {
  return `Abholung ${child.name}`;
}

/** True if somebody is away on that day: an absence includes the day and names them (or the whole family). */
export function isAway(absences: Absence[], date: string, who: string): boolean {
  const key = who.toLowerCase();
  return absences.some((absence) =>
    absence.startsOn <= date && date <= absence.endsOn &&
    (absence.people.length === 0 || absence.people.some((person) => person.toLowerCase() === key))
  );
}

/** The drop-off of a child on a day: time, and who brings the child (the day's entry, else the standing driver). */
export function planDropoff(
  child: ChildData,
  date: string,
  noDropoff: boolean,
  absences: Absence[] = [],
): Pick<ChildDay, "dropoff" | "dropoffDriver" | "dropoffDriverId" | "dropoffDriverAway"> {
  if (noDropoff || !child.dropoffs) return {};
  const overrides = child.dropoffOverrides ?? {};
  const time = date in overrides ? overrides[date] : child.dropoffs[isoWeekday(date)] ?? null;
  if (!time) return {};
  const driver = child.dropoffDrivers?.[date] ?? child.dropoffDefaultDriver ?? undefined;
  const away = driver !== undefined && isAway(absences, date, driver.id);
  return {
    dropoff: hhmm(time),
    dropoffDriver: driver && !away ? driver.name : null,
    ...(driver && !away ? { dropoffDriverId: driver.id } : {}),
    ...(driver && away ? { dropoffDriverAway: driver.name } : {}),
  };
}

export function planChild(child: ChildData, date: string, inHoliday: boolean, absences: Absence[] = []): ChildDay {
  // A child that is away has no pickup, like on a holiday.
  const noPickup = inHoliday || isAway(absences, date, `person:${child.id}`);
  const changed = date in child.pickupOverrides;
  const regular = child.pickups[isoWeekday(date)] ?? null;
  const pickup = noPickup ? null : changed ? child.pickupOverrides[date] : regular;
  const driver = pickup ? child.pickupDrivers[date] : undefined;
  const driverAway = driver !== undefined && isAway(absences, date, driver.id);
  return {
    childId: child.id,
    label: pickupLabel(child),
    pickup: pickup ? hhmm(pickup) : null,
    pickupDriver: driver && !driverAway ? driver.name : null,
    bring: bringNote(child, date, noPickup),
    ...(driver && driverAway ? { pickupDriverAway: driver.name } : {}),
    ...planDropoff(child, date, noPickup, absences),
  };
}

/** An appointment collides with a pickup from this many minutes before it ... */
const CLASH_MINUTES_BEFORE = 90;
/** ... to this many minutes after it (the way back). The appointment has no end time in the data. */
const CLASH_MINUTES_AFTER = 15;

function minutesOfDay(time: string): number {
  const [hours, minutes] = hhmm(time).split(":").map(Number);
  return hours * 60 + minutes;
}

/** The earliest appointment of the entered driver that falls into the window around the pickup. */
export function findClash(
  child: ChildDay,
  items: { time: string; title: string; assignee: string | null }[],
  driver: string | null,
): { title: string; time: string } | undefined {
  if (!child.pickup || !driver) return undefined;
  const pickup = minutesOfDay(child.pickup);
  const found = items.find((item) => {
    if (!item.assignee || item.assignee.toLowerCase() !== driver.toLowerCase()) return false;
    const start = minutesOfDay(item.time);
    return start > pickup - CLASH_MINUTES_BEFORE && start <= pickup + CLASH_MINUTES_AFTER;
  });
  return found ? { title: found.title, time: found.time } : undefined;
}

const MAX_NOTE_CHARS = 60;

/** The first line of a note, shortened so that the push stays short. Nothing for an empty note. */
export function noteOf(note: string | null | undefined): { note?: string } {
  const first = (note ?? "").split("\n").map((line) => line.trim()).find((line) => line.length > 0);
  if (!first) return {};
  return { note: first.length > MAX_NOTE_CHARS ? `${first.slice(0, MAX_NOTE_CHARS - 1).trimEnd()}…` : first };
}

/** The place of an appointment as it goes into the plan: trimmed, and nothing if it is empty. */
export function placeOf(place: string | null | undefined): { place?: string } {
  const text = (place ?? "").trim();
  return text ? { place: text } : {};
}

export function planDay(data: FamilyData, date: string): DayPlan {
  const weekday = isoWeekday(date);
  const holiday = data.holidays.find((h) => h.startsOn <= date && date <= h.endsOn) ?? null;
  const items = data.items
    .filter((item) => occurs(item, date, weekday, holiday !== null))
    .sort((a, b) => hhmm(a.atTime).localeCompare(hhmm(b.atTime)));
  const due = data.tasks
    .filter((task) => task.dueOn === date)
    .sort((a, b) => (a.dueTime ?? "99:99").localeCompare(b.dueTime ?? "99:99"));
  const cash = [...items, ...due].reduce((sum, entry) => sum + (entry.cashCents ?? 0), 0);
  const planned = items.map((i) => ({ time: hhmm(i.atTime), title: i.title, assignee: i.assignee, ...placeOf(i.place), ...noteOf(i.note) }));
  const children = data.children.map((child) => {
    const day = planChild(child, date, holiday !== null, data.absences ?? []);
    const clash = findClash(day, planned, day.pickupDriver);
    return clash ? { ...day, clash } : day;
  });
  return {
    date,
    children,
    holiday: holiday?.name ?? null,
    items: planned,
    tasksDue: due.map((t) => ({ title: t.title, time: t.dueTime ? hhmm(t.dueTime) : null, assignee: t.assignee })),
    overdue: data.tasks.filter((task) => task.dueOn < date).length,
    cashCents: cash,
  };
}

export function formatEuro(cents: number, lang: Lang = "de"): string {
  const euros = Math.floor(cents / 100);
  const rest = cents % 100;
  if (lang === "en") return rest === 0 ? `€${euros}` : `€${euros}.${String(rest).padStart(2, "0")}`;
  return rest === 0 ? `${euros} €` : `${euros},${String(rest).padStart(2, "0")} €`;
}

const MORNING_TITLES = ["☀️ Guten Morgen! Das steht heute an", "🌤️ Der Tag im Überblick", "☕ Moin! Heute auf dem Plan"];
const EVENING_TITLES = ["🌙 Morgen auf dem Plan", "🎒 Kurz vorausgeschaut: morgen", "🌆 Guten Abend! Das kommt morgen"];
const MORNING_TITLES_EN = ["☀️ Good morning! Here's today", "🌤️ Your day at a glance", "☕ Morning! On the plan today"];
const EVENING_TITLES_EN = ["🌙 On the plan tomorrow", "🎒 A quick look ahead: tomorrow", "🌆 Good evening! Here's tomorrow"];

const MAX_ITEM_LINES = 4;
const MAX_TASK_NAMES = 3;

/** "Abholung Kim" -> "Kim" */
function nameOfLabel(label: string): string {
  return label.replace(/^Abholung /, "");
}

function withPerson(title: string, person: string | null): string {
  return person ? `${title} (${person})` : title;
}

/** The push for a slot: playful title, then the facts of the day, shortest first. */
export function buildDigest(
  slot: Slot,
  plan: DayPlan,
  random: () => number = Math.random,
  weather: string | null = null,
  lang: Lang = "de",
): { title: string; body: string; badge?: number } {
  if (lang === "en") return buildDigestEn(slot, plan, random, weather);
  const titles = slot === "morning" ? MORNING_TITLES : EVENING_TITLES;
  const title = titles[Math.floor(random() * titles.length) % titles.length];
  const lines: string[] = [];
  if (plan.holiday) lines.push(`Ferien: ${plan.holiday}`);
  if (weather) lines.push(weather);
  const weatherLines = lines.length;
  for (const child of plan.children) {
    if (!child.dropoff) continue;
    const name = nameOfLabel(child.label);
    lines.push(
      child.dropoffDriver
        ? `🏫 Wegbringen ${name} ${child.dropoff} (${child.dropoffDriver})`
        : child.dropoffDriverAway
        ? `🏫 Wegbringen ${name} ${child.dropoff}: ${child.dropoffDriverAway} ist abwesend, noch niemand eingetragen`
        : `🏫 Wegbringen ${name} ${child.dropoff}: noch niemand eingetragen`,
    );
  }
  for (const child of plan.children) {
    if (!child.pickup) continue;
    const rain = child.rain ? " ☔" : "";
    lines.push(
      child.pickupDriver
        ? `${child.label} ${child.pickup} (${child.pickupDriver})${rain}`
        : child.pickupDriverAway
        ? `🚗 ${child.label} ${child.pickup}: ${child.pickupDriverAway} ist abwesend, noch niemand eingetragen${rain}`
        : `🚗 ${child.label} ${child.pickup}: noch niemand eingetragen${rain}`,
    );
    if (child.clash && child.pickupDriver) {
      lines.push(
        `⚠️ ${child.pickupDriver}: ${child.clash.time} ${child.clash.title} kollidiert mit ${child.label} ${child.pickup}`,
      );
    }
  }
  for (const child of plan.children) {
    if (child.bring) lines.push(`🎒 Mitnehmen${plan.children.length > 1 ? ` (${nameOfLabel(child.label)})` : ""}: ${child.bring}`);
  }
  for (const item of plan.items.slice(0, MAX_ITEM_LINES)) {
    const where = item.place ? ` @ ${item.place}` : "";
    const rain = item.rain ? " ☔" : "";
    lines.push(`${item.time} ${withPerson(item.title, item.assignee)}${where}${rain}${item.note ? ` – ${item.note}` : ""}`);
  }
  if (plan.items.length > MAX_ITEM_LINES) lines.push(`… und ${plan.items.length - MAX_ITEM_LINES} weitere Termine`);
  if (plan.tasksDue.length > 0) {
    const names = plan.tasksDue.slice(0, MAX_TASK_NAMES).map((t) =>
      withPerson(t.time ? `${t.title} ${t.time}` : t.title, t.assignee)
    );
    const more = plan.tasksDue.length > MAX_TASK_NAMES ? ` und ${plan.tasksDue.length - MAX_TASK_NAMES} weitere` : "";
    lines.push(`Aufgaben: ${names.join(", ")}${more}`);
  }
  if (slot === "morning" && plan.overdue > 0) {
    lines.push(plan.overdue === 1 ? "1 Aufgabe überfällig" : `${plan.overdue} Aufgaben überfällig`);
  }
  if (plan.cashCents > 0) lines.push(`Bargeld: ${formatEuro(plan.cashCents)}`);
  // The weather alone does not make a day with plans: the empty text still comes after it.
  if (lines.length === weatherLines && !plan.holiday) {
    lines.push(slot === "morning" ? "Heute steht nichts an. Einen schönen Tag!" : "Morgen steht nichts an. Gute Nacht!");
  }
  // The evening before a pickup that nobody is entered for: one on the icon, until the app is opened.
  const openPickup = slot === "evening" &&
    plan.children.some((child) => (child.pickup && !child.pickupDriver) || (child.dropoff && !child.dropoffDriver));
  return { title, body: lines.join("\n"), ...(openPickup ? { badge: 1 } : {}) };
}

/** The same push in English: same lines in the same order, so that both languages tell the same day. */
function buildDigestEn(
  slot: Slot,
  plan: DayPlan,
  random: () => number,
  weather: string | null,
): { title: string; body: string; badge?: number } {
  const titles = slot === "morning" ? MORNING_TITLES_EN : EVENING_TITLES_EN;
  const title = titles[Math.floor(random() * titles.length) % titles.length];
  const lines: string[] = [];
  if (plan.holiday) lines.push(`Holiday: ${plan.holiday}`);
  if (weather) lines.push(weather);
  const weatherLines = lines.length;
  for (const child of plan.children) {
    if (!child.dropoff) continue;
    const name = nameOfLabel(child.label);
    lines.push(
      child.dropoffDriver
        ? `🏫 Drop-off ${name} ${child.dropoff} (${child.dropoffDriver})`
        : child.dropoffDriverAway
        ? `🏫 Drop-off ${name} ${child.dropoff}: ${child.dropoffDriverAway} is away, nobody entered yet`
        : `🏫 Drop-off ${name} ${child.dropoff}: nobody entered yet`,
    );
  }
  for (const child of plan.children) {
    if (!child.pickup) continue;
    const rain = child.rain ? " ☔" : "";
    const label = `Pickup ${nameOfLabel(child.label)}`;
    lines.push(
      child.pickupDriver
        ? `${label} ${child.pickup} (${child.pickupDriver})${rain}`
        : child.pickupDriverAway
        ? `🚗 ${label} ${child.pickup}: ${child.pickupDriverAway} is away, nobody entered yet${rain}`
        : `🚗 ${label} ${child.pickup}: nobody entered yet${rain}`,
    );
    if (child.clash && child.pickupDriver) {
      lines.push(`⚠️ ${child.pickupDriver}: ${child.clash.time} ${child.clash.title} clashes with ${label} ${child.pickup}`);
    }
  }
  for (const child of plan.children) {
    if (child.bring) lines.push(`🎒 Bring${plan.children.length > 1 ? ` (${nameOfLabel(child.label)})` : ""}: ${child.bring}`);
  }
  for (const item of plan.items.slice(0, MAX_ITEM_LINES)) {
    const where = item.place ? ` @ ${item.place}` : "";
    const rain = item.rain ? " ☔" : "";
    lines.push(`${item.time} ${withPerson(item.title, item.assignee)}${where}${rain}${item.note ? ` – ${item.note}` : ""}`);
  }
  const moreItems = plan.items.length - MAX_ITEM_LINES;
  if (moreItems > 0) lines.push(`… and ${moreItems} more ${moreItems === 1 ? "appointment" : "appointments"}`);
  if (plan.tasksDue.length > 0) {
    const names = plan.tasksDue.slice(0, MAX_TASK_NAMES).map((t) =>
      withPerson(t.time ? `${t.title} ${t.time}` : t.title, t.assignee)
    );
    const more = plan.tasksDue.length > MAX_TASK_NAMES ? ` and ${plan.tasksDue.length - MAX_TASK_NAMES} more` : "";
    lines.push(`Tasks: ${names.join(", ")}${more}`);
  }
  if (slot === "morning" && plan.overdue > 0) {
    lines.push(plan.overdue === 1 ? "1 task overdue" : `${plan.overdue} tasks overdue`);
  }
  if (plan.cashCents > 0) lines.push(`Cash: ${formatEuro(plan.cashCents, "en")}`);
  if (lines.length === weatherLines && !plan.holiday) {
    lines.push(slot === "morning" ? "Nothing planned today. Have a great day!" : "Nothing planned tomorrow. Good night!");
  }
  const openPickup = slot === "evening" &&
    plan.children.some((child) => (child.pickup && !child.pickupDriver) || (child.dropoff && !child.dropoffDriver));
  return { title, body: lines.join("\n"), ...(openPickup ? { badge: 1 } : {}) };
}

/** The day a slot talks about: today for the morning, tomorrow for the evening. */
export function targetDate(slot: Slot, today: string): string {
  return slot === "morning" ? today : addDays(today, 1);
}

export interface PickupReminder {
  childId: string;
  /** Account that has to leave soon. */
  driverId: string;
  message: Text;
  /** The same text in every language. */
  text: Localized;
}

/**
 * The reminders "time to leave" for today's pickups that are due: from `remind_minutes` before the pickup until the
 * pickup itself (a missed tick is made up for), only for children with somebody entered and not in the holidays.
 */
export function pickupReminders(data: FamilyData, clock: Clock): PickupReminder[] {
  const plan = planDay(data, clock.date);
  const due: PickupReminder[] = [];
  for (const child of data.children) {
    const day = plan.children.find((entry) => entry.childId === child.id);
    const driver = child.pickupDrivers[clock.date];
    if (!day?.pickup || !driver || day.pickupDriverAway) continue;
    const [hours, minutes] = day.pickup.split(":").map(Number);
    const pickupAt = hours * 60 + minutes;
    const lead = child.pickupRemind[clock.weekday] ?? Object.values(child.pickupRemind)[0] ?? 30;
    if (clock.minutes < pickupAt - lead || clock.minutes >= pickupAt) continue;
    const text: Localized = (lang) =>
      lang === "en"
        ? { title: "🚗 Time to leave", body: `Pickup ${child.name} at ${day.pickup}. You're doing the pickup today.` }
        : { title: "🚗 Zeit zum Losfahren", body: `${day.label} um ${day.pickup}. Du holst heute ab.` };
    due.push({ childId: child.id, driverId: driver.id, message: text("de"), text });
  }
  return due;
}

/** The digest_log slot of the pickup reminder of a child. */
export function pickupSlot(childId: string): LogSlot {
  return `pickup:${childId}`;
}

/** The nudge when the family leaves the house. */
export const LEAVE_MINUTES = 7 * 60 + 30;

/**
 * "Did you think of ...?" at 7:30, only on days with something to take along. A missed tick is made up for
 * within the catch-up time.
 */
export function leaveNudge(data: FamilyData, clock: Clock, lang: Lang = "de"): Text | null {
  if (clock.minutes < LEAVE_MINUTES || clock.minutes >= LEAVE_MINUTES + CATCH_UP_MINUTES) return null;
  const notes = planDay(data, clock.date).children.filter((child) => child.bring);
  if (notes.length === 0) return null;
  const en = lang === "en";
  const question = en ? "Did you remember to pack ...?" : "Habt ihr daran gedacht?";
  const body = notes.length === 1 && data.children.length === 1
    ? `${question} ${notes[0].bring}`
    : [question, ...notes.map((child) => `${nameOfLabel(child.label)}: ${child.bring}`)].join("\n");
  return { title: en ? "🎒 Almost time to go" : "🎒 Gleich geht's los", body };
}

/** Minutes before an appointment at which the reminder push comes. */
export const EVENT_REMIND_MINUTES = 60;
/** -1 in `remindMinutes`: no reminder for this appointment. */
export const NO_REMINDER = -1;

export interface EventReminder {
  itemId: string;
  /** The account that gets it, or null for the whole family. */
  userId: string | null;
  message: Text;
  /** The same text in every language. */
  text: Localized;
}

/**
 * The reminders that are due now. Every appointment says how long before its start the reminder comes
 * (`remindMinutes`, default 60, -1 for none). It is due from that moment on for up to an hour, but never after
 * the start, so "1 day before" comes at the same time of day the day before. An appointment for one person goes to
 * that person only, one for everybody (or for a child) to the whole family. Cancelled appointments and
 * appointments of a person who is away are left out.
 */
export function eventReminders(data: FamilyData, clock: Clock): EventReminder[] {
  const due: EventReminder[] = [];
  for (const item of data.items) {
    if (!item.id) continue;
    const before = item.remindMinutes ?? EVENT_REMIND_MINUTES;
    if (before === NO_REMINDER || before <= 0) continue;
    // What time is it at the start if the reminder is due now? That moment decides on which day it has to be.
    const target = clock.minutes + before;
    const days = Math.floor(target / 1440);
    const date = addDays(clock.date, days);
    const startsAt = (() => {
      const [hours, minutes] = hhmm(item.atTime).split(":").map(Number);
      return hours * 60 + minutes;
    })();
    const sinceDue = target - days * 1440 - startsAt;
    if (sinceDue < 0 || sinceDue >= Math.min(before, EVENT_REMIND_MINUTES)) continue;
    const holiday = data.holidays.some((h) => h.startsOn <= date && date <= h.endsOn);
    if (!occurs(item, date, isoWeekday(date), holiday)) continue;
    const userId = item.assigneeId ?? null;
    if (userId && isAway(data.absences ?? [], date, userId)) continue;
    const time = hhmm(item.atTime);
    const details = (lang: Lang) =>
      [lang === "en" ? time : `${time} Uhr`, item.place?.trim(), noteOf(item.note).note].filter(Boolean).join(" · ");
    const text: Localized = (lang) => ({ title: `⏰ ${when(before, lang)}: ${item.title}`, body: details(lang) });
    due.push({ itemId: item.id, userId, message: text("de"), text });
  }
  return due;
}

/** "Gleich" up to an hour before, then "In 2 Stunden" and "Morgen". */
function when(before: number, lang: Lang = "de"): string {
  if (lang === "en") {
    if (before <= 60) return "Soon";
    if (before >= 1440) return before === 1440 ? "Tomorrow" : `In ${Math.round(before / 1440)} days`;
    return `In ${Math.round(before / 60)} hours`;
  }
  if (before <= 60) return "Gleich";
  if (before >= 1440) return before === 1440 ? "Morgen" : `In ${Math.round(before / 1440)} Tagen`;
  return `In ${Math.round(before / 60)} Stunden`;
}

/** The day before a task is due, the reminder comes at this time (18:00, an hour before the evening push). */
export const TASK_REMIND_MINUTES = 18 * 60;

/** An overdue task is reminded in the same evening window for this many days after it was due, then it is left alone. */
export const TASK_LATE_REMIND_DAYS = 3;

export interface TaskReminder {
  taskId: string;
  /** The day the push opens (tomorrow for "due tomorrow", today for an overdue task). */
  day: string;
  /** The account that gets it; null for the whole family. */
  userId: string | null;
  message: Text;
  /** The same text in every language. */
  text: Localized;
}

/** "Seit gestern überfällig" / "Seit 2 Tagen überfällig". */
function lateText(days: number, lang: Lang = "de"): string {
  if (lang === "en") return days === 1 ? "Overdue since yesterday" : `Overdue for ${days} days`;
  return days === 1 ? "Seit gestern überfällig" : `Seit ${days} Tagen überfällig`;
}

/**
 * The reminders for tasks, in the evening window from 18:00 (with the catch-up time): the day before a task is due, and
 * on each of the first `TASK_LATE_REMIND_DAYS` days after it was due and is still open. A task for one person goes to
 * that person only, one for everybody (or for a child without an account) to the whole family. Done tasks are not
 * loaded. A person who is away that day is not reminded.
 */
export function taskReminders(data: FamilyData, clock: Clock): TaskReminder[] {
  if (clock.minutes < TASK_REMIND_MINUTES || clock.minutes >= TASK_REMIND_MINUTES + CATCH_UP_MINUTES) return [];
  const tomorrow = addDays(clock.date, 1);
  const due: TaskReminder[] = [];
  for (const task of data.tasks) {
    if (!task.id) continue;
    const userId = task.assigneeId ?? null;
    if (task.dueOn === tomorrow) {
      if (userId && isAway(data.absences ?? [], tomorrow, userId)) continue;
      const dueTime = task.dueTime ? hhmm(task.dueTime) : null;
      const text: Localized = (lang) => ({
        title: `📋 ${task.title}`,
        body: lang === "en"
          ? (dueTime ? `Due tomorrow at ${dueTime}` : "Due tomorrow")
          : (dueTime ? `Morgen um ${dueTime} Uhr fällig` : "Morgen fällig"),
      });
      due.push({ taskId: task.id, day: tomorrow, userId, message: text("de"), text });
      continue;
    }
    for (let late = 1; late <= TASK_LATE_REMIND_DAYS; late++) {
      if (task.dueOn !== addDays(clock.date, -late)) continue;
      if (userId && isAway(data.absences ?? [], clock.date, userId)) break;
      const text: Localized = (lang) => ({ title: `⚠️ ${task.title}`, body: lateText(late, lang) });
      due.push({ taskId: task.id, day: clock.date, userId, message: text("de"), text });
    }
  }
  return due;
}

export interface DropoffReminder {
  childId: string;
  /** Account that has to leave soon. */
  driverId: string;
  message: Text;
  /** The same text in every language. */
  text: Localized;
}

/**
 * The reminders "time to leave" for today's drop-offs: from `dropoffRemind` minutes (30 if not set) before the
 * drop-off until the drop-off itself (a missed tick is made up for). Only if somebody is entered (or the standing
 * driver counts) and that person is not away; not in the holidays.
 */
export function dropoffReminders(data: FamilyData, clock: Clock): DropoffReminder[] {
  const plan = planDay(data, clock.date);
  const due: DropoffReminder[] = [];
  for (const child of data.children) {
    const day = plan.children.find((entry) => entry.childId === child.id);
    if (!day?.dropoff || !day.dropoffDriverId) continue;
    const [hours, minutes] = day.dropoff.split(":").map(Number);
    const at = hours * 60 + minutes;
    const lead = child.dropoffRemind ?? 30;
    if (clock.minutes < at - lead || clock.minutes >= at) continue;
    const text: Localized = (lang) =>
      lang === "en"
        ? { title: "🏫 Time to leave", body: `Drop-off ${child.name} at ${day.dropoff}. You're doing the drop-off today.` }
        : {
          title: "🏫 Zeit zum Losfahren",
          body: `Wegbringen ${nameOfLabel(day.label)} um ${day.dropoff}. Du bringst heute weg.`,
        };
    due.push({ childId: child.id, driverId: day.dropoffDriverId, message: text("de"), text });
  }
  return due;
}

/** The digest_log slot of the drop-off reminder of a child. */
export function dropoffSlot(childId: string): LogSlot {
  return `dropoff:${childId}`;
}

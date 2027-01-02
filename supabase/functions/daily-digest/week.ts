// The look at the coming week, sent on Sunday at 19:00 in place of "tomorrow". Pure functions, like digest.ts.
import { type Absence, addDays, type DayPlan, type FamilyData, formatEuro, isoWeekday, planDay } from "./digest.ts";
import type { Lang } from "./lang.ts";

const DAY_NAMES = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"];
const DAY_NAMES_EN = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
const WEEK_TITLES_EN = ["📅 The week at a glance", "🗓️ What's on this week", "🌆 Good evening! A look at the week"];
const WEEK_TITLES = ["📅 Die Woche im Überblick", "🗓️ Das steht diese Woche an", "🌆 Guten Abend! Ein Blick auf die Woche"];

/** The seven days after `today` (so Monday to Sunday when `today` is a Sunday). */
export function weekAhead(data: FamilyData, today: string): DayPlan[] {
  return Array.from({ length: 7 }, (_, index) => planDay(data, addDays(today, index + 1)));
}

function count(number: number, one: string, many: string): string {
  return number === 1 ? `1 ${one}` : `${number} ${many}`;
}

export function dayName(plan: DayPlan, lang: Lang = "de"): string {
  return (lang === "en" ? DAY_NAMES_EN : DAY_NAMES)[isoWeekday(plan.date) - 1];
}

/** The parts of one day's line, or an empty list if there is nothing on it. */
function dayParts(plan: DayPlan, lang: Lang = "de"): string[] {
  const en = lang === "en";
  const parts: string[] = [];
  if (plan.holiday) parts.push(`${en ? "Holiday" : "Ferien"}: ${plan.holiday}`);
  for (const child of plan.children) {
    if (child.pickup) parts.push(`🚗 ${child.pickup} (${child.pickupDriver ?? (en ? "nobody" : "niemand")})`);
  }
  if (plan.items.length > 0) {
    parts.push(en ? count(plan.items.length, "appointment", "appointments") : count(plan.items.length, "Termin", "Termine"));
  }
  if (plan.tasksDue.length > 0) {
    parts.push(en ? count(plan.tasksDue.length, "task", "tasks") : count(plan.tasksDue.length, "Aufgabe", "Aufgaben"));
  }
  if (plan.cashCents > 0) parts.push(`💶 ${formatEuro(plan.cashCents, lang)}`);
  return parts;
}

/** "Mo–Mi" or "Mo": the days of the week in which the absence lasts, nothing if it does not touch the week. */
function awayRange(plans: DayPlan[], absence: Absence, lang: Lang = "de"): string | null {
  const days = plans.filter((plan) => absence.startsOn <= plan.date && plan.date <= absence.endsOn);
  if (days.length === 0) return null;
  const first = dayName(days[0], lang);
  const last = dayName(days[days.length - 1], lang);
  return first === last ? first : `${first}–${last}`;
}

/** One line per absence that touches the week: who is away on which days. */
export function awayLines(plans: DayPlan[], absences: Absence[], lang: Lang = "de"): string[] {
  const en = lang === "en";
  const lines: string[] = [];
  for (const absence of absences) {
    const range = awayRange(plans, absence, lang);
    if (!range) continue;
    const everybody = en ? "Family" : "Familie";
    const somebody = en ? "Someone" : "Jemand";
    const who = absence.people.length === 0 ? everybody : (absence.names ?? []).filter(Boolean).join(", ") || somebody;
    lines.push(en ? `✈️ ${who} away: ${range}` : `✈️ ${who} weg: ${range}`);
  }
  return lines;
}

/** The push: one line per day that has something on it, open pickups first, the quiet days at the end. */
export function buildWeekDigest(
  plans: DayPlan[],
  random: () => number = Math.random,
  absences: Absence[] = [],
  weather: string | null = null,
  occasionLines: string[] = [],
  councilLines: string[] = [],
  lang: Lang = "de",
): { title: string; body: string; badge?: number } {
  const en = lang === "en";
  const titles = en ? WEEK_TITLES_EN : WEEK_TITLES;
  const title = titles[Math.floor(random() * titles.length) % titles.length];
  const name = (plan: DayPlan) => dayName(plan, lang);
  const open = plans.filter((plan) => plan.children.some((child) => child.pickup && !child.pickupDriver));
  const lines: string[] = [];
  if (open.length > 0) {
    lines.push(`${en ? "🚗 Nobody entered yet" : "🚗 Noch niemand eingetragen"}: ${open.map(name).join(", ")}`);
  }
  const clashing = plans.filter((plan) => plan.children.some((child) => child.clash));
  if (clashing.length > 0) {
    lines.push(`${en ? "⚠️ Pickup clashes with an appointment" : "⚠️ Abholung kollidiert mit einem Termin"}: ${clashing.map(name).join(", ")}`);
  }
  lines.push(...awayLines(plans, absences, lang));
  lines.push(...occasionLines);
  if (weather) lines.push(weather);
  const quiet: string[] = [];
  for (const plan of plans) {
    const parts = dayParts(plan, lang);
    if (parts.length === 0) quiet.push(name(plan));
    else lines.push(`${name(plan)}: ${parts.join(" · ")}`);
  }
  if (quiet.length > 0 && quiet.length < plans.length) lines.push(`${en ? "Free" : "Frei"}: ${quiet.join(", ")}`);
  const overdue = plans[0]?.overdue ?? 0;
  // The family council line says it already.
  if (overdue > 0 && !councilLines.some((line) => line.includes(en ? "overdue" : "überfällig"))) {
    lines.push(en ? count(overdue, "task overdue", "tasks overdue") : count(overdue, "Aufgabe überfällig", "Aufgaben überfällig"));
  }
  if (lines.length === (weather ? 1 : 0)) {
    lines.push(en ? "The week is still empty. Have a good start!" : "Die Woche ist noch leer. Einen guten Start!");
  }
  lines.push(...councilLines);
  return { title, body: lines.join("\n"), ...(open.length > 0 ? { badge: 1 } : {}) };
}

// The look at the coming week, sent on Sunday at 19:00 in place of "tomorrow". Pure functions, like digest.ts.
import { type Absence, addDays, type DayPlan, type FamilyData, formatEuro, isoWeekday, planDay } from "./digest.ts";

const DAY_NAMES = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"];
const WEEK_TITLES = ["📅 Die Woche im Überblick", "🗓️ Das steht diese Woche an", "🌆 Guten Abend! Ein Blick auf die Woche"];

/** The seven days after `today` (so Monday to Sunday when `today` is a Sunday). */
export function weekAhead(data: FamilyData, today: string): DayPlan[] {
  return Array.from({ length: 7 }, (_, index) => planDay(data, addDays(today, index + 1)));
}

function count(number: number, one: string, many: string): string {
  return number === 1 ? `1 ${one}` : `${number} ${many}`;
}

export function dayName(plan: DayPlan): string {
  return DAY_NAMES[isoWeekday(plan.date) - 1];
}

/** The parts of one day's line, or an empty list if there is nothing on it. */
function dayParts(plan: DayPlan): string[] {
  const parts: string[] = [];
  if (plan.holiday) parts.push(`Ferien: ${plan.holiday}`);
  for (const child of plan.children) {
    if (child.pickup) parts.push(`🚗 ${child.pickup} (${child.pickupDriver ?? "niemand"})`);
  }
  if (plan.items.length > 0) parts.push(count(plan.items.length, "Termin", "Termine"));
  if (plan.tasksDue.length > 0) parts.push(count(plan.tasksDue.length, "Aufgabe", "Aufgaben"));
  if (plan.cashCents > 0) parts.push(`💶 ${formatEuro(plan.cashCents)}`);
  return parts;
}

/** "Mo–Mi" or "Mo": the days of the week in which the absence lasts, nothing if it does not touch the week. */
function awayRange(plans: DayPlan[], absence: Absence): string | null {
  const days = plans.filter((plan) => absence.startsOn <= plan.date && plan.date <= absence.endsOn);
  if (days.length === 0) return null;
  const first = dayName(days[0]);
  const last = dayName(days[days.length - 1]);
  return first === last ? first : `${first}–${last}`;
}

/** One line per absence that touches the week: who is away on which days. */
export function awayLines(plans: DayPlan[], absences: Absence[]): string[] {
  const lines: string[] = [];
  for (const absence of absences) {
    const range = awayRange(plans, absence);
    if (!range) continue;
    const who = absence.people.length === 0 ? "Familie" : (absence.names ?? []).filter(Boolean).join(", ") || "Jemand";
    lines.push(`✈️ ${who} weg: ${range}`);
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
): { title: string; body: string; badge?: number } {
  const title = WEEK_TITLES[Math.floor(random() * WEEK_TITLES.length) % WEEK_TITLES.length];
  const open = plans.filter((plan) => plan.children.some((child) => child.pickup && !child.pickupDriver));
  const lines: string[] = [];
  if (open.length > 0) lines.push(`🚗 Noch niemand eingetragen: ${open.map(dayName).join(", ")}`);
  const clashing = plans.filter((plan) => plan.children.some((child) => child.clash));
  if (clashing.length > 0) lines.push(`⚠️ Abholung kollidiert mit einem Termin: ${clashing.map(dayName).join(", ")}`);
  lines.push(...awayLines(plans, absences));
  lines.push(...occasionLines);
  if (weather) lines.push(weather);
  const quiet: string[] = [];
  for (const plan of plans) {
    const parts = dayParts(plan);
    if (parts.length === 0) quiet.push(dayName(plan));
    else lines.push(`${dayName(plan)}: ${parts.join(" · ")}`);
  }
  if (quiet.length > 0 && quiet.length < plans.length) lines.push(`Frei: ${quiet.join(", ")}`);
  const overdue = plans[0]?.overdue ?? 0;
  // The family council line says it already.
  if (overdue > 0 && !councilLines.some((line) => line.includes("überfällig"))) {
    lines.push(count(overdue, "Aufgabe überfällig", "Aufgaben überfällig"));
  }
  if (lines.length === (weather ? 1 : 0)) lines.push("Die Woche ist noch leer. Einen guten Start!");
  lines.push(...councilLines);
  return { title, body: lines.join("\n"), ...(open.length > 0 ? { badge: 1 } : {}) };
}

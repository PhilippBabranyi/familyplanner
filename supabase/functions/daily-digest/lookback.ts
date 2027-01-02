// The Sunday push also holds a look back at the week that is over (51) and the family council line (55):
// what waits for a decision. Plain logic without database or network, so that it can be tested.

import { addDays, type FamilyData, planDay } from "./digest.ts";
import type { Lang } from "./lang.ts";
import type { Month } from "./recap.ts";

/** What got done in the week that ends today. Counts only: nobody is named and nobody is compared. */
export interface WeekLookback {
  tasksDone: number;
  pickups: number;
  dropoffs: number;
}

/** The seven days up to and including `today`, in the form the recap query takes. */
export function lookbackRange(today: string): Month {
  return { start: addDays(today, -6), end: addDays(today, 1), name: "Woche", nameEn: "Week" };
}

/** How many pickups and drop-offs somebody was entered for in the seven days up to `today`. */
export function weekBehind(data: FamilyData, today: string): { pickups: number; dropoffs: number } {
  let pickups = 0;
  let dropoffs = 0;
  for (let back = 6; back >= 0; back--) {
    const plan = planDay(data, addDays(today, -back));
    for (const child of plan.children) {
      if (child.pickup && child.pickupDriver) pickups++;
      if (child.dropoff && child.dropoffDriver) dropoffs++;
    }
  }
  return { pickups, dropoffs };
}

function times(number: number, what: string): string {
  return `${number}× ${what}`;
}

/** A calm thank you, or null if there is nothing to look back on (then no line at all). */
export function lookbackLine(week: WeekLookback, lang: Lang = "de"): string | null {
  if (lang === "en") {
    const en: string[] = [];
    if (week.tasksDone > 0) en.push(week.tasksDone === 1 ? "1 task done" : `${week.tasksDone} tasks done`);
    if (week.pickups > 0) en.push(times(week.pickups, "picked up"));
    if (week.dropoffs > 0) en.push(times(week.dropoffs, "dropped off"));
    return en.length === 0 ? null : `🌼 This week: ${en.join(", ")}. Thank you all!`;
  }
  const parts: string[] = [];
  if (week.tasksDone > 0) parts.push(week.tasksDone === 1 ? "1 Aufgabe erledigt" : `${week.tasksDone} Aufgaben erledigt`);
  if (week.pickups > 0) parts.push(times(week.pickups, "abgeholt"));
  if (week.dropoffs > 0) parts.push(times(week.dropoffs, "weggebracht"));
  return parts.length === 0 ? null : `🌼 Diese Woche: ${parts.join(", ")}. Danke euch!`;
}

/** What waits for a decision, for ten minutes together; null if nothing waits. */
export function councilLine(suggestions: number, overdue: number, lang: Lang = "de"): string | null {
  if (lang === "en") {
    const en: string[] = [];
    if (suggestions > 0) en.push(suggestions === 1 ? "1 suggestion open" : `${suggestions} suggestions open`);
    if (overdue > 0) en.push(overdue === 1 ? "1 task overdue" : `${overdue} tasks overdue`);
    return en.length === 0 ? null : `🗒️ Family council: ${en.join(", ")}`;
  }
  const parts: string[] = [];
  if (suggestions > 0) parts.push(suggestions === 1 ? "1 Vorschlag offen" : `${suggestions} Vorschläge offen`);
  if (overdue > 0) parts.push(overdue === 1 ? "1 Aufgabe überfällig" : `${overdue} Aufgaben überfällig`);
  return parts.length === 0 ? null : `🗒️ Familienrat: ${parts.join(", ")}`;
}

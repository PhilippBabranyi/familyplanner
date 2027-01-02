// The monthly recap push: on the 1st at 9:00 the family hears how many tasks were finished last month.
// Plain logic without database or network, so that it can be tested.

import type { Lang } from "./lang.ts";
import type { PushMessage } from "./push.ts";

const MONTHS = [
  "Januar",
  "Februar",
  "März",
  "April",
  "Mai",
  "Juni",
  "Juli",
  "August",
  "September",
  "Oktober",
  "November",
  "Dezember",
];

const MONTHS_EN = [
  "January",
  "February",
  "March",
  "April",
  "May",
  "June",
  "July",
  "August",
  "September",
  "October",
  "November",
  "December",
];

/** Minutes after midnight at which the recap is due. */
export const RECAP_MINUTES = 9 * 60;

/** The recap is due on the 1st of a month. */
export function recapDay(date: string): boolean {
  return date.endsWith("-01");
}

export interface Month {
  /** First day of the month, `yyyy-MM-dd`. */
  start: string;
  /** First day of the following month, `yyyy-MM-dd`. */
  end: string;
  /** German name, e.g. "November". */
  name: string;
  /** English name, e.g. "November". */
  nameEn: string;
}

/** The month before the one that `date` (`yyyy-MM-dd`) is in. */
export function previousMonth(date: string): Month {
  const [year, month] = date.split("-").map(Number);
  const startYear = month === 1 ? year - 1 : year;
  const startMonth = month === 1 ? 12 : month - 1;
  const pad = (value: number) => String(value).padStart(2, "0");
  return {
    start: `${startYear}-${pad(startMonth)}-01`,
    end: `${year}-${pad(month)}-01`,
    name: MONTHS[startMonth - 1],
    nameEn: MONTHS_EN[startMonth - 1],
  };
}

/** A task that was finished in the month; the assignee is null if nobody was responsible. */
export interface FinishedTask {
  assignee: string | null;
}

/** The text for the month, or null if nothing was finished (then there is nothing to look back on). */
export function monthlyRecap(
  month: Month,
  finished: FinishedTask[],
  stillOpen: number,
  lang: Lang = "de",
): PushMessage | null {
  if (finished.length === 0) return null;
  const counts = new Map<string, number>();
  let unassigned = 0;
  for (const task of finished) {
    if (task.assignee === null) unassigned++;
    else counts.set(task.assignee, (counts.get(task.assignee) ?? 0) + 1);
  }
  const people = [...counts.entries()]
    .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0], lang))
    .map(([name, count]) => `${name} ${count}`);
  if (unassigned > 0) people.push(lang === "en" ? `unassigned ${unassigned}` : `ohne Zuständigen ${unassigned}`);
  if (lang === "en") {
    const total = finished.length === 1 ? "1 task" : `${finished.length} tasks`;
    const open = stillOpen === 0 ? "nothing left open" : `${stillOpen} still open`;
    return { title: `Recap ${month.nameEn}`, body: `${total} done (${people.join(", ")}), ${open}.` };
  }
  const total = finished.length === 1 ? "1 Aufgabe" : `${finished.length} Aufgaben`;
  const open = stillOpen === 0 ? "nichts mehr offen" : `${stillOpen} noch offen`;
  return {
    title: `Rückblick ${month.name}`,
    body: `${total} erledigt (${people.join(", ")}), ${open}.`,
  };
}

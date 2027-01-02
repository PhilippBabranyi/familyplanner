// Reminders for occasions that come back every year: birthdays, days of remembrance, anniversaries.
// Pure functions, no database and no network. All names in the tests are invented.

import { CATCH_UP_MINUTES, type Clock, type DayPlan } from "./digest.ts";
import type { Lang, Localized, Text } from "./lang.ts";
import { dayName } from "./week.ts";

export type OccasionKind = "birthday" | "deathday" | "anniversary" | "other";

export interface Occasion {
  id: string;
  name: string;
  kind: OccasionKind;
  month: number;
  day: number;
  /** Year of birth (or of the wedding, ...); only used to say "turns 40". */
  year: number | null;
  /** How many days before the reminder comes; 0 = only on the day itself. */
  remindDays: number;
  /** True if a gift task is wanted. Missing before the migration of step 2. */
  giftTask?: boolean;
  /** The year for which the gift task was made already. */
  giftTaskYear?: number | null;
}

/** The reminders come at 08:30 and are caught up for the catch-up time after that. */
export const OCCASION_REMIND_MINUTES = 8 * 60 + 30;

export interface OccasionReminder {
  occasionId: string;
  /** The day of the occasion itself (`yyyy-MM-dd`): the push opens that day. */
  date: string;
  /** The accounts that get it; null for everybody who has not switched the reminders off. */
  userIds: string[] | null;
  message: Text;
  /** The same text in every language. */
  text: Localized;
}

/** How many days before each person wants the reminder (`userId` to days). Missing: as the occasion says. */
export type OccasionDays = Record<string, number>;

function isLeap(year: number): boolean {
  return year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
}

/** The day of an occasion in a year. The 29th of February is celebrated on the 28th in years without one. */
export function dateIn(year: number, occasion: Occasion): string {
  const day = occasion.month === 2 && occasion.day === 29 && !isLeap(year) ? 28 : occasion.day;
  return `${year}-${String(occasion.month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

/** Whole days from one `yyyy-MM-dd` date to another. */
export function daysBetween(from: string, to: string): number {
  const [fy, fm, fd] = from.split("-").map(Number);
  const [ty, tm, td] = to.split("-").map(Number);
  return Math.round((Date.UTC(ty, tm - 1, td) - Date.UTC(fy, fm - 1, fd)) / 86400000);
}

/** The next time the occasion happens, today included. */
export function nextDate(occasion: Occasion, today: string): string {
  const year = Number(today.slice(0, 4));
  const thisYear = dateIn(year, occasion);
  return thisYear >= today ? thisYear : dateIn(year + 1, occasion);
}

const SYMBOL: Record<OccasionKind, string> = { birthday: "🎂", deathday: "🕯️", anniversary: "💐", other: "📅" };

function age(occasion: Occasion, date: string): number | null {
  if (occasion.year === null) return null;
  const years = Number(date.slice(0, 4)) - occasion.year;
  return years > 0 ? years : null;
}

function inDays(days: number, lang: Lang): string {
  if (lang === "en") return days === 1 ? "Tomorrow" : `In ${days} days`;
  if (days === 1) return "Morgen";
  return `In ${days} Tagen`;
}

/** The text of one reminder. Days of remembrance are worded quietly. */
export function occasionMessage(occasion: Occasion, date: string, days: number, lang: Lang = "de"): Text {
  const symbol = SYMBOL[occasion.kind];
  const years = age(occasion, date);
  const en = lang === "en";
  const when = days === 0 ? (en ? "Today" : "Heute") : inDays(days, lang);
  const title = `${symbol} ${occasion.name}`;
  switch (occasion.kind) {
    case "birthday":
      if (en) return { title, body: years ? `${when} is a birthday, ${years} years` : `${when} is a birthday` };
      return { title, body: years ? `${when} Geburtstag, ${years} Jahre` : `${when} Geburtstag` };
    case "deathday":
      if (en) return { title, body: days === 0 ? "Today we think of you" : `${when} is the anniversary of the death` };
      return { title, body: days === 0 ? "Heute denken wir an dich" : `${when} jährt sich der Todestag` };
    case "anniversary":
      if (en) return { title, body: years ? `${when} is an anniversary, ${years} years` : `${when} is an anniversary` };
      return { title, body: years ? `${when} Jahrestag, ${years} Jahre` : `${when} Jahrestag` };
    default:
      return { title, body: when };
  }
}

/**
 * The reminders that are due now: on the day itself (for everybody) and before it. Without `people` the days before
 * are the ones of the occasion, for everybody. With `people` (the accounts with their own wish in `days`) every
 * person is reminded the number of days before that they chose, or else the occasion's number; a day on which
 * nobody wants a reminder sends nothing. They come from 08:30 for the catch-up time.
 */
export function occasionReminders(
  occasions: Occasion[],
  clock: Clock,
  people?: string[],
  days: OccasionDays = {},
): OccasionReminder[] {
  if (clock.minutes < OCCASION_REMIND_MINUTES || clock.minutes >= OCCASION_REMIND_MINUTES + CATCH_UP_MINUTES) return [];
  const due: OccasionReminder[] = [];
  for (const occasion of occasions) {
    const date = nextDate(occasion, clock.date);
    const away = daysBetween(clock.date, date);
    let userIds: string[] | null = null;
    if (away !== 0) {
      if (!people) {
        if (away !== occasion.remindDays) continue;
      } else {
        userIds = people.filter((userId) => (days[userId] ?? occasion.remindDays) === away);
        if (userIds.length === 0) continue;
      }
    }
    due.push({
      occasionId: occasion.id,
      date,
      userIds,
      message: occasionMessage(occasion, date, away),
      text: (lang) => occasionMessage(occasion, date, away, lang),
    });
  }
  return due;
}

/** A gift task is made at the latest this many days before the occasion, so that there is time to get something. */
export const GIFT_LEAD_DAYS = 7;

export interface GiftTask {
  occasionId: string;
  /** The year of the occasion that this task is for. */
  year: number;
  title: string;
  /** The day of the occasion. */
  dueOn: string;
}

/**
 * The gift tasks to make now: for occasions that want one (not for days of remembrance), once per year, from
 * `GIFT_LEAD_DAYS` days before (or from the reminder, if that is earlier) up to the day itself. Same time window as
 * the reminders.
 */
export function giftTasks(occasions: Occasion[], clock: Clock, lang: Lang = "de"): GiftTask[] {
  const due: GiftTask[] = [];
  for (const occasion of occasions) {
    if (!occasion.giftTask || occasion.kind === "deathday") continue;
    const date = nextDate(occasion, clock.date);
    const year = Number(date.slice(0, 4));
    if (occasion.giftTaskYear === year) continue;
    // On the first day of the lead time it waits for the morning. Any later (the switch was turned on late, or a run
    // was missed) it is made by the next run, whatever the time.
    const days = daysBetween(clock.date, date);
    const lead = Math.max(occasion.remindDays, GIFT_LEAD_DAYS);
    if (days > lead || (days === lead && clock.minutes < OCCASION_REMIND_MINUTES)) continue;
    due.push({ occasionId: occasion.id, year, title: `🎁 ${lang === "en" ? "Gift" : "Geschenk"}: ${occasion.name}`, dueOn: date });
  }
  return due;
}

/** One line for the Sunday outlook: the occasions of the coming week with their days, or nothing. */
export function weekOccasionLines(occasions: Occasion[], plans: DayPlan[], lang: Lang = "de"): string[] {
  const lines: string[] = [];
  for (const occasion of occasions) {
    const days = plans.filter((plan) => dateIn(Number(plan.date.slice(0, 4)), occasion) === plan.date);
    if (days.length === 0) continue;
    lines.push(`${SYMBOL[occasion.kind]} ${occasion.name}: ${days.map((plan) => dayName(plan, lang)).join(", ")}`);
  }
  return lines;
}

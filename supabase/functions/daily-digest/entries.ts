// "Something new was entered": who is told, and what the push says.
//
// The function reads the new tasks and calendar items from the change log (see index.ts). Everything here is
// plain logic without any database, so that it can be tested.

import type { Lang } from "./lang.ts";
import type { PushMessage } from "./push.ts";

/** A task or calendar item that someone has just entered, or an appointment that someone has just cancelled. */
export interface NewEntry {
  kind: "task" | "event" | "cancel";
  title: string;
  /** `yyyy-MM-dd` of the due day or the appointment, if there is one. */
  date: string | null;
  /** `HH:mm:ss` or `HH:mm`, if there is one. */
  time: string | null;
  /** The account the entry is for. Null: for everyone, or for a child (who has no phone). */
  assignee: string | null;
  /** The account that entered it. */
  author: string;
}

export interface Member {
  userId: string;
  name: string;
}

/** At most this many titles are listed in one push. */
const MAX_LINES = 4;

const MONTHS_EN = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

/** "3.12." or "3.12. um 09:30" (English: "Dec 3" or "Dec 3 at 09:30"); empty without a date. */
export function whenText(date: string | null, time: string | null, lang: Lang = "de"): string {
  if (!date) return "";
  const [, month, day] = date.split("-").map(Number);
  const dayText = lang === "en" ? `${MONTHS_EN[month - 1]} ${day}` : `${day}.${month}.`;
  if (!time) return dayText;
  return `${dayText} ${lang === "en" ? "at" : "um"} ${time.slice(0, 5)}`;
}

/** The words of these pushes, in both languages. */
const WORDS = {
  de: {
    someone: "Jemand",
    from: (name: string) => ` von ${name}`,
    by: (name: string) => ` von ${name}`,
    newTask: "🆕 Neue Aufgabe",
    newEvent: "🆕 Neuer Termin",
    cancelled: "🚫 Termin fällt aus",
    changes: (n: number) => `🔔 ${n} Änderungen`,
    newEntries: (n: number) => `🆕 ${n} neue Einträge`,
    more: (n: number) => `… und ${n} weitere`,
  },
  en: {
    someone: "Someone",
    from: (name: string) => ` from ${name}`,
    by: (name: string) => ` by ${name}`,
    newTask: "🆕 New task",
    newEvent: "🆕 New appointment",
    cancelled: "🚫 Appointment cancelled",
    changes: (n: number) => `🔔 ${n} changes`,
    newEntries: (n: number) => `🆕 ${n} new entries`,
    more: (n: number) => `… and ${n} more`,
  },
} as const;

function line(entry: NewEntry, lang: Lang): string {
  const when = whenText(entry.date, entry.time, lang);
  return when ? `${entry.title} (${when})` : entry.title;
}

/**
 * Who gets to know about an entry. A new entry goes to everybody except the one who entered it, whoever it is for,
 * so that the family always knows what was added. A cancelled appointment goes to the person it belongs to (or to
 * everybody if it belongs to nobody in particular), never to the one who cancelled it: they see it in their own bell.
 */
export function recipientsOf(entry: NewEntry, members: Member[]): Member[] {
  return members.filter((member) =>
    member.userId !== entry.author &&
    (entry.kind !== "cancel" || entry.assignee === null || member.userId === entry.assignee)
  );
}

/** The cancellation of one day of an appointment as an entry, or null if the appointment is not known any more. */
export function cancelEntry(
  cancellation: { on_date?: string | null },
  item: { title: string; assignee: string | null; at_time: string | null } | null,
  author: string,
): NewEntry | null {
  if (!item || !cancellation.on_date) return null;
  return {
    kind: "cancel", title: item.title, date: cancellation.on_date, time: item.at_time, assignee: item.assignee, author,
  };
}

/** One push per person, however many entries are new. */
export function entryPushes(
  entries: NewEntry[],
  members: Member[],
  lang: Lang = "de",
): { userId: string; message: PushMessage }[] {
  const words = WORDS[lang];
  const nameOf = (userId: string) => members.find((member) => member.userId === userId)?.name ?? words.someone;
  const result: { userId: string; message: PushMessage }[] = [];
  for (const member of members) {
    const mine = entries.filter((entry) => recipientsOf(entry, members).some((m) => m.userId === member.userId));
    if (mine.length === 0) continue;
    const authors = [...new Set(mine.map((entry) => nameOf(entry.author)))];
    const from = authors.length === 1 ? words.from(authors[0]) : "";
    if (mine.length === 1) {
      const [only] = mine;
      const title = only.kind === "cancel" ? words.cancelled : only.kind === "task" ? words.newTask : words.newEvent;
      result.push({
        userId: member.userId,
        message: {
          title: `${title}${only.kind === "cancel" ? words.by(authors[0]) : from}`,
          body: line(only, lang),
          ...(only.date ? { day: only.date } : {}),
        },
      });
      continue;
    }
    const lines = mine.slice(0, MAX_LINES).map((entry) => `• ${line(entry, lang)}`);
    if (mine.length > MAX_LINES) lines.push(words.more(mine.length - MAX_LINES));
    result.push({
      userId: member.userId,
      message: {
        title: mine.some((entry) => entry.kind === "cancel")
          ? `${words.changes(mine.length)}${from}`
          : `${words.newEntries(mine.length)}${from}`,
        body: lines.join("\n"),
      },
    });
  }
  return result;
}

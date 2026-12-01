// "Something new was entered": who is told, and what the push says.
//
// The function reads the new tasks and calendar items from the change log (see index.ts). Everything here is
// plain logic without any database, so that it can be tested.

import type { PushMessage } from "./push.ts";

/** A task or calendar item that someone has just entered. */
export interface NewEntry {
  kind: "task" | "event";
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

/** "3.12." or "3.12. um 09:30"; empty without a date. */
export function whenText(date: string | null, time: string | null): string {
  if (!date) return "";
  const [, month, day] = date.split("-").map(Number);
  const dayText = `${day}.${month}.`;
  return time ? `${dayText} um ${time.slice(0, 5)}` : dayText;
}

function line(entry: NewEntry): string {
  const when = whenText(entry.date, entry.time);
  return when ? `${entry.title} (${when})` : entry.title;
}

/** Who gets to know about an entry: the person it is for, or everybody except the one who entered it. */
export function recipientsOf(entry: NewEntry, members: Member[]): Member[] {
  return members.filter((member) =>
    member.userId !== entry.author && (entry.assignee === null || member.userId === entry.assignee)
  );
}

/** One push per person, however many entries are new. */
export function entryPushes(entries: NewEntry[], members: Member[]): { userId: string; message: PushMessage }[] {
  const nameOf = (userId: string) => members.find((member) => member.userId === userId)?.name ?? "Jemand";
  const result: { userId: string; message: PushMessage }[] = [];
  for (const member of members) {
    const mine = entries.filter((entry) => recipientsOf(entry, members).some((m) => m.userId === member.userId));
    if (mine.length === 0) continue;
    const authors = [...new Set(mine.map((entry) => nameOf(entry.author)))];
    const from = authors.length === 1 ? ` von ${authors[0]}` : "";
    if (mine.length === 1) {
      const [only] = mine;
      const what = only.kind === "task" ? "Aufgabe" : "Termin";
      result.push({
        userId: member.userId,
        message: {
          title: `🆕 Neue${only.kind === "task" ? "" : "r"} ${what}${from}`,
          body: line(only),
          ...(only.date ? { day: only.date } : {}),
        },
      });
      continue;
    }
    const lines = mine.slice(0, MAX_LINES).map((entry) => `• ${line(entry)}`);
    if (mine.length > MAX_LINES) lines.push(`… und ${mine.length - MAX_LINES} weitere`);
    result.push({
      userId: member.userId,
      message: { title: `🆕 ${mine.length} neue Einträge${from}`, body: lines.join("\n") },
    });
  }
  return result;
}

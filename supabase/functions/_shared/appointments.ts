// The appointments of the coming weeks. The analysis gets them, so that a mail or a text that calls something off
// or moves it can point at the existing appointment instead of proposing a new one. Only day, time and title are
// passed to the model: no notes, places, people or amounts.

export interface StoredItem {
  id: string;
  title: string;
  /** YYYY-MM-DD: the day of a single appointment, or the first day of a series. */
  startsOn: string;
  atTime: string;
  /** ISO weekdays (1 = Monday) of a series; empty for a single appointment. */
  weekdays: number[];
  repeatUntil: string | null;
  skipHolidays: boolean;
}

export interface Appointment {
  itemId: string;
  /** YYYY-MM-DD */
  date: string;
  /** HH:MM */
  time: string;
  title: string;
  series: boolean;
}

export const LOOKAHEAD_DAYS = 35;
/** Keeps the request small, the nearest appointments come first. */
export const MAX_APPOINTMENTS = 200;

function shift(day: string, days: number): string {
  const [year, month, date] = day.split("-").map(Number);
  return new Date(Date.UTC(year, month - 1, date + days)).toISOString().slice(0, 10);
}

export function isoWeekday(day: string): number {
  return new Date(`${day}T00:00:00Z`).getUTCDay() || 7;
}

/** Every day on which an appointment takes place from `today` on. Cancelled days are left out. */
export function upcomingAppointments(
  items: StoredItem[],
  holidays: { startsOn: string; endsOn: string }[],
  cancelled: { itemId: string; onDate: string }[],
  today: string,
): Appointment[] {
  const off = new Set(cancelled.map((c) => `${c.itemId}|${c.onDate}`));
  const result: Appointment[] = [];
  for (let offset = 0; offset <= LOOKAHEAD_DAYS && result.length < MAX_APPOINTMENTS; offset++) {
    const date = shift(today, offset);
    const weekday = isoWeekday(date);
    const holiday = holidays.some((h) => h.startsOn <= date && date <= h.endsOn);
    const ofDay: Appointment[] = [];
    for (const item of items) {
      const series = item.weekdays.length > 0;
      const takesPlace = series
        ? item.weekdays.includes(weekday) && item.startsOn <= date &&
          (!item.repeatUntil || date <= item.repeatUntil) && !(item.skipHolidays && holiday)
        : item.startsOn === date;
      if (!takesPlace || off.has(`${item.id}|${date}`)) continue;
      ofDay.push({ itemId: item.id, date, time: item.atTime.slice(0, 5), title: item.title, series });
    }
    result.push(...ofDay.sort((a, b) => a.time.localeCompare(b.time)));
  }
  return result.slice(0, MAX_APPOINTMENTS);
}

/** The part of the Supabase client that is needed here. */
// deno-lint-ignore no-explicit-any
type Client = { from(table: string): any };

/**
 * The appointments of one family. This is an extra: if it cannot be read, the analysis runs without it and
 * proposes new entries as before.
 */
export async function loadAppointments(client: Client, familyId: string, today: string): Promise<Appointment[]> {
  try {
    const [items, holidays, cancellations] = await Promise.all([
      client.from("calendar_items").select("id,title,starts_on,at_time,weekdays,repeat_until,skip_holidays")
        .eq("family_id", familyId),
      client.from("holidays").select("starts_on,ends_on").eq("family_id", familyId),
      client.from("calendar_cancellations").select("item_id,on_date").eq("family_id", familyId),
    ]);
    for (const result of [items, holidays, cancellations]) {
      if (result.error) throw new Error(result.error.message);
    }
    // deno-lint-ignore no-explicit-any
    const rows = (list: any) => (list.data ?? []) as Record<string, any>[];
    return upcomingAppointments(
      rows(items).map((row) => ({
        id: row.id,
        title: row.title,
        startsOn: row.starts_on,
        atTime: row.at_time,
        weekdays: row.weekdays ?? [],
        repeatUntil: row.repeat_until ?? null,
        skipHolidays: Boolean(row.skip_holidays),
      })),
      rows(holidays).map((row) => ({ startsOn: row.starts_on, endsOn: row.ends_on })),
      rows(cancellations).map((row) => ({ itemId: row.item_id, onDate: row.on_date })),
      today,
    );
  } catch (error) {
    console.error("appointments not loaded", error instanceof Error ? error.message : "unknown error");
    return [];
  }
}

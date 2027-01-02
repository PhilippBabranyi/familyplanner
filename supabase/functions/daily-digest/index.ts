// Edge Function `daily-digest`.
//
// Sends the family a push with the day: in the morning (7:00 on weekdays, 8:30 at the weekend) what is on today,
// in the evening (19:00) what is on tomorrow (on Sunday: the whole coming week). A timer in the database (pg_cron) calls this function every few
// minutes; the function decides itself whether a slot is due and sends each slot at most once per day.
//
// Deploy with "Verify JWT" switched OFF. The caller proves itself with the header `x-digest-secret`, which must
// match the Supabase secret DIGEST_SECRET. The push uses the same secrets as `mail-intake`
// (APNS_KEY_P8, APNS_KEY_ID, APNS_TEAM_ID). Nothing secret is stored in this file.

import {
  addDays,
  auditCutoff,
  berlinClock,
  buildDigest,
  CATCH_UP_MINUTES,
  type ChildData,
  type Clock,
  cleanupDue,
  dueSlots,
  eventReminders,
  type FamilyData,
  leaveNudge,
  type LogSlot,
  dropoffReminders,
  dropoffSlot,
  pickupReminders,
  pickupSlot,
  planDay,
  type PushKind,
  type Slot,
  suggestionCutoff,
  taskReminders,
  targetDate,
} from "./digest.ts";
import { cancelEntry, entryPushes, type Member, type NewEntry } from "./entries.ts";
import { familyLanguage } from "../_shared/lang.ts";
import { groupByLanguage, type Lang, parseLang, type Text } from "./lang.ts";
import {
  giftTasks,
  type Occasion,
  type OccasionDays,
  type OccasionKind,
  occasionReminders,
  weekOccasionLines,
} from "./occasions.ts";
import { councilLine, lookbackLine, lookbackRange, weekBehind } from "./lookback.ts";
import { type FinishedTask, type Month, monthlyRecap, previousMonth, RECAP_MINUTES, recapDay } from "./recap.ts";
import { buildWeekDigest, dayName, weekAhead } from "./week.ts";
import { type ApnsConfig, createApnsSender, type PushMessage, type PushSender } from "./push.ts";
import {
  addRain,
  fetchWeather,
  homeWeather,
  type Place,
  placeNamed,
  type WeatherLookup,
  weatherLine,
  weekWeatherLine,
} from "./weather.ts";

/** Everything the handler needs from the database. Replaced by a fake in the tests. */
export interface Store {
  loadFamilyIds(): Promise<string[]>;
  loadFamilyData(familyId: string): Promise<FamilyData>;
  /** The named places of the family ("Zuhause", "Schule") for the weather. Without the migration: none. */
  loadPlaces(familyId: string): Promise<Place[]>;
  /** The occasions that come back every year. An extra: missing in older fakes and before its migration. */
  loadOccasions?(familyId: string): Promise<Occasion[]>;
  /** What each person chose for "days before" (`userId` to days). Missing before the migration of step 2. */
  loadOccasionDays?(familyId: string): Promise<OccasionDays>;
  /** Notes the year of a gift task; false if it was noted already (then nobody makes the task twice). */
  claimGiftTask?(occasionId: string, year: number): Promise<boolean>;
  /** Takes the note back after the task could not be made. */
  releaseGiftTask?(occasionId: string): Promise<void>;
  addTask?(familyId: string, title: string, dueOn: string): Promise<void>;
  /** True if this call reserved the slot; false if it was already sent (or reserved) for that day. */
  claimSlot(familyId: string, day: string, slot: LogSlot): Promise<boolean>;
  /** Gives a reservation back after a failure, so that the next call can try again. */
  releaseSlot(familyId: string, day: string, slot: LogSlot): Promise<void>;
  /** The push addresses of the family (without those of `exceptUsers`), or only those of one account. */
  loadDeviceTokens(familyId: string, userId?: string, exceptUsers?: string[]): Promise<string[]>;
  /** The accounts that switched this kind of push off for themselves. */
  loadPushOptOuts(familyId: string, kind: PushKind): Promise<string[]>;
  /**
   * The language of the phones behind these push addresses (tokens that are not known count as German). An extra:
   * missing in older fakes, and empty as long as the SQL for the language has not been run.
   */
  loadDeviceLanguages?(tokens: string[]): Promise<Record<string, Lang>>;
  deleteDeviceTokens(tokens: string[]): Promise<void>;
  /** Deletes mail suggestions created before `before` (an ISO time) and returns how many. */
  deleteOldSuggestions(before: string): Promise<number>;
  /** Deletes change-log rows changed before `before` (an ISO time) and returns how many. */
  pruneAuditLog(before: string): Promise<number>;
  /**
   * The tasks and calendar items that people entered since the last run, with the change log row up to which
   * they were read. The cursor is null if there is nothing new. The first run only notes where the log ends.
   */
  loadNewEntries(familyId: string, now: Date): Promise<{ entries: NewEntry[]; cursor: number | null }>;
  /** Remembers that the change log has been handled up to this row. */
  saveEntryCursor(familyId: string, cursor: number): Promise<void>;
  /** The people with an account in the family. */
  loadMembers(familyId: string): Promise<Member[]>;
  /** The tasks finished in a month and how many tasks are open now, for the monthly recap. */
  loadRecapData(familyId: string, month: Month): Promise<{ finished: FinishedTask[]; open: number }>;
  /** How many mail suggestions are waiting in the bell. An extra: missing in older fakes. */
  countSuggestions?(familyId: string): Promise<number>;
  /** Notes that a run finished, for the diagnosis page: how many pushes went out and the first error, if any. */
  recordRun(sent: number, error: string | null): Promise<void>;
}

/** Gives up on a call that does not answer, so that one stuck query cannot block the whole run. */
export function withTimeout<T>(work: Promise<T>, ms: number, label: string): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const limit = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error(`${label} timed out after ${ms} ms`)), ms);
  });
  return Promise.race([work, limit]).finally(() => clearTimeout(timer));
}

/** The same store, but every call has a time limit. */
export function withTimeouts(store: Store, ms: number): Store {
  const limited = {} as Store;
  for (const name of Object.keys(store) as (keyof Store)[]) {
    // deno-lint-ignore no-explicit-any
    (limited as any)[name] = (...args: unknown[]) =>
      // deno-lint-ignore no-explicit-any
      withTimeout((store[name] as any)(...args), ms, name);
  }
  return limited;
}

function describe(error: unknown): string {
  return (error instanceof Error ? error.message : "unknown error").slice(0, 300);
}

export interface Dependencies {
  store: Store;
  push: PushSender;
  now: () => Date;
  secret: string | undefined;
  random?: () => number;
  /** The weather of a day at a place. Missing: the pushes have no weather line. */
  weather?: WeatherLookup;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

/** Compares without stopping at the first difference. */
function sameSecret(given: string, expected: string): boolean {
  const a = new TextEncoder().encode(given);
  const b = new TextEncoder().encode(expected);
  let diff = a.length ^ b.length;
  for (let i = 0; i < Math.max(a.length, b.length); i++) diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  return diff === 0;
}

/** The push addresses for one kind of push: people who switched it off are left out. */
async function tokensFor(deps: Dependencies, familyId: string, kind: PushKind, userId?: string): Promise<string[]> {
  const off = await deps.store.loadPushOptOuts(familyId, kind);
  if (userId) return off.includes(userId) ? [] : await deps.store.loadDeviceTokens(familyId, userId);
  return await deps.store.loadDeviceTokens(familyId, undefined, off);
}

/** The push addresses of one person or of everybody, split by the language of the phone. */
async function tokensByLanguage(
  deps: Dependencies,
  familyId: string,
  kind: PushKind,
  userId?: string,
): Promise<Map<Lang, string[]>> {
  const tokens = await tokensFor(deps, familyId, kind, userId);
  const languages = tokens.length > 0 ? await deps.store.loadDeviceLanguages?.(tokens).catch(() => ({})) ?? {} : {};
  return groupByLanguage(tokens, languages);
}

/**
 * Sends a push to these push addresses, each phone in its own language (`build` makes the text for one language).
 * Addresses that Apple no longer accepts are deleted. Returns true if there was somebody to send to.
 */
async function pushLocalized(
  deps: Dependencies,
  tokens: string[],
  build: (lang: Lang) => PushMessage,
): Promise<boolean> {
  if (tokens.length === 0) return false;
  const languages = await deps.store.loadDeviceLanguages?.(tokens).catch(() => ({})) ?? {};
  for (const [lang, group] of groupByLanguage(tokens, languages)) {
    const { invalid } = await deps.push(group, build(lang));
    if (invalid.length > 0) await deps.store.deleteDeviceTokens(invalid);
  }
  return true;
}

async function sendSlot(familyId: string, clock: Clock, slot: Slot, deps: Dependencies): Promise<boolean> {
  // The reservation comes first: two overlapping calls must not both send.
  if (!(await deps.store.claimSlot(familyId, clock.date, slot))) return false;
  try {
    const data = await deps.store.loadFamilyData(familyId);
    // On Sunday evening the push looks at the whole week; tapping it opens Monday.
    const week = slot === "evening" && clock.weekday === 7;
    const day = targetDate(slot, clock.date);
    // Everything that needs the network or the database is fetched once; the wording is made per language.
    let content: (lang: Lang) => { title: string; body: string; badge?: number };
    if (week) {
      const plans = weekAhead(data, clock.date);
      const places = await deps.store.loadPlaces(familyId).catch(() => []);
      const home = placeNamed(places, "Zuhause");
      const forecast = home && deps.weather
        ? await Promise.all(plans.map(async (plan) => ({
          plan,
          weather: await deps.weather!(home.search, plan.date).catch(() => null),
        })))
        : [];
      const occasions = await deps.store.loadOccasions?.(familyId).catch(() => []) ?? [];
      const council = await weekCouncilLines(familyId, clock.date, data, plans[0]?.overdue ?? 0, deps);
      // One random title per run, the same position in every language.
      const roll = (deps.random ?? Math.random)();
      content = (lang) =>
        buildWeekDigest(
          plans, () => roll, data.absences ?? [],
          weekWeatherLine(forecast.map((entry) => ({ name: dayName(entry.plan, lang), weather: entry.weather })), lang),
          weekOccasionLines(occasions, plans, lang), council(lang), lang,
        );
    } else {
      const places = await deps.store.loadPlaces(familyId).catch(() => []);
      const plan = await addRain(planDay(data, day), places, deps.weather);
      const weather = await homeWeather(places, deps.weather, day);
      const roll = (deps.random ?? Math.random)();
      content = (lang) => buildDigest(slot, plan, () => roll, weatherLine(weather, lang), lang);
    }
    const tokens = await tokensFor(deps, familyId, slot);
    await pushLocalized(deps, tokens, (lang) => ({ ...content(lang), day }));
    return true;
  } catch (error) {
    await deps.store.releaseSlot(familyId, clock.date, slot);
    throw error;
  }
}

/**
 * The two extra lines of the Sunday push: the family council (what waits for a decision) and the look back at the
 * week that is over. An extra: if anything fails, the push goes out without it.
 */
async function weekCouncilLines(
  familyId: string,
  today: string,
  data: FamilyData,
  overdue: number,
  deps: Dependencies,
): Promise<(lang: Lang) => string[]> {
  try {
    const suggestions = await deps.store.countSuggestions?.(familyId).catch(() => 0) ?? 0;
    const done = await deps.store.loadRecapData(familyId, lookbackRange(today)).then((r) => r.finished.length)
      .catch(() => 0);
    const behind = weekBehind(data, today);
    return (lang) =>
      [councilLine(suggestions, overdue, lang), lookbackLine({ tasksDone: done, ...behind }, lang)]
        .filter((line): line is string => line !== null);
  } catch {
    return () => [];
  }
}

/** Sends "time to leave" to the person who picks up, once per child and day. Returns how many were sent. */
async function sendPickupReminders(familyId: string, clock: Clock, deps: Dependencies): Promise<number> {
  const data = await deps.store.loadFamilyData(familyId);
  let sent = 0;
  for (const reminder of pickupReminders(data, clock)) {
    const slot = pickupSlot(reminder.childId);
    if (!(await deps.store.claimSlot(familyId, clock.date, slot))) continue;
    try {
      const tokens = await tokensFor(deps, familyId, "pickup", reminder.driverId);
      await pushLocalized(deps, tokens, (lang) => ({ ...reminder.text(lang), day: clock.date }));
      sent++;
    } catch (error) {
      await deps.store.releaseSlot(familyId, clock.date, slot);
      throw error;
    }
  }
  return sent;
}

/** Sends "time to leave" for the drop-off, once per child and day. Returns how many were sent. */
async function sendDropoffReminders(familyId: string, clock: Clock, deps: Dependencies): Promise<number> {
  const data = await deps.store.loadFamilyData(familyId);
  let sent = 0;
  for (const reminder of dropoffReminders(data, clock)) {
    const slot = dropoffSlot(reminder.childId);
    if (!(await deps.store.claimSlot(familyId, clock.date, slot))) continue;
    try {
      const tokens = await tokensFor(deps, familyId, "pickup", reminder.driverId);
      await pushLocalized(deps, tokens, (lang) => ({ ...reminder.text(lang), day: clock.date }));
      sent++;
    } catch (error) {
      await deps.store.releaseSlot(familyId, clock.date, slot);
      throw error;
    }
  }
  return sent;
}

/**
 * Sends the reminder an hour before an appointment, once per appointment and day: to the person it is for, or to the
 * whole family if it is for everybody. Returns how many were sent.
 */
async function sendEventReminders(familyId: string, clock: Clock, deps: Dependencies): Promise<number> {
  const data = await deps.store.loadFamilyData(familyId);
  let sent = 0;
  for (const reminder of eventReminders(data, clock)) {
    const slot: LogSlot = `event:${reminder.itemId}`;
    if (!(await deps.store.claimSlot(familyId, clock.date, slot))) continue;
    try {
      const tokens = await tokensFor(deps, familyId, "events", reminder.userId ?? undefined);
      await pushLocalized(deps, tokens, (lang) => ({ ...reminder.text(lang), day: clock.date }));
      sent++;
    } catch (error) {
      await deps.store.releaseSlot(familyId, clock.date, slot);
      throw error;
    }
  }
  return sent;
}

/** The day before a task is due and in the first days after it is overdue, its person (or the family) gets a reminder. Returns how many were sent. */
async function sendTaskReminders(familyId: string, clock: Clock, deps: Dependencies): Promise<number> {
  const data = await deps.store.loadFamilyData(familyId);
  let sent = 0;
  for (const reminder of taskReminders(data, clock)) {
    const slot: LogSlot = `task:${reminder.taskId}`;
    if (!(await deps.store.claimSlot(familyId, clock.date, slot))) continue;
    try {
      const tokens = await tokensFor(deps, familyId, "tasks", reminder.userId ?? undefined);
      await pushLocalized(deps, tokens, (lang) => ({ ...reminder.text(lang), day: reminder.day }));
      sent++;
    } catch (error) {
      await deps.store.releaseSlot(familyId, clock.date, slot);
      throw error;
    }
  }
  return sent;
}

/** On the day of an occasion, and the number of days before that people chose, they get a reminder. */
async function sendOccasionReminders(familyId: string, clock: Clock, deps: Dependencies): Promise<number> {
  if (!deps.store.loadOccasions) return 0;
  const occasions = await deps.store.loadOccasions(familyId);
  const days = await deps.store.loadOccasionDays?.(familyId).catch(() => ({} as OccasionDays)) ?? {};
  const chosen = Object.keys(days).length > 0;
  const people = chosen ? (await deps.store.loadMembers(familyId)).map((member) => member.userId) : undefined;
  let sent = 0;
  for (const reminder of occasionReminders(occasions, clock, people, days)) {
    const slot: LogSlot = `occasion:${reminder.occasionId}`;
    if (!(await deps.store.claimSlot(familyId, clock.date, slot))) continue;
    try {
      const tokens = reminder.userIds === null
        ? await tokensFor(deps, familyId, "occasions")
        : (await Promise.all(reminder.userIds.map((userId) => tokensFor(deps, familyId, "occasions", userId)))).flat();
      await pushLocalized(deps, tokens, (lang) => ({ ...reminder.text(lang), day: reminder.date }));
      sent++;
    } catch (error) {
      await deps.store.releaseSlot(familyId, clock.date, slot);
      throw error;
    }
  }
  return sent;
}

/** Makes the gift tasks that are due, one per occasion and year. Returns how many were made. */
async function makeGiftTasks(familyId: string, clock: Clock, deps: Dependencies): Promise<number> {
  const { loadOccasions, claimGiftTask, releaseGiftTask, addTask } = deps.store;
  if (!loadOccasions || !claimGiftTask || !addTask) return 0;
  let made = 0;
  const occasions = await loadOccasions(familyId);
  if (giftTasks(occasions, clock).length === 0) return 0;
  // A task is one row for the whole family: English only if every phone of the family is English.
  const tokens = await deps.store.loadDeviceTokens(familyId).catch(() => [] as string[]);
  const lang = await familyLanguage(tokens, deps.store).catch(() => "de" as Lang);
  for (const gift of giftTasks(occasions, clock, lang)) {
    if (!(await claimGiftTask(gift.occasionId, gift.year))) continue;
    try {
      await addTask(familyId, gift.title, gift.dueOn);
      made++;
    } catch (error) {
      await releaseGiftTask?.(gift.occasionId);
      throw error;
    }
  }
  return made;
}

/** Tells people about the entries that others made since the last run. Returns how many pushes were sent. */
async function sendEntryPushes(familyId: string, deps: Dependencies): Promise<number> {
  const { entries, cursor } = await deps.store.loadNewEntries(familyId, deps.now());
  if (cursor === null) return 0;
  let sent = 0;
  if (entries.length > 0) {
    const members = await deps.store.loadMembers(familyId);
    // Each phone gets the wording of its own language; the texts are built once per language.
    const built = new Map<Lang, { userId: string; message: PushMessage }[]>();
    for (const { userId } of entryPushes(entries, members)) {
      let delivered = false;
      for (const [lang, tokens] of await tokensByLanguage(deps, familyId, "entries", userId)) {
        if (!built.has(lang)) built.set(lang, entryPushes(entries, members, lang));
        const message = built.get(lang)?.find((push) => push.userId === userId)?.message;
        if (!message) continue;
        const { invalid } = await deps.push(tokens, message);
        if (invalid.length > 0) await deps.store.deleteDeviceTokens(invalid);
        delivered = true;
      }
      if (delivered) sent++;
    }
  }
  // Only after the pushes went out: if something failed above, the next run tries the same entries again.
  await deps.store.saveEntryCursor(familyId, cursor);
  return sent;
}

/** Sends the nudge at leaving the house to the whole family, once per day. Returns true if it was sent. */
async function sendLeaveNudge(familyId: string, clock: Clock, deps: Dependencies): Promise<boolean> {
  const data = await deps.store.loadFamilyData(familyId);
  if (!leaveNudge(data, clock)) return false;
  if (!(await deps.store.claimSlot(familyId, clock.date, "leave"))) return false;
  try {
    const tokens = await tokensFor(deps, familyId, "pickup");
    await pushLocalized(deps, tokens, (lang) => ({ ...(leaveNudge(data, clock, lang) as Text), day: clock.date }));
    return true;
  } catch (error) {
    await deps.store.releaseSlot(familyId, clock.date, "leave");
    throw error;
  }
}

/** On the 1st at 9:00 the family hears how many tasks were finished last month. Returns true if it was sent. */
async function sendMonthlyRecap(familyId: string, clock: Clock, deps: Dependencies): Promise<boolean> {
  if (!recapDay(clock.date)) return false;
  if (clock.minutes < RECAP_MINUTES || clock.minutes >= RECAP_MINUTES + CATCH_UP_MINUTES) return false;
  if (!(await deps.store.claimSlot(familyId, clock.date, "recap"))) return false;
  try {
    const month = previousMonth(clock.date);
    const { finished, open } = await deps.store.loadRecapData(familyId, month);
    const message = monthlyRecap(month, finished, open);
    if (!message) return false;
    const tokens = await tokensFor(deps, familyId, "recap");
    await pushLocalized(deps, tokens, (lang) => monthlyRecap(month, finished, open, lang) as PushMessage);
    return true;
  } catch (error) {
    await deps.store.releaseSlot(familyId, clock.date, "recap");
    throw error;
  }
}

export async function handleRequest(req: Request, deps: Dependencies): Promise<Response> {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);
  const given = req.headers.get("x-digest-secret");
  if (!deps.secret || deps.secret.length < 20 || !given || !sameSecret(given, deps.secret)) {
    return json({ error: "unauthorized" }, 401);
  }
  try {
    const clock = berlinClock(deps.now());
    const slots = dueSlots(clock);
    const sent: string[] = [];
    let firstError: string | null = null;
    const fail = (what: string, error: unknown) => {
      const message = describe(error);
      console.error(what, message);
      // Only the category is kept in digest_status, never the raw message: that one row is readable by every
      // family member, so it must not carry content (e.g. a fragment of another family's data) out of an error.
      // The full message still goes to the logs above for debugging.
      firstError ??= what;
    };
    for (const familyId of await deps.store.loadFamilyIds()) {
      for (const slot of slots) {
        try {
          if (await sendSlot(familyId, clock, slot, deps)) sent.push(slot);
        } catch (error) {
          fail("digest failed", error);
        }
      }
      try {
        for (let i = await sendEventReminders(familyId, clock, deps); i > 0; i--) sent.push("event");
      } catch (error) {
        fail("event reminder failed", error);
      }
      try {
        for (let i = await sendTaskReminders(familyId, clock, deps); i > 0; i--) sent.push("task");
      } catch (error) {
        fail("task reminder failed", error);
      }
      try {
        for (let i = await sendOccasionReminders(familyId, clock, deps); i > 0; i--) sent.push("occasion");
      } catch (error) {
        fail("occasion reminder failed", error);
      }
      try {
        for (let i = await makeGiftTasks(familyId, clock, deps); i > 0; i--) sent.push("gift-task");
      } catch (error) {
        fail("gift task failed", error);
      }
      try {
        for (let i = await sendPickupReminders(familyId, clock, deps); i > 0; i--) sent.push("pickup");
      } catch (error) {
        fail("pickup reminder failed", error);
      }
      try {
        for (let i = await sendDropoffReminders(familyId, clock, deps); i > 0; i--) sent.push("dropoff");
      } catch (error) {
        fail("drop-off reminder failed", error);
      }
      try {
        if (await sendLeaveNudge(familyId, clock, deps)) sent.push("leave");
      } catch (error) {
        fail("leave nudge failed", error);
      }
      try {
        if (await sendMonthlyRecap(familyId, clock, deps)) sent.push("recap");
      } catch (error) {
        fail("monthly recap failed", error);
      }
      try {
        for (let i = await sendEntryPushes(familyId, deps); i > 0; i--) sent.push("entries");
      } catch (error) {
        fail("entry push failed", error);
      }
    }
    let cleaned: number | undefined;
    let prunedAudit: number | undefined;
    if (cleanupDue(clock)) {
      try {
        cleaned = await deps.store.deleteOldSuggestions(suggestionCutoff(deps.now()));
      } catch (error) {
        fail("cleanup failed", error);
      }
      // The change log holds personal data (titles, notes); it is kept only a limited time.
      try {
        prunedAudit = await deps.store.pruneAuditLog(auditCutoff(deps.now()));
      } catch (error) {
        fail("audit cleanup failed", error);
      }
    }
    try {
      await deps.store.recordRun(sent.length, firstError);
    } catch (error) {
      console.error("run could not be recorded", describe(error));
    }
    return json({
      date: clock.date,
      due: slots,
      sent,
      ...(cleaned === undefined ? {} : { cleaned }),
      ...(prunedAudit === undefined ? {} : { prunedAudit }),
    });
  } catch (error) {
    console.error("daily-digest failed", error instanceof Error ? error.message : "unknown error");
    return json({ error: "server error" }, 500);
  }
}

/** Yesterday in UTC is early enough for every Berlin day that can matter, and keeps the old rows out. */
function yesterday(): string {
  return new Date(Date.now() - 24 * 3600 * 1000).toISOString().slice(0, 10);
}

/** Pickups and drop-offs are read a week back, for the look back of the Sunday push. */
function weekAgo(): string {
  return new Date(Date.now() - 7 * 24 * 3600 * 1000).toISOString().slice(0, 10);
}

/** The drop-off fields of a child from the rows of the four drop-off tables. */
export function loadDropoff(
  times: Record<string, unknown>[],
  drivers: Record<string, unknown>[],
  overrides: Record<string, unknown>[],
  settings: Record<string, unknown> | null,
  names: Map<string, string>,
): Pick<ChildData, "dropoffs" | "dropoffRemind" | "dropoffOverrides" | "dropoffDrivers" | "dropoffDefaultDriver"> {
  const dropoffs: Record<number, string> = {};
  for (const row of times) dropoffs[row.weekday as number] = row.dropoff_time as string;
  const dropoffOverrides: Record<string, string | null> = {};
  for (const row of overrides) dropoffOverrides[row.day as string] = (row.dropoff_time as string | null) ?? null;
  const dropoffDrivers: Record<string, { id: string; name: string }> = {};
  for (const row of drivers) {
    const driver = row.driver as string;
    dropoffDrivers[row.day as string] = { id: driver, name: names.get(driver) ?? "?" };
  }
  const standing = (settings?.default_driver as string | null | undefined) ?? null;
  return {
    dropoffs,
    dropoffRemind: (settings?.remind_minutes as number | undefined) ?? 30,
    dropoffOverrides,
    dropoffDrivers,
    dropoffDefaultDriver: standing ? { id: standing, name: names.get(standing) ?? "?" } : null,
  };
}

async function createStore(): Promise<Store> {
  const { createClient } = await import("jsr:@supabase/supabase-js@2");
  const client = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  const fail = (error: { message: string } | null) => {
    if (error) throw new Error(error.message);
  };
  /** Everything of one child's pickup. The notes are an extra: before their migration they are simply empty. */
  async function loadChild(
    familyId: string,
    id: string,
    name: string,
    names: Map<string, string>,
  ): Promise<ChildData> {
    const [times, drivers, overrides, notes, noteDays] = await Promise.all([
      client.from("pickup_times").select("weekday,pickup_time,remind_minutes")
        .eq("family_id", familyId).eq("person_id", id),
      client.from("pickup_drivers").select("day,driver")
        .eq("family_id", familyId).eq("person_id", id).gte("day", weekAgo()),
      client.from("pickup_overrides").select("day,pickup_time")
        .eq("family_id", familyId).eq("person_id", id).gte("day", weekAgo()),
      client.from("pickup_notes").select("weekday,valid_from,note").eq("family_id", familyId).eq("person_id", id),
      client.from("pickup_note_overrides").select("day,note")
        .eq("family_id", familyId).eq("person_id", id).gte("day", yesterday()),
    ]);
    for (const result of [times, drivers, overrides]) fail(result.error);
    const pickups: Record<number, string> = {};
    const pickupRemind: Record<number, number> = {};
    for (const row of times.data ?? []) {
      pickups[row.weekday as number] = row.pickup_time as string;
      pickupRemind[row.weekday as number] = row.remind_minutes as number;
    }
    const pickupOverrides: Record<string, string | null> = {};
    for (const row of overrides.data ?? []) pickupOverrides[row.day as string] = (row.pickup_time as string | null) ?? null;
    const pickupDrivers: Record<string, { id: string; name: string }> = {};
    for (const row of drivers.data ?? []) {
      const driver = row.driver as string;
      pickupDrivers[row.day as string] = { id: driver, name: names.get(driver) ?? "?" };
    }
    const pickupNoteOverrides: Record<string, string> = {};
    for (const row of noteDays.data ?? []) pickupNoteOverrides[row.day as string] = row.note as string;
    // The drop-off is an extra that needs its migration: without it the child simply has none.
    const [dropTimes, dropDrivers, dropOverrides, dropSettings] = await Promise.all([
      client.from("dropoff_times").select("weekday,dropoff_time").eq("family_id", familyId).eq("person_id", id),
      client.from("dropoff_drivers").select("day,driver")
        .eq("family_id", familyId).eq("person_id", id).gte("day", weekAgo()),
      client.from("dropoff_overrides").select("day,dropoff_time")
        .eq("family_id", familyId).eq("person_id", id).gte("day", weekAgo()),
      client.from("dropoff_settings").select("default_driver,remind_minutes")
        .eq("family_id", familyId).eq("person_id", id),
    ]);
    const dropoff = dropTimes.error || dropDrivers.error || dropOverrides.error || dropSettings.error
      ? {}
      : loadDropoff(
        dropTimes.data ?? [], dropDrivers.data ?? [], dropOverrides.data ?? [], dropSettings.data?.[0] ?? null, names,
      );
    return {
      ...dropoff,
      id,
      name,
      pickups,
      pickupRemind,
      pickupOverrides,
      pickupDrivers,
      pickupNotes: (notes.data ?? []).map((row) => ({
        weekday: row.weekday as number,
        validFrom: row.valid_from as string,
        note: row.note as string,
      })),
      pickupNoteOverrides,
    };
  }
  return {
    async loadFamilyIds() {
      const { data, error } = await client.from("families").select("id");
      fail(error);
      return (data ?? []).map((row) => row.id as string);
    },
    async loadPlaces(familyId) {
      // An extra that needs its migration: without the table there are simply no places.
      const { data, error } = await client.from("family_places").select("name,search").eq("family_id", familyId);
      if (error) return [];
      return (data ?? []).map((row) => ({ name: row.name as string, search: row.search as string }));
    },
    async loadOccasions(familyId) {
      // An extra that needs its migrations: without the table there are simply no occasions, and before step 2
      // there is no gift task yet.
      type Row = Record<string, unknown>;
      const ask = async (columns: string) => {
        const { data, error } = await client.from("family_occasions").select(columns).eq("family_id", familyId);
        return { rows: (data ?? []) as unknown as Row[], failed: error !== null };
      };
      let { rows, failed } = await ask("id,name,kind,month,day,birth_year,remind_days,gift_task,gift_task_year");
      if (failed) ({ rows, failed } = await ask("id,name,kind,month,day,birth_year,remind_days"));
      if (failed) return [];
      return rows.map((row) => ({
        giftTask: row.gift_task === true,
        giftTaskYear: (row.gift_task_year as number | null | undefined) ?? null,
        id: row.id as string,
        name: row.name as string,
        kind: row.kind as OccasionKind,
        month: row.month as number,
        day: row.day as number,
        year: (row.birth_year as number | null) ?? null,
        remindDays: row.remind_days as number,
      }));
    },
    async loadOccasionDays(familyId) {
      const { data, error } = await client.from("push_preferences").select("user_id,occasion_days")
        .eq("family_id", familyId).not("occasion_days", "is", null);
      // Before the migration of step 2 nobody has chosen anything.
      if (error) return {};
      return Object.fromEntries((data ?? []).map((row) => [row.user_id as string, row.occasion_days as number]));
    },
    async claimGiftTask(occasionId, year) {
      const { data, error } = await client.from("family_occasions").update({ gift_task_year: year })
        .eq("id", occasionId).or(`gift_task_year.is.null,gift_task_year.neq.${year}`).select("id");
      fail(error);
      return (data ?? []).length > 0;
    },
    async releaseGiftTask(occasionId) {
      const { error } = await client.from("family_occasions").update({ gift_task_year: null }).eq("id", occasionId);
      fail(error);
    },
    async addTask(familyId, title, dueOn) {
      const { error } = await client.from("tasks").insert({ family_id: familyId, title, due_on: dueOn });
      fail(error);
    },
    async loadFamilyData(familyId) {
      const [items, holidays, tasks, accounts, people, cancellations, absences, itemPlaces, itemReminds] = await Promise.all([
        client.from("calendar_items")
          .select(
            "id,title,note,starts_on,at_time,weekdays,repeat_until,skip_holidays,assignee,assignee_person,cash_cents",
          )
          .eq("family_id", familyId),
        client.from("holidays").select("name,starts_on,ends_on").eq("family_id", familyId),
        client.from("tasks")
          .select("id,title,assignee,assignee_person,due_on,due_time,cash_cents")
          .eq("family_id", familyId).neq("status", "done").not("due_on", "is", null),
        client.from("family_members").select("user_id,display_name").eq("family_id", familyId),
        client.from("household_people").select("id,display_name,has_pickup").eq("family_id", familyId),
        client.from("calendar_cancellations").select("item_id,on_date").eq("family_id", familyId),
        client.from("absences").select("starts_on,ends_on,people").eq("family_id", familyId),
        // The place of an appointment is an extra that needs its migration: without it there are no places.
        client.from("calendar_items").select("id,place").eq("family_id", familyId),
        // Likewise the reminder time of an appointment: without its migration every appointment gets 60 minutes.
        client.from("calendar_items").select("id,remind_minutes").eq("family_id", familyId),
      ]);
      const remindOfItem = new Map<string, number>();
      for (const row of itemReminds.error ? [] : itemReminds.data ?? []) {
        remindOfItem.set(row.id as string, row.remind_minutes as number);
      }
      const placeOfItem = new Map<string, string>();
      for (const row of itemPlaces.error ? [] : itemPlaces.data ?? []) {
        placeOfItem.set(row.id as string, (row.place as string | null) ?? "");
      }
      for (const result of [items, holidays, tasks, accounts]) fail(result.error);
      // The cancelled days are an extra that needs its migration: without it nothing is cancelled.
      const cancelledOn = new Map<string, string[]>();
      for (const row of cancellations.error ? [] : cancellations.data ?? []) {
        const id = row.item_id as string;
        cancelledOn.set(id, [...(cancelledOn.get(id) ?? []), row.on_date as string]);
      }
      const names = new Map<string, string>();
      for (const row of accounts.data ?? []) names.set(row.user_id as string, row.display_name as string);
      for (const row of people.data ?? []) names.set(row.id as string, row.display_name as string);
      const nameOf = (account: string | null, person: string | null) => names.get(account ?? person ?? "") ?? null;
      // The children are an extra that needs its migration: without it there are simply no pickups.
      const children = people.error ? [] : await Promise.all(
        (people.data ?? []).filter((row) => row.has_pickup === true).map((row) =>
          loadChild(familyId, row.id as string, row.display_name as string, names)
        ),
      );
      return {
        children,
        items: (items.data ?? []).map((row) => ({
          id: row.id as string,
          assigneeId: (row.assignee as string | null) ?? null,
          title: row.title as string,
          startsOn: row.starts_on as string,
          atTime: row.at_time as string,
          weekdays: (row.weekdays as number[] | null) ?? [],
          repeatUntil: (row.repeat_until as string | null) ?? null,
          skipHolidays: Boolean(row.skip_holidays),
          assignee: nameOf(row.assignee as string | null, row.assignee_person as string | null),
          cashCents: (row.cash_cents as number | null) ?? null,
          note: (row.note as string | null) ?? null,
          place: placeOfItem.get(row.id as string) ?? null,
          remindMinutes: remindOfItem.get(row.id as string) ?? null,
          cancelledOn: cancelledOn.get(row.id as string) ?? [],
        })),
        // The absences are an extra that needs its migration: without it nobody is away.
        absences: (absences.error ? [] : absences.data ?? []).map((row) => ({
          startsOn: row.starts_on as string,
          endsOn: row.ends_on as string,
          people: (row.people as string[] | null) ?? [],
          // Children are stored as `person:<id>`; the names map is keyed by the bare id.
          names: ((row.people as string[] | null) ?? []).map((id) => names.get(id.replace(/^person:/, "")) ?? ""),
        })),
        holidays: (holidays.data ?? []).map((row) => ({
          name: row.name as string,
          startsOn: row.starts_on as string,
          endsOn: row.ends_on as string,
        })),
        tasks: (tasks.data ?? []).map((row) => ({
          id: row.id as string,
          assigneeId: (row.assignee as string | null) ?? null,
          title: row.title as string,
          assignee: nameOf(row.assignee as string | null, row.assignee_person as string | null),
          dueOn: row.due_on as string,
          dueTime: (row.due_time as string | null) ?? null,
          cashCents: (row.cash_cents as number | null) ?? null,
        })),
      };
    },
    async claimSlot(familyId, day, slot) {
      const { data, error } = await client.from("digest_log")
        .upsert({ family_id: familyId, day, slot }, { onConflict: "family_id,day,slot", ignoreDuplicates: true })
        .select("slot");
      fail(error);
      return (data?.length ?? 0) > 0;
    },
    async releaseSlot(familyId, day, slot) {
      const { error } = await client.from("digest_log").delete()
        .eq("family_id", familyId).eq("day", day).eq("slot", slot);
      fail(error);
    },
    async recordRun(sent, error) {
      const now = new Date().toISOString();
      const { data, error: readError } = await client.from("digest_status")
        .select("last_sent_at, last_error_at").eq("id", true).maybeSingle();
      fail(readError);
      const { error: writeError } = await client.from("digest_status").upsert({
        id: true,
        last_run_at: now,
        last_sent_at: sent > 0 ? now : (data?.last_sent_at ?? null),
        last_error_at: error ? now : (data?.last_error_at ?? null),
        last_error: error,
      });
      fail(writeError);
    },
    async loadDeviceTokens(familyId, userId, exceptUsers) {
      let query = client.from("device_tokens").select("token").eq("family_id", familyId);
      if (userId) query = query.eq("user_id", userId);
      if (exceptUsers && exceptUsers.length > 0) query = query.not("user_id", "in", `(${exceptUsers.join(",")})`);
      const { data, error } = await query;
      fail(error);
      return (data ?? []).map((row) => row.token as string);
    },
    async loadPushOptOuts(familyId, kind) {
      const { data, error } = await client.from("push_preferences").select("user_id")
        .eq("family_id", familyId).eq(kind, false);
      // Before the SQL for the push settings has been run nobody has switched anything off.
      if (error && (error.code === "42P01" || error.code === "PGRST205")) return [];
      fail(error);
      return (data ?? []).map((row) => row.user_id as string);
    },
    async loadNewEntries(familyId, now) {
      const { data: saved, error: savedError } = await client.from("entry_push_cursor")
        .select("last_audit_id").eq("family_id", familyId).maybeSingle();
      fail(savedError);
      if (!saved) {
        // First run: start from the end of the log, so that old entries are not announced.
        const { data, error } = await client.from("audit_log").select("id")
          .eq("family_id", familyId).order("id", { ascending: false }).limit(1);
        fail(error);
        return { entries: [], cursor: (data?.[0]?.id as number | undefined) ?? 0 };
      }
      const { data, error } = await client.from("audit_log")
        .select("id,table_name,changed_by,changed_at,new_data")
        .eq("family_id", familyId).eq("action", "insert")
        .in("table_name", ["tasks", "calendar_items", "calendar_cancellations"])
        .not("changed_by", "is", null).gt("id", saved.last_audit_id as number).order("id").limit(200);
      fail(error);
      const rows = data ?? [];
      if (rows.length === 0) return { entries: [], cursor: null };
      const since = now.getTime() - 30 * 60 * 1000;
      const entries: NewEntry[] = [];
      // The appointments that were cancelled: one look-up for all of them.
      const cancelledIds = [...new Set(rows
        .filter((row) => row.table_name === "calendar_cancellations")
        .map((row) => ((row.new_data ?? {}) as Record<string, string | null>).item_id)
        .filter((id): id is string => typeof id === "string"))];
      const items = new Map<string, { title: string; assignee: string | null; at_time: string | null }>();
      if (cancelledIds.length > 0) {
        const { data: found, error: itemsError } = await client.from("calendar_items")
          .select("id,title,assignee,at_time").eq("family_id", familyId).in("id", cancelledIds);
        fail(itemsError);
        for (const item of found ?? []) {
          items.set(item.id as string, {
            title: item.title as string, assignee: (item.assignee as string | null) ?? null,
            at_time: (item.at_time as string | null) ?? null,
          });
        }
      }
      for (const row of rows) {
        const fields = (row.new_data ?? {}) as Record<string, string | null>;
        if (row.table_name === "calendar_cancellations") {
          if (new Date(row.changed_at as string).getTime() < since) continue;
          const cancelled = cancelEntry(fields, items.get(fields.item_id ?? "") ?? null, row.changed_by as string);
          if (cancelled) entries.push(cancelled);
          continue;
        }
        // The tasks of a recurring series are made by the database for weeks ahead: no push for those.
        if (fields.series_id) continue;
        if (new Date(row.changed_at as string).getTime() < since) continue;
        const isTask = row.table_name === "tasks";
        entries.push({
          kind: isTask ? "task" : "event",
          title: fields.title ?? "",
          date: (isTask ? fields.due_on : fields.starts_on) ?? null,
          time: (isTask ? fields.due_time : fields.at_time) ?? null,
          assignee: fields.assignee ?? null,
          author: row.changed_by as string,
        });
      }
      return { entries, cursor: rows[rows.length - 1].id as number };
    },
    async saveEntryCursor(familyId, cursor) {
      const { error } = await client.from("entry_push_cursor")
        .upsert({ family_id: familyId, last_audit_id: cursor });
      fail(error);
    },
    async loadMembers(familyId) {
      const { data, error } = await client.from("family_members").select("user_id,display_name")
        .eq("family_id", familyId).in("role", ["admin", "family"]);
      fail(error);
      return (data ?? []).map((row) => ({ userId: row.user_id as string, name: row.display_name as string }));
    },
    async loadRecapData(familyId, month) {
      // Berlin is one hour ahead of UTC in winter and two in summer; an hour at the month border does not matter here.
      const [done, open, members, people] = await Promise.all([
        client.from("tasks").select("assignee,assignee_person")
          .eq("family_id", familyId).eq("status", "done")
          .gte("done_at", `${month.start}T00:00:00+01:00`).lt("done_at", `${month.end}T00:00:00+01:00`),
        client.from("tasks").select("id", { count: "exact", head: true })
          .eq("family_id", familyId).neq("status", "done"),
        client.from("family_members").select("user_id,display_name").eq("family_id", familyId),
        client.from("household_people").select("id,display_name").eq("family_id", familyId),
      ]);
      fail(done.error);
      fail(open.error);
      fail(members.error);
      fail(people.error);
      const names = new Map<string, string>([
        ...(members.data ?? []).map((row) => [row.user_id as string, row.display_name as string] as const),
        ...(people.data ?? []).map((row) => [row.id as string, row.display_name as string] as const),
      ]);
      const finished = (done.data ?? []).map((row) => ({
        assignee: names.get((row.assignee ?? row.assignee_person) as string) ?? null,
      }));
      return { finished, open: open.count ?? 0 };
    },
    async countSuggestions(familyId) {
      const { count, error } = await client.from("inbox_items").select("id", { count: "exact", head: true })
        .eq("family_id", familyId);
      fail(error);
      return count ?? 0;
    },
    async deleteOldSuggestions(before) {
      const { data, error } = await client.from("inbox_items").delete().lt("created_at", before).select("id");
      fail(error);
      return data?.length ?? 0;
    },
    async pruneAuditLog(before) {
      const { data, error } = await client.from("audit_log").delete().lt("changed_at", before).select("id");
      fail(error);
      return data?.length ?? 0;
    },
    async loadDeviceLanguages(tokens) {
      const { data, error } = await client.from("device_tokens").select("token,language").in("token", tokens);
      // Before the SQL for the language has been run every phone is German.
      if (error && error.code === "42703") return {};
      fail(error);
      return Object.fromEntries((data ?? []).map((row) => [row.token as string, parseLang(row.language)]));
    },
    async deleteDeviceTokens(tokens) {
      const { error } = await client.from("device_tokens").delete().in("token", tokens);
      fail(error);
    },
  };
}

// The tests import this file and set DIGEST_TEST so that no server is started.
if (!Deno.env.get("DIGEST_TEST")) {
  const store = withTimeouts(await createStore(), 15_000);
  const keyPem = Deno.env.get("APNS_KEY_P8");
  const keyId = Deno.env.get("APNS_KEY_ID");
  const teamId = Deno.env.get("APNS_TEAM_ID");
  const apns: ApnsConfig | null = keyPem && keyId && teamId
    ? { keyPem, keyId, teamId, topic: Deno.env.get("APNS_TOPIC") ?? "de.babranyi.familyplanner" }
    : null;
  if (!apns) console.error("push is off: APNS_KEY_P8, APNS_KEY_ID or APNS_TEAM_ID is not set");
  const push = createApnsSender(apns);
  const secret = Deno.env.get("DIGEST_SECRET");
  Deno.serve((req) => handleRequest(req, { store, push, now: () => new Date(), secret, weather: fetchWeather }));
}

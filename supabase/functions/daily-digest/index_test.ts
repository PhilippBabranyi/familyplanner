// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import type { Occasion } from "./occasions.ts";
import { assertEquals } from "jsr:@std/assert@1";
import { type Dependencies, handleRequest, type Store, withTimeout, withTimeouts } from "./index.ts";
import type { ChildData, FamilyData, PushKind } from "./digest.ts";
import type { Member, NewEntry } from "./entries.ts";
import type { PushMessage } from "./push.ts";
import type { DayWeather, Hour } from "./weather.ts";

const SECRET = "s".repeat(32);
const emptyData: FamilyData = { children: [], items: [], holidays: [], tasks: [] };
const kim: ChildData = {
  id: "c-kim", name: "Kim", pickupNotes: [], pickupNoteOverrides: {},
  pickups: {}, pickupRemind: {}, pickupDrivers: {}, pickupOverrides: {},
};
// 2026-12-03 is a Thursday: pickup at 16:20, reminder 45 minutes before, Sam picks up.
const pickupData: FamilyData = {
  ...emptyData,
  children: [{
    ...kim,
    pickups: { 4: "16:20:00" },
    pickupRemind: { 4: 45 },
    pickupDrivers: { "2026-12-03": { id: "u-sam", name: "Sam" } },
  }],
};

const MEMBERS: Member[] = [
  { userId: "u-alex", name: "Alex" },
  { userId: "u-sam", name: "Sam" },
];

function setup(
  options: {
    now: string;
    tokens?: string[];
    failLoad?: boolean;
    claimed?: string[];
    data?: FamilyData;
    /** New entries since the last run; without them the log has nothing new. */
    entries?: NewEntry[];
    /** The language of phones by push address; phones that are not listed are German. */
    languages?: Record<string, "de" | "en">;
    /** Tokens of one account, by user id. */
    userTokens?: Record<string, string[]>;
    /** The accounts that switched a kind of push off for themselves. */
    optedOut?: Partial<Record<PushKind, string[]>>;
    /** What was finished last month and what is open, for the recap on the 1st. */
    recap?: { finished: { assignee: string | null }[]; open: number };
    /** The occasions that come back every year (birthdays, ...). */
    occasions?: Occasion[];
    /** How many mail suggestions wait in the bell. */
    suggestions?: number;
    /** What people chose as "days before" for occasions (`userId` to days). */
    occasionDays?: Record<string, number>;
    /** Adding a task fails (the database is down). */
    failAddTask?: boolean;
    /** The named places of the family. */
    places?: { name: string; search: string }[];
    /** What the weather service answers for a place; asked places are noted. Missing: no weather service. */
    weather?: Record<string, DayWeather | "fail">;
  },
) {
  const claimed = new Set(options.claimed ?? []);
  const pushes: { tokens: string[]; message: PushMessage }[] = [];
  const deleted: string[] = [];
  const tokenUsers: (string | undefined)[] = [];
  const cleanups: string[] = [];
  const auditPruned: string[] = [];
  const runs: { sent: number; error: string | null }[] = [];
  const cursors: number[] = [];
  const recapMonths: string[] = [];
  const weatherAsked: string[] = [];
  const giftClaims = new Set<string>();
  const tasksAdded: { title: string; dueOn: string }[] = [];
  const store: Store = {
    loadFamilyIds: () => Promise.resolve(["f1"]),
    loadPlaces: () => Promise.resolve(options.places ?? []),
    loadOccasions: () => Promise.resolve(options.occasions ?? []),
    loadOccasionDays: () => Promise.resolve(options.occasionDays ?? {}),
    countSuggestions: () => Promise.resolve(options.suggestions ?? 0),
    claimGiftTask: (id, year) => {
      const key = `${id}|${year}`;
      if (giftClaims.has(key)) return Promise.resolve(false);
      giftClaims.add(key);
      return Promise.resolve(true);
    },
    releaseGiftTask: (id) => {
      for (const key of [...giftClaims]) if (key.startsWith(`${id}|`)) giftClaims.delete(key);
      return Promise.resolve();
    },
    addTask: (_family, title, dueOn) => {
      if (options.failAddTask) return Promise.reject(new Error("db down"));
      tasksAdded.push({ title, dueOn });
      return Promise.resolve();
    },
    loadFamilyData: () => options.failLoad ? Promise.reject(new Error("db down")) : Promise.resolve(options.data ?? emptyData),
    claimSlot: (family, day, slot) => {
      const key = `${family}|${day}|${slot}`;
      if (claimed.has(key)) return Promise.resolve(false);
      claimed.add(key);
      return Promise.resolve(true);
    },
    releaseSlot: (family, day, slot) => {
      claimed.delete(`${family}|${day}|${slot}`);
      return Promise.resolve();
    },
    loadDeviceTokens: (_family, user, except) => {
      tokenUsers.push(user);
      if (user && options.userTokens) return Promise.resolve(options.userTokens[user] ?? []);
      const left = new Set((except ?? []).flatMap((id) => options.userTokens?.[id] ?? []));
      return Promise.resolve((options.tokens ?? ["t1", "t2"]).filter((token) => !left.has(token)));
    },
    loadDeviceLanguages: (tokens) =>
      Promise.resolve(Object.fromEntries(tokens.map((token) => [token, options.languages?.[token] ?? "de"]))),
    loadPushOptOuts: (_family, kind) => Promise.resolve(options.optedOut?.[kind] ?? []),
    loadNewEntries: () =>
      Promise.resolve(options.entries ? { entries: options.entries, cursor: 42 } : { entries: [], cursor: null }),
    saveEntryCursor: (_family, cursor) => {
      cursors.push(cursor);
      return Promise.resolve();
    },
    loadMembers: () => Promise.resolve(MEMBERS),
    loadRecapData: (_family, month) => {
      recapMonths.push(month.name);
      return Promise.resolve(options.recap ?? { finished: [], open: 0 });
    },
    deleteDeviceTokens: (tokens) => {
      deleted.push(...tokens);
      return Promise.resolve();
    },
    deleteOldSuggestions: (before) => {
      cleanups.push(before);
      return Promise.resolve(2);
    },
    pruneAuditLog: (before) => {
      auditPruned.push(before);
      return Promise.resolve(3);
    },
    recordRun: (sent, error) => {
      runs.push({ sent, error });
      return Promise.resolve();
    },
  };
  const deps: Dependencies = {
    store,
    push: (tokens, message) => {
      pushes.push({ tokens, message });
      return Promise.resolve({ invalid: tokens.includes("dead") ? ["dead"] : [] });
    },
    now: () => new Date(options.now),
    secret: SECRET,
    random: () => 0,
    weather: options.weather
      ? (search, date) => {
        weatherAsked.push(`${search}|${date}`);
        const answer = options.weather?.[search];
        if (answer === "fail") return Promise.reject(new Error("service down"));
        return Promise.resolve(answer ?? null);
      }
      : undefined,
  };
  return { tasksAdded, weatherAsked, deps, pushes, deleted, claimed, tokenUsers, cleanups, auditPruned, runs, cursors, recapMonths };
}

const call = (deps: Dependencies, headers: Record<string, string> = { "x-digest-secret": SECRET }, method = "POST") =>
  handleRequest(new Request("https://example.test/daily-digest", { method, headers }), deps);

// 2026-12-01 is a Tuesday; Berlin is UTC+1 in winter.
const TUESDAY_0705 = "2026-12-01T06:05:00Z";

Deno.test("rejects calls without the right secret", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705 });
  assertEquals((await call(deps, {})).status, 401);
  assertEquals((await call(deps, { "x-digest-secret": "x".repeat(32) })).status, 401);
  assertEquals((await call({ ...deps, secret: undefined })).status, 401);
  assertEquals((await call(deps, { "x-digest-secret": SECRET }, "GET")).status, 405);
  assertEquals(pushes.length, 0);
});

Deno.test("sends the morning digest once, however often the timer calls", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705 });
  const first = await (await call(deps)).json();
  assertEquals(first.sent, ["morning"]);
  const second = await (await call(deps)).json();
  assertEquals(second.sent, []);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].tokens, ["t1", "t2"]);
  assertEquals(pushes[0].message.day, "2026-12-01");
});

Deno.test("sends nothing outside the slots", async () => {
  const { deps, pushes } = setup({ now: "2026-12-01T12:00:00Z" });
  const body = await (await call(deps)).json();
  assertEquals(body.due, []);
  assertEquals(pushes.length, 0);
});

Deno.test("sends the evening digest at 19:00", async () => {
  const { deps, pushes } = setup({ now: "2026-12-01T18:02:00Z" });
  assertEquals((await (await call(deps)).json()).sent, ["evening"]);
  assertEquals(pushes.length, 1);
  // The evening message is about tomorrow: tapping it opens that day.
  assertEquals(pushes[0].message.day, "2026-12-02");
});

Deno.test("on Sunday at 19:00 the evening push is the look at the week, and opens Monday", async () => {
  // 2026-12-06 is a Sunday.
  const { deps, pushes } = setup({ now: "2026-12-06T18:02:00Z", data: openPickupData });
  assertEquals((await (await call(deps)).json()).sent, ["evening"]);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].message.title.includes("Woche"), true);
  assertEquals(pushes[0].message.day, "2026-12-07");
});

Deno.test("the Sunday push names who is away in the coming week", async () => {
  const data: FamilyData = {
    ...openPickupData,
    absences: [{ startsOn: "2026-12-08", endsOn: "2026-12-09", people: ["u-sam"], names: ["Sam"] }],
  };
  const { deps, pushes } = setup({ now: "2026-12-06T18:02:00Z", data });
  await call(deps);
  assertEquals(pushes[0].message.body.includes("✈️ Sam weg: Di–Mi"), true);
});

Deno.test("on the other evenings the push still talks about tomorrow", async () => {
  const { deps, pushes } = setup({ now: "2026-12-05T18:02:00Z" });
  await call(deps);
  assertEquals(pushes[0].message.title.includes("Woche"), false);
});

// 2026-12-02 is a Wednesday: tomorrow (Thursday 12-03) has a pickup. Nobody is entered for it here.
const openPickupData: FamilyData = {
  ...emptyData,
  children: [{ ...pickupData.children[0], pickupDrivers: {} }],
};

Deno.test("the evening message puts a one on the icon when tomorrow's pickup has nobody", async () => {
  const { deps, pushes } = setup({ now: "2026-12-02T18:02:00Z", data: openPickupData });
  await call(deps);
  assertEquals(pushes[0].message.badge, 1);
});

Deno.test("no number on the icon when the pickup is covered, or in the morning", async () => {
  const covered = setup({ now: "2026-12-02T18:02:00Z", data: pickupData });
  await call(covered.deps);
  assertEquals(covered.pushes[0].message.badge, undefined);

  // Thursday morning: the pickup is still open, but the number is only for the evening before.
  const morning = setup({ now: "2026-12-03T06:05:00Z", data: openPickupData });
  await call(morning.deps);
  assertEquals(morning.pushes[0].message.badge, undefined);
});

Deno.test("dead tokens are removed", async () => {
  const { deps, deleted } = setup({ now: TUESDAY_0705, tokens: ["t1", "dead"] });
  await call(deps);
  assertEquals(deleted, ["dead"]);
});

Deno.test("a failure gives the slot back so the next call tries again", async () => {
  const failing = setup({ now: TUESDAY_0705, failLoad: true });
  const response = await call(failing.deps);
  assertEquals((await response.json()).sent, []);
  assertEquals(failing.claimed.size, 0);
  assertEquals(failing.pushes.length, 0);
});

Deno.test("a family without phones still uses up the slot", async () => {
  const { deps, pushes, claimed } = setup({ now: TUESDAY_0705, tokens: [] });
  await call(deps);
  assertEquals(pushes.length, 0);
  assertEquals(claimed.size, 1);
});

// 15:40 in Berlin on Thursday 2026-12-03 (UTC+1).
const THURSDAY_1540 = "2026-12-03T14:40:00Z";

Deno.test("the pickup reminder goes only to the driver, once", async () => {
  const { deps, pushes, tokenUsers } = setup({ now: THURSDAY_1540, data: pickupData });
  assertEquals((await (await call(deps)).json()).sent, ["pickup"]);
  assertEquals((await (await call(deps)).json()).sent, []);
  assertEquals(pushes.length, 1);
  assertEquals(tokenUsers, ["u-sam"]);
  assertEquals(pushes[0].message.title, "🚗 Zeit zum Losfahren");
  assertEquals(pushes[0].message.day, "2026-12-03");
});

Deno.test("no reminder before the lead time or when nobody is entered", async () => {
  const early = setup({ now: "2026-12-03T14:30:00Z", data: pickupData });
  assertEquals((await (await call(early.deps)).json()).sent, []);
  const nobody = setup({ now: THURSDAY_1540, data: { ...pickupData, children: [{ ...pickupData.children[0], pickupDrivers: {} }] } });
  assertEquals((await (await call(nobody.deps)).json()).sent, []);
  assertEquals(early.pushes.length + nobody.pushes.length, 0);
});

// 08:05 in Berlin on Tuesday 2026-12-01 (UTC+1): 25 minutes before the drop-off at 8:30.
const TUESDAY_0805 = "2026-12-01T07:05:00Z";
const dropoffData: FamilyData = {
  ...emptyData,
  children: [{
    ...kim, dropoffs: { 2: "08:30:00" }, dropoffRemind: 30, dropoffOverrides: {}, dropoffDrivers: {},
    dropoffDefaultDriver: { id: "u-sam", name: "Sam" },
  }],
};

Deno.test("the drop-off reminder goes only to the driver, once", async () => {
  const { deps, pushes, tokenUsers } = setup({ now: TUESDAY_0805, data: dropoffData });
  assertEquals((await (await call(deps)).json()).sent.includes("dropoff"), true);
  const again = (await (await call(deps)).json()).sent;
  assertEquals(again.includes("dropoff"), false);
  const reminders = pushes.filter((p) => p.message.title === "🏫 Zeit zum Losfahren");
  assertEquals(reminders.length, 1);
  assertEquals(reminders[0].message.day, "2026-12-01");
  assertEquals(tokenUsers.includes("u-sam"), true);
});

Deno.test("the drop-off reminder is not sent when the driver switched the pickup push off", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_0805, data: dropoffData, userTokens: { "u-sam": ["sam-phone"] }, optedOut: { pickup: ["u-sam"] },
  });
  await call(deps);
  assertEquals(pushes.filter((p) => p.message.title === "🏫 Zeit zum Losfahren").length, 0);
});

Deno.test("no drop-off reminder before the lead time", async () => {
  const { deps, pushes } = setup({ now: "2026-12-01T06:50:00Z", data: dropoffData });
  await call(deps);
  assertEquals(pushes.filter((p) => p.message.title === "🏫 Zeit zum Losfahren").length, 0);
});

Deno.test("at night old suggestions are deleted, during the day nothing is", async () => {
  // 03:10 in Berlin on Tuesday 2026-12-01 (UTC+1).
  const night = setup({ now: "2026-12-01T02:10:00Z" });
  const body = await (await call(night.deps)).json();
  assertEquals(body.cleaned, 2);
  assertEquals(night.cleanups, ["2026-11-01T02:10:00.000Z"]);
  // The change log is pruned in the same nightly slot, 90 days back.
  assertEquals(body.prunedAudit, 3);
  assertEquals(night.auditPruned, ["2026-09-02T02:10:00.000Z"]);
  const day = setup({ now: "2026-12-01T12:00:00Z" });
  const dayBody = await (await call(day.deps)).json();
  assertEquals(dayBody.cleaned, undefined);
  assertEquals(dayBody.prunedAudit, undefined);
  assertEquals(day.cleanups.length, 0);
  assertEquals(day.auditPruned.length, 0);
});

Deno.test("a failing cleanup does not break the call", async () => {
  const { deps } = setup({ now: "2026-12-01T02:10:00Z" });
  const failing: Dependencies = {
    ...deps,
    store: { ...deps.store, deleteOldSuggestions: () => Promise.reject(new Error("db down")) },
  };
  const response = await call(failing);
  assertEquals(response.status, 200);
});

Deno.test("a failing audit cleanup does not break the call", async () => {
  const { deps } = setup({ now: "2026-12-01T02:10:00Z" });
  const failing: Dependencies = {
    ...deps,
    store: { ...deps.store, pruneAuditLog: () => Promise.reject(new Error("db down")) },
  };
  const response = await call(failing);
  assertEquals(response.status, 200);
});

Deno.test("the nudge at leaving goes to the whole family, once", async () => {
  // 07:30 in Berlin on Thursday 2026-12-03 (UTC+1); the morning digest was sent already.
  const noted: FamilyData = {
    ...emptyData,
    children: [{ ...kim, pickupNotes: [{ weekday: 4, validFrom: "2026-09-01", note: "Ballet bag" }] }],
  };
  const { deps, pushes, tokenUsers } = setup({
    now: "2026-12-03T06:30:00Z", data: noted, claimed: ["f1|2026-12-03|morning"],
  });
  assertEquals((await (await call(deps)).json()).sent, ["leave"]);
  assertEquals((await (await call(deps)).json()).sent, []);
  assertEquals(pushes.length, 1);
  assertEquals(tokenUsers, [undefined]);
  assertEquals(pushes[0].message.title, "🎒 Gleich geht's los");
  assertEquals(pushes[0].message.day, "2026-12-03");
});

Deno.test("no nudge on a day without something to take along", async () => {
  const { deps, pushes } = setup({ now: "2026-12-03T06:30:00Z", claimed: ["f1|2026-12-03|morning"] });
  assertEquals((await (await call(deps)).json()).sent, []);
  assertEquals(pushes.length, 0);
});

Deno.test("every run is recorded, with the first error if there was one", async () => {
  const { deps, runs } = setup({ now: TUESDAY_0705 });
  await call(deps);
  assertEquals(runs, [{ sent: 1, error: null }]);
  const failing = setup({ now: TUESDAY_0705, failLoad: true });
  assertEquals((await call(failing.deps)).status, 200);
  assertEquals(failing.runs.length, 1);
  assertEquals(failing.runs[0].sent, 0);
  assertEquals(failing.runs[0].error, "digest failed");
  // The raw error message is never stored in the shared status row, only the category.
  assertEquals(failing.runs[0].error?.includes("db down"), false);
});

Deno.test("a run is still answered when recording it fails", async () => {
  const { deps } = setup({ now: TUESDAY_0705 });
  const broken = { ...deps, store: { ...deps.store, recordRun: () => Promise.reject(new Error("no table")) } };
  assertEquals((await call(broken)).status, 200);
});

Deno.test("a call that never answers is given up on", async () => {
  const never = new Promise<number>(() => {});
  let message = "";
  try {
    await withTimeout(never, 20, "loadFamilyData");
  } catch (error) {
    message = (error as Error).message;
  }
  assertEquals(message, "loadFamilyData timed out after 20 ms");
  assertEquals(await withTimeout(Promise.resolve(7), 20, "quick"), 7);
});

Deno.test("a stuck database call becomes an error and the run goes on", async () => {
  const { deps, runs } = setup({ now: TUESDAY_0705 });
  const stuck = { ...deps.store, loadFamilyData: () => new Promise<FamilyData>(() => {}) };
  const limited = { ...deps, store: withTimeouts(stuck, 20) };
  assertEquals((await call(limited)).status, 200);
  assertEquals(runs.length, 1);
  assertEquals(runs[0].sent, 0);
  // Only the category is stored, never the raw message (here the timeout detail).
  assertEquals(runs[0].error, "digest failed");
});

// Entries are announced at any time of day, so these use a time outside every slot.
const QUIET = "2026-12-01T10:30:00Z";
const newEvent: NewEntry = {
  kind: "event", title: "Dentist", date: "2026-12-03", time: "09:30:00", assignee: null, author: "u-sam",
};

Deno.test("a new entry is told to the other person only, and the place in the log is kept", async () => {
  const { deps, pushes, tokenUsers, cursors } = setup({
    now: QUIET, entries: [newEvent], userTokens: { "u-alex": ["alex-phone"], "u-sam": ["sam-phone"] },
  });
  const body = await (await call(deps)).json();
  assertEquals(body.sent, ["entries"]);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].tokens, ["alex-phone"]);
  assertEquals(pushes[0].message.title, "🆕 Neuer Termin von Sam");
  assertEquals(tokenUsers.includes("u-sam"), false, "the author is not asked about at all");
  assertEquals(cursors, [42]);
});

Deno.test("an entry that somebody makes for themselves is told to the other person too", async () => {
  const { deps, pushes, cursors } = setup({
    now: QUIET, entries: [{ ...newEvent, assignee: "u-sam" }], userTokens: { "u-alex": ["alex-phone"], "u-sam": ["sam-phone"] },
  });
  assertEquals((await (await call(deps)).json()).sent, ["entries"]);
  assertEquals(pushes.map((p) => p.tokens), [["alex-phone"]]);
  assertEquals(cursors, [42]);
});

Deno.test("cancelling one's own appointment tells nobody but still moves the place in the log", async () => {
  const { deps, pushes, cursors } = setup({
    now: QUIET, entries: [{ ...newEvent, kind: "cancel", assignee: "u-sam" }],
    userTokens: { "u-alex": ["alex-phone"], "u-sam": ["sam-phone"] },
  });
  assertEquals((await (await call(deps)).json()).sent, []);
  assertEquals(pushes.length, 0);
  assertEquals(cursors, [42]);
});

Deno.test("cancelling the appointment of the other person tells that person", async () => {
  const { deps, pushes } = setup({
    now: QUIET, entries: [{ ...newEvent, kind: "cancel", assignee: "u-alex" }],
    userTokens: { "u-alex": ["alex-phone"], "u-sam": ["sam-phone"] },
  });
  assertEquals((await (await call(deps)).json()).sent, ["entries"]);
  assertEquals(pushes.map((p) => p.tokens), [["alex-phone"]]);
  assertEquals(pushes[0].message.title, "🚫 Termin fällt aus von Sam");
});

Deno.test("each phone gets the new entry in its own language, also two phones of one person", async () => {
  const { deps, pushes } = setup({
    now: QUIET, entries: [newEvent],
    userTokens: { "u-alex": ["alex-en", "alex-de"], "u-sam": ["sam-phone"] },
    languages: { "alex-en": "en" },
  });
  assertEquals((await (await call(deps)).json()).sent, ["entries"]);
  const byTokens = Object.fromEntries(pushes.map((p) => [p.tokens.join(","), p.message.title]));
  assertEquals(byTokens, { "alex-en": "🆕 New appointment from Sam", "alex-de": "🆕 Neuer Termin von Sam" });
});

Deno.test("an older store that does not know languages sends German", async () => {
  const { deps, pushes } = setup({ now: QUIET, entries: [newEvent], userTokens: { "u-alex": ["alex-phone"] } });
  delete (deps.store as Partial<typeof deps.store>).loadDeviceLanguages;
  await call(deps);
  assertEquals(pushes.map((p) => p.message.title), ["🆕 Neuer Termin von Sam"]);
});

Deno.test("a failing language look-up still sends the push, in German", async () => {
  const { deps, pushes } = setup({ now: QUIET, entries: [newEvent], userTokens: { "u-alex": ["alex-phone"] } });
  deps.store.loadDeviceLanguages = () => Promise.reject(new Error("db down"));
  await call(deps);
  assertEquals(pushes.map((p) => p.message.title), ["🆕 Neuer Termin von Sam"]);
});

Deno.test("nothing new in the log means no push and no change of the place", async () => {
  const { deps, pushes, cursors } = setup({ now: QUIET });
  await call(deps);
  assertEquals(pushes.length, 0);
  assertEquals(cursors, []);
});

Deno.test("a person without a phone is skipped quietly", async () => {
  const { deps, pushes, cursors } = setup({ now: QUIET, entries: [newEvent], userTokens: {} });
  assertEquals((await (await call(deps)).json()).sent, []);
  assertEquals(pushes.length, 0);
  assertEquals(cursors, [42]);
});

// 2026-12-01 09:05 in Berlin. The recap is due on the 1st at 9:00.
const FIRST_0905 = "2026-12-01T08:05:00Z";

Deno.test("on the 1st at nine the recap of last month goes to the whole family, once", async () => {
  const recap = { finished: [{ assignee: "Alex" }, { assignee: "Sam" }, { assignee: "Sam" }], open: 2 };
  const { deps, pushes, recapMonths } = setup({ now: FIRST_0905, recap });
  await call(deps);
  const sent = pushes.filter((push) => push.message.title === "Rückblick November");
  assertEquals(sent.length, 1);
  assertEquals(sent[0].message.body, "3 Aufgaben erledigt (Sam 2, Alex 1), 2 noch offen.");
  assertEquals(recapMonths, ["November"]);
  await call(deps);
  assertEquals(pushes.filter((push) => push.message.title === "Rückblick November").length, 1);
});

Deno.test("no recap on other days or before nine", async () => {
  const recap = { finished: [{ assignee: "Alex" }], open: 0 };
  const other = setup({ now: "2026-12-02T08:05:00Z", recap });
  await call(other.deps);
  assertEquals(other.recapMonths, []);
  const early = setup({ now: "2026-12-01T07:30:00Z", recap });
  await call(early.deps);
  assertEquals(early.recapMonths, []);
});

Deno.test("a month without finished tasks sends no recap", async () => {
  const { deps, pushes } = setup({ now: FIRST_0905, recap: { finished: [], open: 3 } });
  await call(deps);
  assertEquals(pushes.filter((push) => push.message.title.startsWith("Rückblick")).length, 0);
});

// Push settings per person: whoever switched a kind off does not get it, the others still do.
const BOTH_PHONES = {
  tokens: ["alex-phone", "sam-phone"],
  userTokens: { "u-alex": ["alex-phone"], "u-sam": ["sam-phone"] },
};

Deno.test("the morning list skips the person who switched it off", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705, ...BOTH_PHONES, optedOut: { morning: ["u-sam"] } });
  assertEquals((await (await call(deps)).json()).sent, ["morning"]);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].tokens, ["alex-phone"]);
});

Deno.test("switching the evening off does not touch the morning list", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705, ...BOTH_PHONES, optedOut: { evening: ["u-sam"] } });
  await call(deps);
  assertEquals(pushes[0].tokens, ["alex-phone", "sam-phone"]);
});

Deno.test("the evening look ahead skips the person who switched it off", async () => {
  const { deps, pushes } = setup({
    now: "2026-12-02T18:02:00Z", ...BOTH_PHONES, optedOut: { evening: ["u-alex"] },
  });
  await call(deps);
  assertEquals(pushes[0].tokens, ["sam-phone"]);
});

Deno.test("the Sunday look at the week follows the evening switch", async () => {
  const { deps, pushes } = setup({
    now: "2026-12-06T18:02:00Z", data: openPickupData, ...BOTH_PHONES, optedOut: { evening: ["u-alex"] },
  });
  await call(deps);
  assertEquals(pushes[0].tokens, ["sam-phone"]);
  assertEquals(pushes[0].message.title.includes("Woche"), true);
});

Deno.test("when everybody switched the morning off nothing is sent, and the slot is still used up", async () => {
  const { deps, pushes, claimed } = setup({
    now: TUESDAY_0705, ...BOTH_PHONES, optedOut: { morning: ["u-alex", "u-sam"] },
  });
  assertEquals((await (await call(deps)).json()).sent, ["morning"]);
  assertEquals(pushes.length, 0);
  assertEquals(claimed.has("f1|2026-12-01|morning"), true);
});

Deno.test("the pickup reminder is not sent to a driver who switched it off", async () => {
  const { deps, pushes } = setup({
    now: THURSDAY_1540, data: pickupData, userTokens: { "u-sam": ["sam-phone"] }, optedOut: { pickup: ["u-sam"] },
  });
  assertEquals((await (await call(deps)).json()).sent, ["pickup"]);
  assertEquals(pushes.length, 0);
});

Deno.test("the pickup switch does not stop the morning list of the same person", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705, ...BOTH_PHONES, optedOut: { pickup: ["u-sam"] } });
  await call(deps);
  assertEquals(pushes[0].tokens, ["alex-phone", "sam-phone"]);
});

Deno.test("the nudge at leaving follows the pickup switch", async () => {
  const noted: FamilyData = {
    ...emptyData,
    children: [{
      ...pickupData.children[0], pickupNotes: [{ weekday: 4, validFrom: "2026-09-01", note: "Ballet bag" }],
    }],
  };
  const { deps, pushes } = setup({
    now: "2026-12-03T06:30:00Z", data: noted, claimed: ["f1|2026-12-03|morning"], ...BOTH_PHONES,
    optedOut: { pickup: ["u-alex"] },
  });
  assertEquals((await (await call(deps)).json()).sent, ["leave"]);
  assertEquals(pushes[0].tokens, ["sam-phone"]);
});

Deno.test("a person who switched entries off is not told about new entries, but the log moves on", async () => {
  const { deps, pushes, cursors } = setup({
    now: QUIET, entries: [newEvent], ...BOTH_PHONES, optedOut: { entries: ["u-alex"] },
  });
  assertEquals((await (await call(deps)).json()).sent, []);
  assertEquals(pushes.length, 0);
  assertEquals(cursors, [42]);
});

Deno.test("the monthly recap skips the person who switched it off", async () => {
  const recap = { finished: [{ assignee: "Alex" }], open: 1 };
  const { deps, pushes } = setup({ now: FIRST_0905, recap, ...BOTH_PHONES, optedOut: { recap: ["u-sam"] } });
  await call(deps);
  const sent = pushes.filter((push) => push.message.title === "Rückblick November");
  assertEquals(sent.length, 1);
  assertEquals(sent[0].tokens, ["alex-phone"]);
});

Deno.test("nobody switched anything off: everything goes to everybody as before", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705, ...BOTH_PHONES });
  await call(deps);
  assertEquals(pushes[0].tokens, ["alex-phone", "sam-phone"]);
});

// ---- Weather in the morning and evening push ----

/** A day with dry weather, rain from `rainFrom` on if given. */
function weatherDay(rainFrom?: number): DayWeather {
  const hours: Hour[] = Array.from({ length: 24 }, (_, hour) => ({
    hour,
    tempC: 6,
    rainMm: rainFrom !== undefined && hour === rainFrom ? 2 : 0,
    rainChance: rainFrom !== undefined && hour === rainFrom ? 90 : 0,
  }));
  return { minC: 4, maxC: 8, hours };
}

const HOME = [{ name: "Zuhause", search: "Musterstadt" }, { name: "Schule", search: "Beispielburg" }];

Deno.test("the morning push says if it rains at home, and tells to take a rain jacket", async () => {
  const { deps, pushes, weatherAsked } = setup({
    now: TUESDAY_0705,
    places: HOME,
    weather: { Musterstadt: weatherDay(14) },
  });
  await call(deps);
  assertEquals(weatherAsked, ["Musterstadt|2026-12-01"]);
  assertEquals(pushes[0].message.body.includes("☔ 4° bis 8°, Regen ab 14 Uhr – Regenjacke mitgeben"), true);
});

Deno.test("the evening push gives the weather of tomorrow", async () => {
  const { deps, pushes, weatherAsked } = setup({
    now: "2026-12-01T18:05:00Z", // Tuesday 19:05 in Berlin
    places: HOME,
    weather: { Musterstadt: weatherDay() },
  });
  await call(deps);
  assertEquals(weatherAsked, ["Musterstadt|2026-12-02"]);
  assertEquals(pushes[0].message.body.includes("🌤️ 4° bis 8°, trocken"), true);
});

Deno.test("a family without a place called Zuhause gets the push without weather and without asking the service", async () => {
  const { deps, pushes, weatherAsked } = setup({
    now: TUESDAY_0705,
    places: [{ name: "Schule", search: "Beispielburg" }],
    weather: {},
  });
  await call(deps);
  assertEquals(weatherAsked, []);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].message.body.includes("°"), false);
});

Deno.test("when the weather service fails the push still goes out, only without weather", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705, places: HOME, weather: { Musterstadt: "fail" } });
  const answer = await (await call(deps)).json();
  assertEquals(answer.sent, ["morning"]);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].message.body.includes("°"), false);
});

Deno.test("a place that the weather service does not know gives no weather line", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705, places: HOME, weather: {} });
  await call(deps);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].message.body.includes("°"), false);
});

Deno.test("an appointment with its own place is marked when it rains there, though it is dry at home", async () => {
  const swimming = {
    title: "Schwimmen", startsOn: "2026-12-01", atTime: "15:30:00", weekdays: [], repeatUntil: null,
    skipHolidays: false, assignee: null, cashCents: null, place: "Schwimmbad Essen",
  };
  const { deps, pushes, weatherAsked } = setup({
    now: TUESDAY_0705,
    data: { ...emptyData, items: [swimming] },
    places: HOME,
    weather: { Musterstadt: weatherDay(), "Schwimmbad Essen": weatherDay(15) },
  });
  await call(deps);
  const body = pushes[0].message.body;
  assertEquals(body.includes("15:30 Schwimmen @ Schwimmbad Essen ☔"), true);
  assertEquals(body.includes("🌤️ 4° bis 8°, trocken"), true);
  assertEquals(weatherAsked.sort(), ["Musterstadt|2026-12-01", "Schwimmbad Essen|2026-12-01"]);
});

Deno.test("the weather service failing for the place of an appointment does not stop the push", async () => {
  const swimming = {
    title: "Schwimmen", startsOn: "2026-12-01", atTime: "15:30:00", weekdays: [], repeatUntil: null,
    skipHolidays: false, assignee: null, cashCents: null, place: "Schwimmbad Essen",
  };
  const { deps, pushes } = setup({
    now: TUESDAY_0705,
    data: { ...emptyData, items: [swimming] },
    places: HOME,
    weather: { Musterstadt: weatherDay(), "Schwimmbad Essen": "fail" },
  });
  const answer = await (await call(deps)).json();
  assertEquals(answer.sent, ["morning"]);
  assertEquals(pushes[0].message.body.includes("15:30 Schwimmen @ Schwimmbad Essen"), true);
  assertEquals(pushes[0].message.body.includes("☔"), false);
});

// ---- Reminder an hour before an appointment ----

const SAM_DENTIST = {
  id: "i-dentist", title: "Zahnarzt", startsOn: "2026-12-01", atTime: "16:00:00", weekdays: [], repeatUntil: null,
  skipHolidays: false, assignee: "Sam", assigneeId: "u-sam", cashCents: null,
};
// Tuesday 15:05 in Berlin, 55 minutes before the appointment
const TUESDAY_1505 = "2026-12-01T14:05:00Z";

Deno.test("the person an appointment is for gets the push an hour before, and nobody else", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1505,
    data: { ...emptyData, items: [SAM_DENTIST] },
    userTokens: { "u-sam": ["sam-phone"], "u-alex": ["alex-phone"] },
  });
  const answer = await (await call(deps)).json();
  assertEquals(answer.sent, ["event"]);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].tokens, ["sam-phone"]);
  assertEquals(pushes[0].message.title, "⏰ Gleich: Zahnarzt");
});

Deno.test("an appointment for everybody reaches both phones", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1505,
    data: { ...emptyData, items: [{ ...SAM_DENTIST, assignee: null, assigneeId: null }] },
    tokens: ["sam-phone", "alex-phone"],
  });
  await call(deps);
  assertEquals(pushes[0].tokens, ["sam-phone", "alex-phone"]);
});

Deno.test("the reminder is sent only once, however often the timer calls", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_1505, data: { ...emptyData, items: [SAM_DENTIST] }, tokens: ["t1"] });
  await call(deps);
  await call(deps);
  assertEquals(pushes.length, 1);
});

Deno.test("somebody who switched the appointment reminders off gets none, the others still do", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1505,
    data: { ...emptyData, items: [{ ...SAM_DENTIST, assignee: null, assigneeId: null }] },
    userTokens: { "u-sam": ["sam-phone"], "u-alex": ["alex-phone"] },
    tokens: ["sam-phone", "alex-phone"],
    optedOut: { events: ["u-sam"] },
  });
  await call(deps);
  assertEquals(pushes[0].tokens, ["alex-phone"]);
});

Deno.test("an appointment for one person who switched the reminders off sends nothing", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1505,
    data: { ...emptyData, items: [SAM_DENTIST] },
    userTokens: { "u-sam": ["sam-phone"] },
    optedOut: { events: ["u-sam"] },
  });
  await call(deps);
  assertEquals(pushes.length, 0);
});

Deno.test("more than an hour before, nothing is sent", async () => {
  const { deps, pushes } = setup({
    now: "2026-12-01T13:30:00Z", // 14:30 in Berlin
    data: { ...emptyData, items: [SAM_DENTIST] },
    userTokens: { "u-sam": ["sam-phone"] },
  });
  await call(deps);
  assertEquals(pushes.length, 0);
});

// ---- Weather in the Sunday push ----

const SUNDAY_1905 = "2026-12-06T18:05:00Z";

Deno.test("the Sunday push tells which days of the week bring rain", async () => {
  const { deps, pushes, weatherAsked } = setup({
    now: SUNDAY_1905,
    data: openPickupData,
    places: HOME,
    weather: { Musterstadt: weatherDay(14) },
  });
  await call(deps);
  assertEquals(pushes[0].message.title.includes("Woche"), true);
  assertEquals(pushes[0].message.body.includes("🌦️ Regen: Mo, Di, Mi, Do, Fr, Sa, So"), true);
  assertEquals(weatherAsked.length, 7);
  assertEquals(weatherAsked[0], "Musterstadt|2026-12-07");
});

Deno.test("a dry week says so in the Sunday push", async () => {
  const { deps, pushes } = setup({ now: SUNDAY_1905, data: openPickupData, places: HOME, weather: { Musterstadt: weatherDay() } });
  await call(deps);
  assertEquals(pushes[0].message.body.includes("🌤️ Die ganze Woche trocken"), true);
});

Deno.test("without a home place the Sunday push has no weather and asks nobody", async () => {
  const { deps, pushes, weatherAsked } = setup({ now: SUNDAY_1905, data: openPickupData, places: [], weather: {} });
  await call(deps);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].message.body.includes("Wetter") || pushes[0].message.body.includes("Regen:"), false);
  assertEquals(weatherAsked, []);
});

Deno.test("a failing weather service does not stop the Sunday push", async () => {
  const { deps, pushes } = setup({ now: SUNDAY_1905, data: openPickupData, places: HOME, weather: { Musterstadt: "fail" } });
  const answer = await (await call(deps)).json();
  assertEquals(answer.sent, ["evening"]);
  assertEquals(pushes[0].message.body.includes("🌦️"), false);
  assertEquals(pushes[0].message.body.includes("🌤️"), false);
});

// ---- Task reminder the day before ----

const TUESDAY_1805 = "2026-12-01T17:05:00Z"; // 18:05 in Berlin
const SAM_TASK = {
  id: "t-1", title: "Steuer abgeben", assignee: "Sam", assigneeId: "u-sam", dueOn: "2026-12-02", dueTime: null,
  cashCents: null,
};

Deno.test("the evening before a task is due, its person gets a reminder", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [SAM_TASK] },
    userTokens: { "u-sam": ["sam-phone"] },
  });
  const answer = await (await call(deps)).json();
  assertEquals(answer.sent, ["task"]);
  assertEquals(pushes[0].tokens, ["sam-phone"]);
  assertEquals(pushes[0].message.title, "📋 Steuer abgeben");
});

Deno.test("a task that is overdue gets a reminder in the evening, to its person", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [{ ...SAM_TASK, dueOn: "2026-11-30" }] },
    userTokens: { "u-sam": ["sam-phone"] },
  });
  const answer = await (await call(deps)).json();
  assertEquals(answer.sent, ["task"]);
  assertEquals(pushes[0].tokens, ["sam-phone"]);
  assertEquals(pushes[0].message.title, "⚠️ Steuer abgeben");
  assertEquals(pushes[0].message.body, "Seit gestern überfällig");
});

Deno.test("the overdue reminder is sent only once a day, and not after three days", async () => {
  const once = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [{ ...SAM_TASK, dueOn: "2026-11-30" }] },
    userTokens: { "u-sam": ["sam-phone"] },
  });
  await call(once.deps);
  await call(once.deps);
  assertEquals(once.pushes.length, 1);
  const old = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [{ ...SAM_TASK, dueOn: "2026-11-27" }] },
    userTokens: { "u-sam": ["sam-phone"] },
  });
  await call(old.deps);
  assertEquals(old.pushes.length, 0);
});

Deno.test("the task reminder is sent only once, however often the timer calls", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [SAM_TASK] },
    userTokens: { "u-sam": ["sam-phone"] },
  });
  await call(deps);
  await call(deps);
  assertEquals(pushes.length, 1);
});

Deno.test("somebody who switched the task reminders off gets none", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [SAM_TASK] },
    userTokens: { "u-sam": ["sam-phone"] },
    optedOut: { tasks: ["u-sam"] },
  });
  await call(deps);
  assertEquals(pushes.length, 0);
});

Deno.test("a task for everybody reaches the others when one has switched the reminders off", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [{ ...SAM_TASK, assignee: null, assigneeId: null }] },
    tokens: ["sam-phone", "alex-phone"],
    userTokens: { "u-sam": ["sam-phone"], "u-alex": ["alex-phone"] },
    optedOut: { tasks: ["u-sam"] },
  });
  await call(deps);
  assertEquals(pushes[0].tokens, ["alex-phone"]);
});

Deno.test("a task that is not due tomorrow sends nothing", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_1805,
    data: { ...emptyData, tasks: [{ ...SAM_TASK, dueOn: "2026-12-03" }] },
    userTokens: { "u-sam": ["sam-phone"] },
  });
  await call(deps);
  assertEquals(pushes.length, 0);
});

// "On a birthday, and a week before, I get a push at half past eight." 2026-12-01 is a Tuesday.
const TUESDAY_0835 = "2026-12-01T07:35:00Z"; // 08:35 in Berlin
const ANNA: Occasion = {
  id: "00000000-0000-0000-0000-00000000d001", name: "Anna Test", kind: "birthday", month: 12, day: 8, year: 1980,
  remindDays: 7,
};
const occasionPushes = (pushes: { tokens: string[]; message: PushMessage }[]) => pushes.filter((p) => p.message.title.includes("Anna Test"));

Deno.test("a week before a birthday the family gets a reminder", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0835, occasions: [ANNA] });
  const answer = await (await call(deps)).json();
  assertEquals(answer.sent.includes("occasion"), true);
  assertEquals(occasionPushes(pushes).length, 1);
  assertEquals(occasionPushes(pushes)[0].message.title, "🎂 Anna Test");
  assertEquals(occasionPushes(pushes)[0].message.body, "In 7 Tagen Geburtstag, 46 Jahre");
});

Deno.test("the occasion reminder is sent only once, however often the timer calls", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0835, occasions: [ANNA] });
  await call(deps);
  await call(deps);
  assertEquals(occasionPushes(pushes).length, 1);
});

Deno.test("somebody who switched the occasion reminders off gets none", async () => {
  const { deps, pushes } = setup({
    now: TUESDAY_0835,
    occasions: [ANNA],
    tokens: ["sam-phone", "alex-phone"],
    userTokens: { "u-sam": ["sam-phone"], "u-alex": ["alex-phone"] },
    optedOut: { occasions: ["u-sam"] },
  });
  await call(deps);
  assertEquals(occasionPushes(pushes)[0].tokens, ["alex-phone"]);
});

Deno.test("an occasion that is neither today nor on its reminder day sends nothing", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0835, occasions: [{ ...ANNA, day: 9 }] });
  await call(deps);
  assertEquals(occasionPushes(pushes).length, 0);
});

Deno.test("a store without occasions (before their migration) just sends no occasion reminder", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0835 });
  delete (deps.store as { loadOccasions?: unknown }).loadOccasions;
  await call(deps);
  assertEquals(occasionPushes(pushes).length, 0);
});

// Per person: "I want to hear about birthdays 14 days ahead, my wife only 3 days ahead."
Deno.test("each person is reminded the number of days before that they chose", async () => {
  const sam = { ...ANNA, remindDays: 7 };
  const { deps, pushes } = setup({
    now: "2026-12-01T07:35:00Z",
    occasions: [{ ...sam, day: 8 }],
    tokens: ["sam-phone", "alex-phone"],
    userTokens: { "u-sam": ["sam-phone"], "u-alex": ["alex-phone"] },
    occasionDays: { "u-alex": 3 },
  });
  await call(deps);
  // On the 1st the occasion is 7 days away: Sam (no wish, the occasion says 7) gets it, Alex (3 days) not yet.
  assertEquals(occasionPushes(pushes).length, 1);
  assertEquals(occasionPushes(pushes)[0].tokens, ["sam-phone"]);
});

Deno.test("a person with an own number is reminded on that day", async () => {
  const { deps, pushes } = setup({
    now: "2026-12-05T07:35:00Z", // 3 days before the 8th
    occasions: [ANNA],
    tokens: ["sam-phone", "alex-phone"],
    userTokens: { "u-sam": ["sam-phone"], "u-alex": ["alex-phone"] },
    occasionDays: { "u-alex": 3 },
  });
  await call(deps);
  assertEquals(occasionPushes(pushes)[0].tokens, ["alex-phone"]);
});

Deno.test("on the day itself everybody gets the reminder, whatever they chose", async () => {
  const { deps, pushes } = setup({
    now: "2026-12-08T07:35:00Z",
    occasions: [ANNA],
    tokens: ["sam-phone", "alex-phone"],
    userTokens: { "u-sam": ["sam-phone"], "u-alex": ["alex-phone"] },
    occasionDays: { "u-alex": 3 },
  });
  await call(deps);
  assertEquals(occasionPushes(pushes)[0].tokens.sort(), ["alex-phone", "sam-phone"]);
});

// The gift task: made once a week before (or at the reminder, if that is earlier).
const GIFT = { ...ANNA, giftTask: true, giftTaskYear: null };

Deno.test("an occasion with a gift task gets the task a week before, once", async () => {
  const { deps, tasksAdded } = setup({ now: "2026-12-01T07:35:00Z", occasions: [GIFT] });
  await call(deps);
  await call(deps);
  assertEquals(tasksAdded, [{ title: "🎁 Geschenk: Anna Test", dueOn: "2026-12-08" }]);
});

Deno.test("the gift task is English only if every phone of the family is English", async () => {
  const english = setup({
    now: "2026-12-01T07:35:00Z", occasions: [GIFT], tokens: ["a-en", "b-en"], languages: { "a-en": "en", "b-en": "en" },
  });
  await call(english.deps);
  assertEquals(english.tasksAdded, [{ title: "🎁 Gift: Anna Test", dueOn: "2026-12-08" }]);
  const mixed = setup({
    now: "2026-12-01T07:35:00Z", occasions: [GIFT], tokens: ["a-en", "b-de"], languages: { "a-en": "en" },
  });
  await call(mixed.deps);
  assertEquals(mixed.tasksAdded, [{ title: "🎁 Geschenk: Anna Test", dueOn: "2026-12-08" }]);
  const nobody = setup({ now: "2026-12-01T07:35:00Z", occasions: [GIFT], tokens: [] });
  await call(nobody.deps);
  assertEquals(nobody.tasksAdded, [{ title: "🎁 Geschenk: Anna Test", dueOn: "2026-12-08" }]);
});

Deno.test("no gift task is made before the week, without the wish, or for a day of remembrance", async () => {
  const early = setup({ now: "2026-11-30T07:35:00Z", occasions: [GIFT] });
  await call(early.deps);
  assertEquals(early.tasksAdded, []);
  const without = setup({ now: "2026-12-01T07:35:00Z", occasions: [ANNA] });
  await call(without.deps);
  assertEquals(without.tasksAdded, []);
  const quiet = setup({ now: "2026-12-01T07:35:00Z", occasions: [{ ...GIFT, kind: "deathday" }] });
  await call(quiet.deps);
  assertEquals(quiet.tasksAdded, []);
});

Deno.test("the gift task of this year is not made again once it was made", async () => {
  const { deps, tasksAdded } = setup({
    now: "2026-12-03T07:35:00Z",
    occasions: [{ ...GIFT, giftTaskYear: 2026 }],
  });
  await call(deps);
  assertEquals(tasksAdded, []);
});

Deno.test("a gift task that could not be made is tried again the next time", async () => {
  const failing = setup({ now: "2026-12-01T07:35:00Z", occasions: [GIFT], failAddTask: true });
  const answer = await (await call(failing.deps)).json();
  assertEquals(answer.sent.includes("gift-task"), false);
  assertEquals(failing.tasksAdded, []);
});

Deno.test("the Sunday outlook names the occasions of the coming week", async () => {
  // 2026-12-06 is a Sunday; the evening push looks at Monday 7th to Sunday 13th.
  const { deps, pushes } = setup({ now: "2026-12-06T18:02:00Z", occasions: [ANNA] });
  await call(deps);
  const week = pushes.find((p) => p.message.body.includes("Anna Test"));
  assertEquals(week?.message.body.includes("🎂 Anna Test: Di"), true);
});

Deno.test("the Sunday push holds the family council and the look back at the week", async () => {
  // 2026-12-06 is a Sunday.
  const { deps, pushes } = setup({
    now: "2026-12-06T18:02:00Z",
    suggestions: 2,
    recap: { finished: [{ assignee: "Sam" }, { assignee: null }, { assignee: "Alex" }], open: 4 },
  });
  await call(deps);
  const body = pushes.map((p) => p.message.body).join("\n");
  assertEquals(body.includes("🗒️ Familienrat: 2 Vorschläge offen"), true);
  assertEquals(body.includes("🌼 Diese Woche: 3 Aufgaben erledigt. Danke euch!"), true);
  assertEquals(body.includes("Sam"), false, "the look back names nobody");
});

Deno.test("an evening that is not Sunday has neither of the two lines", async () => {
  const { deps, pushes } = setup({ now: "2026-12-03T18:02:00Z", suggestions: 2, recap: { finished: [{ assignee: "Sam" }], open: 1 } });
  await call(deps);
  const body = pushes.map((p) => p.message.body).join("\n");
  assertEquals(body.includes("Familienrat"), false);
  assertEquals(body.includes("Diese Woche"), false);
});

Deno.test("the Sunday push still goes out when the extra data cannot be read", async () => {
  const { deps, pushes } = setup({ now: "2026-12-06T18:02:00Z" });
  deps.store.countSuggestions = () => Promise.reject(new Error("db down"));
  const original = deps.store.loadRecapData;
  deps.store.loadRecapData = (family, month) =>
    month.name === "Woche" ? Promise.reject(new Error("db down")) : original(family, month);
  await call(deps);
  assertEquals(pushes.length > 0, true);
  assertEquals(pushes.some((p) => p.message.body.includes("Familienrat")), false);
});

Deno.test("a quiet Sunday without suggestions, overdue tasks or finished tasks has no extra lines", async () => {
  const { deps, pushes } = setup({ now: "2026-12-06T18:02:00Z" });
  await call(deps);
  const body = pushes.map((p) => p.message.body).join("\n");
  assertEquals(body.includes("Familienrat"), false);
  assertEquals(body.includes("Diese Woche"), false);
});

Deno.test("two families are kept apart: no family's push reaches the other family's phones", async () => {
  // The run handles every family in turn. Each family's phones must get that family's push and no other's,
  // and each family's morning slot is reserved on its own, so one family can never block or reach the other.
  const { deps, pushes, claimed } = setup({ now: TUESDAY_0705 });
  deps.store.loadFamilyIds = () => Promise.resolve(["f1", "f2"]);
  deps.store.loadDeviceTokens = (family: string) => Promise.resolve([`${family}-phone`]);
  await call(deps);

  assertEquals(pushes.filter((p) => p.tokens.includes("f1-phone")).length, 1, "family f1 gets exactly one push");
  assertEquals(pushes.filter((p) => p.tokens.includes("f2-phone")).length, 1, "family f2 gets exactly one push");
  for (const push of pushes) {
    assertEquals(
      push.tokens.includes("f1-phone") && push.tokens.includes("f2-phone"),
      false,
      "no single push mixes the phones of two families",
    );
  }
  assertEquals(claimed.has("f1|2026-12-01|morning"), true, "f1's morning slot is reserved on its own");
  assertEquals(claimed.has("f2|2026-12-01|morning"), true, "f2's morning slot is reserved on its own");
});

Deno.test("the pickup reminder reaches an English phone in English and a German phone in German", async () => {
  const { deps, pushes } = setup({
    now: THURSDAY_1540, data: pickupData, userTokens: { "u-sam": ["sam-en", "sam-de"] }, languages: { "sam-en": "en" },
  });
  await call(deps);
  const byPhone = Object.fromEntries(pushes.map((push) => [push.tokens.join(","), push.message.title]));
  assertEquals(byPhone, { "sam-en": "🚗 Time to leave", "sam-de": "🚗 Zeit zum Losfahren" });
  assertEquals(pushes.every((push) => push.message.day === "2026-12-03"), true);
});

Deno.test("the monthly recap is sent in English to English phones only", async () => {
  const recap = { finished: [{ assignee: "Alex" }, { assignee: "Sam" }, { assignee: "Sam" }], open: 2 };
  const { deps, pushes } = setup({
    now: FIRST_0905, recap, tokens: ["alex-en", "sam-de"], languages: { "alex-en": "en" },
  });
  await call(deps);
  const titles = pushes.filter((push) => /Recap|Rückblick/.test(push.message.title))
    .map((push) => `${push.tokens.join(",")}: ${push.message.title}`).sort();
  assertEquals(titles, ["alex-en: Recap November", "sam-de: Rückblick November"]);
});

Deno.test("the morning push reaches an English phone in English and a German phone in German, on the same day", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705, tokens: ["phone-en", "phone-de"], languages: { "phone-en": "en" } });
  assertEquals((await (await call(deps)).json()).sent, ["morning"]);
  const byPhone = Object.fromEntries(pushes.map((push) => [push.tokens.join(","), push.message]));
  assertEquals(byPhone["phone-en"].title, "☀️ Good morning! Here's today");
  assertEquals(byPhone["phone-de"].title, "☀️ Guten Morgen! Das steht heute an");
  assertEquals(pushes.every((push) => push.message.day === "2026-12-01"), true);
});

Deno.test("the Sunday push looks at the week in English for an English phone", async () => {
  const { deps, pushes } = setup({
    now: "2026-12-06T18:02:00Z", data: openPickupData, tokens: ["phone-en", "phone-de"], languages: { "phone-en": "en" },
  });
  assertEquals((await (await call(deps)).json()).sent, ["evening"]);
  const byPhone = Object.fromEntries(pushes.map((push) => [push.tokens.join(","), push.message]));
  assertEquals(byPhone["phone-en"].title, "📅 The week at a glance");
  assertEquals(byPhone["phone-de"].title, "📅 Die Woche im Überblick");
  assertEquals(byPhone["phone-en"].day, "2026-12-07");
  assertEquals(byPhone["phone-en"].badge, byPhone["phone-de"].badge);
});

Deno.test("a morning push without a language look-up is German, and one failing look-up does not stop it", async () => {
  const { deps, pushes } = setup({ now: TUESDAY_0705 });
  deps.store.loadDeviceLanguages = () => Promise.reject(new Error("db down"));
  await call(deps);
  assertEquals(pushes.map((push) => push.message.title), ["☀️ Guten Morgen! Das steht heute an"]);
});

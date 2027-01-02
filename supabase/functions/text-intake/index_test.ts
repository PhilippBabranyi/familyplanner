// Run with: TEXT_INTAKE_TEST=1 deno test --allow-env supabase/functions/text-intake
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { type Analyzer, fallbackSuggestion, type Suggestion } from "../_shared/analyze.ts";
import type { PushMessage } from "../_shared/push.ts";
import {
  type Dependencies,
  handleRequest,
  MAX_IMAGE_BODY_BYTES,
  MAX_TEXT_CHARS,
  type NewRow,
  type Person,
  type Store,
} from "./index.ts";

const alex: Person = { userId: "u-alex", familyId: "f1" };
const task: Suggestion = {
  kind: "task", title: "Sportsachen mitbringen", date: "2026-12-11", time: null, amount: null, currency: null,
  summary: "Am Freitag Sportsachen mitbringen.",
};

function setup(
  options: {
    person?: Person | null;
    suggestions?: Suggestion[];
    failAnalysis?: boolean;
    recent?: number;
    phones?: string[];
    open?: number;
    failPush?: boolean;
    invalid?: string[];
  } = {},
) {
  const pushes: { tokens: string[]; message: PushMessage }[] = [];
  const phonesAskedFor: string[] = [];
  const deleted: string[] = [];
  const saved: NewRow[] = [];
  const analyzed: {
    body: string;
    context: string;
    today: string;
    image?: { mediaType: string; data: string };
    language?: string;
  }[] = [];
  const tokens: string[] = [];
  const store: Store = {
    authenticate: (token) => {
      tokens.push(token);
      return Promise.resolve(options.person === undefined ? alex : options.person);
    },
    countRecent: () => Promise.resolve(options.recent ?? 0),
    loadContext: () => Promise.resolve("Kim is in class 4B"),
    loadAppointments: () => Promise.resolve([]),
    saveItems: (rows) => {
      saved.push(...rows);
      return Promise.resolve(rows.length);
    },
    loadDeviceTokens: (userId) => {
      phonesAskedFor.push(userId);
      return Promise.resolve(options.phones ?? ["phone-of-alex"]);
    },
    deleteDeviceTokens: (tokens) => {
      deleted.push(...tokens);
      return Promise.resolve();
    },
    countOpenSuggestions: () => Promise.resolve(options.open ?? 3),
  };
  const analyze: Analyzer = (input) => {
    analyzed.push({
      body: input.body,
      context: input.context,
      today: input.today,
      image: input.image,
      language: input.language,
    });
    if (options.failAnalysis) return Promise.reject(new Error("api down"));
    return Promise.resolve(options.suggestions ?? [task]);
  };
  const push = (phones: string[], message: PushMessage) => {
    if (options.failPush) return Promise.reject(new Error("apns down"));
    pushes.push({ tokens: phones, message });
    return Promise.resolve({ invalid: options.invalid ?? [] });
  };
  const deps: Dependencies = {
    store,
    analyze,
    push,
    today: () => "2026-12-04",
    now: () => new Date("2026-12-04T20:00:00Z"),
  };
  return { deps, saved, analyzed, tokens, pushes, phonesAskedFor, deleted };
}

const call = (deps: Dependencies, body: unknown, headers: Record<string, string> = { authorization: "Bearer jwt" }) =>
  handleRequest(
    new Request("https://example.test/text-intake", {
      method: "POST",
      headers,
      body: typeof body === "string" ? body : JSON.stringify(body),
    }),
    deps,
  );

Deno.test("a call without a login is refused and nothing is analyzed", async () => {
  const { deps, analyzed } = setup();
  const response = await call(deps, { text: "Friday sports day" }, {});
  assertEquals(response.status, 401);
  assertEquals(analyzed.length, 0);
});

Deno.test("a login that does not belong to a family member is refused", async () => {
  const { deps, analyzed, saved } = setup({ person: null });
  const response = await call(deps, { text: "Friday sports day" });
  assertEquals(response.status, 401);
  assertEquals(analyzed.length, 0);
  assertEquals(saved.length, 0);
});

Deno.test("only POST is accepted", async () => {
  const { deps } = setup();
  const response = await handleRequest(new Request("https://example.test/text-intake"), deps);
  assertEquals(response.status, 405);
});

Deno.test("an empty text or no text is refused", async () => {
  const { deps, analyzed } = setup();
  assertEquals((await call(deps, { text: "   " })).status, 400);
  assertEquals((await call(deps, {})).status, 400);
  assertEquals((await call(deps, { text: 5 })).status, 400);
  assertEquals((await call(deps, "not json")).status, 400);
  assertEquals(analyzed.length, 0);
});

Deno.test("a very long text is refused", async () => {
  const { deps, analyzed } = setup();
  const response = await call(deps, { text: "a".repeat(MAX_TEXT_CHARS + 1) });
  assertEquals(response.status, 413);
  assertEquals(analyzed.length, 0);
});

Deno.test("the pasted text is analyzed with the family context and today's date", async () => {
  const { deps, analyzed } = setup();
  await call(deps, { text: "Friday is sports day, please bring kit" });
  assertEquals(analyzed.length, 1);
  assertEquals(analyzed[0].body, "Friday is sports day, please bring kit");
  assertEquals(analyzed[0].context, "Kim is in class 4B");
  assertEquals(analyzed[0].today, "2026-12-04");
});

Deno.test("the suggestion is saved for the family of the signed-in person, not for one named in the request", async () => {
  const { deps, saved } = setup();
  const response = await call(deps, { text: "Friday sports day", familyId: "someone-elses", mailboxId: "m1" });
  assertEquals(response.status, 200);
  assertEquals((await response.json()).saved, 1);
  assertEquals(saved.length, 1);
  assertEquals(saved[0].familyId, "f1");
  assertEquals(saved[0].suggestion, task);
});

Deno.test("the text itself is never stored, only the suggestion and a short title line", async () => {
  const { deps, saved } = setup();
  const text = "Hi all, sports day on Friday.\nPlease bring your kit and a drink. Secret details follow here.";
  await call(deps, { text });
  const stored = JSON.stringify(saved);
  assertEquals(stored.includes("Secret details"), false);
  assertEquals(saved[0].subject, "Hi all, sports day on Friday.");
});

Deno.test("every suggestion of a text gets its own position", async () => {
  const second: Suggestion = { ...task, title: "Formular abgeben" };
  const { deps, saved } = setup({ suggestions: [task, second] });
  await call(deps, { text: "two things" });
  assertEquals(saved.map((row) => row.position), [0, 1]);
  assertEquals(new Set(saved.map((row) => row.messageId)).size, 1);
});

Deno.test("a text with nothing to do is not saved, and the answer says so", async () => {
  const { deps, saved } = setup({ suggestions: [fallbackSuggestion("Thanks!")] });
  const response = await call(deps, { text: "Thanks everyone!" });
  assertEquals(response.status, 200);
  const answer = await response.json();
  assertEquals(answer.saved, 0);
  assertEquals(answer.nothingToDo, true);
  assertEquals(saved.length, 0);
});

Deno.test("when the analysis fails nothing is saved and the app is told to try again", async () => {
  const { deps, saved } = setup({ failAnalysis: true });
  const response = await call(deps, { text: "Friday sports day" });
  assertEquals(response.status, 503);
  assertEquals(saved.length, 0);
});

Deno.test("too many texts in a short time are refused before the model is asked", async () => {
  const { deps, analyzed } = setup({ recent: 30 });
  const response = await call(deps, { text: "Friday sports day" });
  assertEquals(response.status, 429);
  assertEquals(analyzed.length, 0);
});

Deno.test("the answer never contains the secret token", async () => {
  const { deps, tokens } = setup();
  const response = await call(deps, { text: "Friday sports day" }, { authorization: "Bearer secret-jwt-value" });
  assertEquals(tokens, ["secret-jwt-value"]);
  assertEquals((await response.text()).includes("secret-jwt-value"), false);
  assertStringIncludes(response.headers.get("content-type") ?? "", "json");
});

Deno.test("the person who sent the text gets a push on their own phones, with the number of open suggestions", async () => {
  const { deps, pushes, phonesAskedFor } = setup({ open: 4 });
  await call(deps, { text: "Friday sports day" });
  assertEquals(phonesAskedFor, ["u-alex"]);
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].tokens, ["phone-of-alex"]);
  assertEquals(pushes[0].message.badge, 4);
  assertStringIncludes(pushes[0].message.body, "Sportsachen mitbringen");
});

Deno.test("no push when the text had nothing to do", async () => {
  const { deps, pushes } = setup({ suggestions: [fallbackSuggestion("Thanks!")] });
  await call(deps, { text: "Thanks everyone!" });
  assertEquals(pushes.length, 0);
});

Deno.test("no push when the sender has no phone registered", async () => {
  const { deps, pushes } = setup({ phones: [] });
  const response = await call(deps, { text: "Friday sports day" });
  assertEquals(response.status, 200);
  assertEquals(pushes.length, 0);
});

Deno.test("a failing push does not fail the request: the suggestion is saved and the answer says so", async () => {
  const { deps, saved } = setup({ failPush: true });
  const response = await call(deps, { text: "Friday sports day" });
  assertEquals(response.status, 200);
  assertEquals((await response.json()).saved, 1);
  assertEquals(saved.length, 1);
});

Deno.test("phones that Apple no longer accepts are forgotten", async () => {
  const { deps, deleted } = setup({ phones: ["good", "stale"], invalid: ["stale"] });
  await call(deps, { text: "Friday sports day" });
  assertEquals(deleted, ["stale"]);
});

// Photos.
const photo = { mediaType: "image/jpeg", data: "QUJDRA==" };
const gift: Suggestion = {
  kind: "task", title: "Geschenk besorgen", date: "2026-12-12", time: null, amount: null, currency: null,
  summary: "Geburtstag am 15.12.",
};
const party: Suggestion = {
  kind: "event", title: "Geburtstag", date: "2026-12-15", time: "15:00", amount: null, currency: null,
  summary: "Einladung zum Geburtstag.",
};

Deno.test("a photo goes to the analysis and the suggestions are saved as coming from a photo", async () => {
  const { deps, analyzed, saved } = setup({ suggestions: [party, gift] });
  const response = await call(deps, { image: photo });
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { saved: 2, nothingToDo: false });
  assertEquals(analyzed[0].image, photo);
  assertEquals(analyzed[0].body, "");
  assertEquals(saved.map((row) => row.suggestion.title), ["Geburtstag", "Geschenk besorgen"]);
  assertEquals(saved.every((row) => row.sender === "Foto" && row.subject === "Foto"), true);
});

Deno.test("a pasted text keeps its own sender", async () => {
  const { deps, saved } = setup();
  await call(deps, { text: "Friday sports day" });
  assertEquals(saved[0].sender, undefined);
});

Deno.test("a photo without anything to do gives nothingToDo and saves nothing", async () => {
  const { deps, saved, pushes } = setup({ suggestions: [fallbackSuggestion("Foto")] });
  const response = await call(deps, { image: photo });
  assertEquals(await response.json(), { saved: 0, nothingToDo: true });
  assertEquals(saved.length, 0);
  assertEquals(pushes.length, 0);
});

Deno.test("a photo needs a login too", async () => {
  const { deps, analyzed } = setup();
  assertEquals((await call(deps, { image: photo }, {})).status, 401);
  assertEquals(analyzed.length, 0);
});

Deno.test("other file types and broken image fields are refused", async () => {
  const { deps, analyzed } = setup();
  for (
    const bad of [
      { mediaType: "application/pdf", data: "QUJDRA==" },
      { mediaType: "image/jpeg", data: "" },
      { mediaType: "image/jpeg" },
      { data: "QUJDRA==" },
      "text",
      null,
    ]
  ) {
    assertEquals((await call(deps, { image: bad })).status, 400, JSON.stringify(bad));
  }
  assertEquals(analyzed.length, 0);
});

Deno.test("a photo may be large, a text may not", async () => {
  const { deps } = setup();
  const bigPhoto = { mediaType: "image/jpeg", data: "A".repeat(1_000_000) };
  assertEquals((await call(deps, { image: bigPhoto })).status, 200);
  assertEquals((await call(deps, { text: "a ".repeat(40_000) })).status, 413);
});

Deno.test("a body above the photo limit is refused before anything is read", async () => {
  const { deps, tokens, analyzed } = setup();
  const response = await call(deps, { image: { mediaType: "image/jpeg", data: "A".repeat(MAX_IMAGE_BODY_BYTES) } });
  assertEquals(response.status, 413);
  assertEquals(analyzed.length, 0);
  assertEquals(tokens.length, 0);
});

Deno.test("photos count against the hourly limit", async () => {
  const { deps, analyzed } = setup({ recent: 30 });
  assertEquals((await call(deps, { image: photo })).status, 429);
  assertEquals(analyzed.length, 0);
});

Deno.test("a failing analysis of a photo is a 503", async () => {
  const { deps, saved } = setup({ failAnalysis: true });
  assertEquals((await call(deps, { image: photo })).status, 503);
  assertEquals(saved.length, 0);
});

Deno.test("the person who sent the photo is told that the suggestions are in the bell", async () => {
  const { deps, pushes, phonesAskedFor } = setup({ suggestions: [party, gift] });
  await call(deps, { image: photo });
  assertEquals(phonesAskedFor, ["u-alex"]);
  assertEquals(pushes.length, 1);
});

Deno.test("the coming appointments go to the analysis", async () => {
  const { deps } = setup();
  const lesson = { itemId: "ballet", date: "2026-12-08", time: "16:00", title: "Ballett", series: true };
  let seen: unknown;
  deps.store.loadAppointments = (familyId, today) => Promise.resolve(familyId === "f1" && today === "2026-12-04" ? [lesson] : []);
  deps.analyze = (input) => {
    seen = input.appointments;
    return Promise.resolve([task]);
  };
  await call(deps, { text: "Ballet is off on Tuesday" });
  assertEquals(seen, [lesson]);
});

Deno.test("the sender's English phone gets the push in English, the German phone in German", async () => {
  const { deps, pushes } = setup({ open: 4, phones: ["phone-en", "phone-de"] });
  deps.store.loadDeviceLanguages = () => Promise.resolve({ "phone-en": "en" });
  await call(deps, { text: "Friday sports day" });
  assertEquals(pushes.length, 2);
  const byPhone = Object.fromEntries(pushes.map((push) => [push.tokens.join(","), push.message]));
  assertStringIncludes(byPhone["phone-en"].body, "Tap to review");
  assertStringIncludes(byPhone["phone-de"].body, "Antippen");
  assertEquals(byPhone["phone-en"].badge, 4);
  assertEquals(byPhone["phone-de"].badge, 4);
});

Deno.test("a failing language look-up still sends the push, in German", async () => {
  const { deps, pushes } = setup();
  deps.store.loadDeviceLanguages = () => Promise.reject(new Error("db down"));
  await call(deps, { text: "Friday sports day" });
  assertEquals(pushes.length, 1);
  assertStringIncludes(pushes[0].message.body, "Antippen");
});

Deno.test("the language of the app decides the language of the summary; without one it is German", async () => {
  const { deps, analyzed } = setup();
  await call(deps, { text: "Elternabend am 10.12. um 19 Uhr", language: "en" });
  await call(deps, { text: "Elternabend am 10.12. um 19 Uhr" });
  await call(deps, { text: "Elternabend am 10.12. um 19 Uhr", language: "fr" });
  await call(deps, { image: { mediaType: "image/jpeg", data: "AAAA" }, language: "en" });
  assertEquals(analyzed.map((entry) => entry.language), ["en", "de", "de", "en"]);
});

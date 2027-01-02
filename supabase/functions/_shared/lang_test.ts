// Run with: MAIL_INTAKE_TEST=1 deno test --allow-env supabase/functions/mail-intake
import { assertEquals } from "jsr:@std/assert@1";
import { familyLanguage, groupByLanguage, parseLang, sendByLanguage } from "./lang.ts";
import type { PushMessage } from "./push.ts";

Deno.test("only English is English, everything else is German", () => {
  assertEquals(["en", "de", "fr", null, undefined].map(parseLang), ["en", "de", "de", "de", "de"]);
});

Deno.test("push addresses are grouped by language, unknown phones are German", () => {
  const groups = groupByLanguage(["a", "b", "c"], { a: "en", c: "en" });
  assertEquals(groups.get("en"), ["a", "c"]);
  assertEquals(groups.get("de"), ["b"]);
  assertEquals(groupByLanguage([], {}).size, 0);
});

function fake(languages?: () => Promise<Record<string, "de" | "en">>, dead: string[] = []) {
  const sent: { tokens: string[]; message: PushMessage }[] = [];
  const deleted: string[] = [];
  const store = {
    ...(languages ? { loadDeviceLanguages: languages } : {}),
    deleteDeviceTokens: (tokens: string[]) => {
      deleted.push(...tokens);
      return Promise.resolve();
    },
  };
  const push = (tokens: string[], message: PushMessage) => {
    sent.push({ tokens, message });
    return Promise.resolve({ invalid: tokens.filter((token) => dead.includes(token)) });
  };
  return { sent, deleted, store, push };
}
const build = (lang: "de" | "en"): PushMessage => ({ title: lang, body: "x" });

Deno.test("each language gets its own message, once", async () => {
  const { sent, store, push } = fake(() => Promise.resolve({ a: "en" }));
  await sendByLanguage(["a", "b"], store, push, build);
  assertEquals(sent.map((entry) => [entry.tokens, entry.message.title]), [[["a"], "en"], [["b"], "de"]]);
});

Deno.test("no addresses, no push and no look-up", async () => {
  let asked = false;
  const { sent, store, push } = fake(() => {
    asked = true;
    return Promise.resolve({});
  });
  await sendByLanguage([], store, push, build);
  assertEquals([sent.length, asked], [0, false]);
});

Deno.test("a store without languages and a failing look-up both mean German", async () => {
  const plain = fake();
  await sendByLanguage(["a", "b"], plain.store, plain.push, build);
  assertEquals(plain.sent.map((entry) => [entry.tokens, entry.message.title]), [[["a", "b"], "de"]]);
  const failing = fake(() => Promise.reject(new Error("db down")));
  await sendByLanguage(["a"], failing.store, failing.push, build);
  assertEquals(failing.sent.map((entry) => entry.message.title), ["de"]);
});

Deno.test("dead addresses of any language are forgotten", async () => {
  const { deleted, store, push } = fake(() => Promise.resolve({ a: "en" }), ["a", "b"]);
  await sendByLanguage(["a", "b", "c"], store, push, build);
  assertEquals(deleted.sort(), ["a", "b"]);
});

// "The summary of a mail is written once for the family: English only if all of its phones are English."
const noop = { deleteDeviceTokens: () => Promise.resolve() };

Deno.test("a family of only English phones gets English summaries", async () => {
  const store = { ...noop, loadDeviceLanguages: () => Promise.resolve({ a: "en", b: "en" } as const) };
  assertEquals(await familyLanguage(["a", "b"], store), "en");
});

Deno.test("one German phone, an unknown phone or no phones mean German summaries", async () => {
  const mixed = { ...noop, loadDeviceLanguages: () => Promise.resolve({ a: "en", b: "de" } as const) };
  assertEquals(await familyLanguage(["a", "b"], mixed), "de");
  const unknown = { ...noop, loadDeviceLanguages: () => Promise.resolve({ a: "en" } as const) };
  assertEquals(await familyLanguage(["a", "b"], unknown), "de");
  assertEquals(await familyLanguage([], mixed), "de");
});

Deno.test("without languages, or with a failing look-up, the summaries are German", async () => {
  assertEquals(await familyLanguage(["a"], noop), "de");
  const failing = { ...noop, loadDeviceLanguages: () => Promise.reject(new Error("down")) };
  assertEquals(await familyLanguage(["a"], failing), "de");
});

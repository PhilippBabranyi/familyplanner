// Run with: MAIL_INTAKE_TEST=1 deno test --allow-env supabase/functions/mail-intake
import { assertEquals, assertNotEquals } from "jsr:@std/assert@1";
import type { Suggestion } from "../_shared/analyze.ts";
import { buildPushMessage, createApnsJwt, createApnsSender } from "./push.ts";

const task: Suggestion = {
  kind: "task",
  title: "Costume day",
  date: "2026-12-04",
  time: null,
  amount: 5,
  currency: "GBP",
  summary: "Bring a costume.",
};
const event: Suggestion = { ...task, kind: "event", title: "Zoo trip" };

/** A throwaway key, generated for the test run. */
async function testKeyPem(): Promise<string> {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  let text = "";
  for (const byte of der) text += String.fromCharCode(byte);
  return `-----BEGIN PRIVATE KEY-----\n${btoa(text)}\n-----END PRIVATE KEY-----`;
}

Deno.test("a single suggestion gets a playful title and its own title in the body", () => {
  const message = buildPushMessage([task], 1, () => 0);
  assertNotEquals(message.title, "");
  assertEquals(message.body.startsWith("Costume day"), true);
});

Deno.test("events and tasks get different playful titles", () => {
  assertNotEquals(buildPushMessage([task], 1, () => 0).title, buildPushMessage([event], 1, () => 0).title);
});

Deno.test("several suggestions are summarised with their number", () => {
  const message = buildPushMessage([task, event, task], 3, () => 0.99);
  assertEquals(message.body.startsWith("3 neue"), true);
});

Deno.test("the APNs token is a signed ES256 JWT with key id and team id", async () => {
  const jwt = await createApnsJwt(await testKeyPem(), "KEY1234567", "TEAM123456", 1_800_000_000);
  const [header, claims, signature] = jwt.split(".");
  const decode = (part: string) => JSON.parse(atob(part.replace(/-/g, "+").replace(/_/g, "/")));
  assertEquals(decode(header), { alg: "ES256", kid: "KEY1234567" });
  assertEquals(decode(claims), { iss: "TEAM123456", iat: 1_800_000_000 });
  assertEquals(signature.length > 80, true);
});

Deno.test("the sender posts to APNs for each token and reports dead tokens", async () => {
  const calls: { url: string; headers: Record<string, string>; body: string }[] = [];
  const impl = ((url: string, init: RequestInit) => {
    calls.push({ url, headers: init.headers as Record<string, string>, body: String(init.body) });
    const dead = url.endsWith("/dead");
    return Promise.resolve(
      dead ? new Response(JSON.stringify({ reason: "Unregistered" }), { status: 410 }) : new Response("", { status: 200 }),
    );
  }) as unknown as typeof fetch;
  const config = {
    keyPem: await testKeyPem(),
    keyId: "KEY1234567",
    teamId: "TEAM123456",
    topic: "de.example.app",
    host: "https://apns.example.test",
  };
  const result = await createApnsSender(config, impl)(["good", "dead"], { title: "Hi", body: "There" });
  assertEquals(result.invalid, ["dead"]);
  assertEquals(calls.map((c) => c.url), [
    "https://apns.example.test/3/device/good",
    "https://apns.example.test/3/device/dead",
  ]);
  assertEquals(calls[0].headers["apns-topic"], "de.example.app");
  assertEquals(calls[0].headers["apns-push-type"], "alert");
  assertEquals(calls[0].headers.authorization.startsWith("bearer "), true);
  assertEquals(JSON.parse(calls[0].body).aps.alert, { title: "Hi", body: "There" });
});

Deno.test("without configuration or tokens nothing is sent", async () => {
  let called = false;
  const impl = (() => {
    called = true;
    return Promise.resolve(new Response(""));
  }) as unknown as typeof fetch;
  assertEquals(await createApnsSender(null, impl)(["t"], { title: "a", body: "b" }), { invalid: [] });
  assertEquals(called, false);
});

Deno.test("the number on the app icon is the number of open suggestions", () => {
  assertEquals(buildPushMessage([task], 5, () => 0).badge, 5);
  assertEquals(buildPushMessage([task, event], 2, () => 0).badge, 2);
});

Deno.test("the number on the icon is sent only when the message has one", async () => {
  const bodies: Record<string, unknown>[] = [];
  const impl = ((_url: string, init: RequestInit) => {
    bodies.push(JSON.parse(String(init.body)));
    return Promise.resolve(new Response("", { status: 200 }));
  }) as unknown as typeof fetch;
  const config = {
    keyPem: await testKeyPem(), keyId: "KEY1234567", teamId: "TEAM123456",
    topic: "de.example.app", host: "https://apns.example.test",
  };
  const send = createApnsSender(config, impl);
  await send(["t"], { title: "Hi", body: "There", badge: 1 });
  await send(["t"], { title: "Hi", body: "There" });
  assertEquals((bodies[0].aps as Record<string, unknown>).badge, 1);
  assertEquals("badge" in (bodies[1].aps as Record<string, unknown>), false);
});

Deno.test("a silent message only changes the number on the icon: no banner and no sound", async () => {
  const bodies: Record<string, unknown>[] = [];
  const impl = ((_url: string, init: RequestInit) => {
    bodies.push(JSON.parse(String(init.body)));
    return Promise.resolve(new Response("", { status: 200 }));
  }) as unknown as typeof fetch;
  const config = {
    keyPem: await testKeyPem(), keyId: "KEY1234567", teamId: "TEAM123456",
    topic: "de.example.app", host: "https://apns.example.test",
  };
  const send = createApnsSender(config, impl);
  await send(["t"], { title: "", body: "", badge: 2, silent: true });
  await send(["t"], { title: "", body: "", badge: 0, silent: true });
  assertEquals(bodies[0], { aps: { badge: 2 } });
  assertEquals(bodies[1], { aps: { badge: 0 } }, "zero clears the number");
});


Deno.test("the suggestion push reads English for an English phone", () => {
  assertEquals(buildPushMessage([task], 3, () => 0, "en"), {
    title: "📝 New task on its way",
    body: "Costume day. Tap to review, accept or swipe away.",
    badge: 3,
  });
  assertEquals(buildPushMessage([event], 1, () => 0, "en").title, "📅 An appointment is on its way");
  assertEquals(buildPushMessage([task, event], 5, () => 0, "en"), {
    title: "🐣 Freshly hatched: new suggestions",
    body: "2 new suggestions are waiting for you. Take a quick look in the bell!",
    badge: 5,
  });
});

Deno.test("a cancellation and a reschedule are named in English", () => {
  assertEquals(buildPushMessage([{ ...event, kind: "cancel" }], 1, () => 0, "en").title, "🔁 Cancellation detected");
  assertEquals(buildPushMessage([{ ...event, kind: "move" }], 1, () => 0, "en").title, "🔁 Reschedule detected");
});

Deno.test("German is the default and the random pick is the same position in both languages", () => {
  assertEquals(buildPushMessage([task], 1, () => 0), buildPushMessage([task], 1, () => 0, "de"));
  assertEquals(buildPushMessage([task], 1, () => 0).title, "📝 Neue Aufgabe im Anflug");
  assertEquals(buildPushMessage([task], 1, () => 0.99, "en").title, "🧠 Mental load lifted: suggestion waiting");
  assertEquals(buildPushMessage([task], 1, () => 0.99).title, "🧠 Mental Load abgenommen: Vorschlag wartet");
});

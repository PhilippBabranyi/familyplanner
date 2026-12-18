// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals } from "jsr:@std/assert@1";
import { createApnsSender } from "./push.ts";

async function testKeyPem(): Promise<string> {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  let text = "";
  for (const byte of der) text += String.fromCharCode(byte);
  return `-----BEGIN PRIVATE KEY-----\n${btoa(text)}\n-----END PRIVATE KEY-----`;
}

Deno.test("every push also wakes the app so that it can refresh the watch", async () => {
  const bodies: Record<string, unknown>[] = [];
  const fakeFetch = (_url: string | URL | Request, init?: RequestInit) => {
    bodies.push(JSON.parse(String(init?.body)));
    return Promise.resolve(new Response("{}", { status: 200 }));
  };
  const send = createApnsSender(
    { keyPem: await testKeyPem(), keyId: "KEY", teamId: "TEAM", topic: "app.test" },
    fakeFetch as typeof fetch,
  );
  await send(["a", "b"], { title: "Morgen", body: "Zahnarzt" });
  assertEquals(bodies.length, 2);
  for (const body of bodies) {
    const aps = body.aps as Record<string, unknown>;
    assertEquals(aps["content-available"], 1);
    assertEquals(aps.alert, { title: "Morgen", body: "Zahnarzt" });
  }
});

Deno.test("without tokens or config nothing is sent", async () => {
  let calls = 0;
  const fakeFetch = () => {
    calls++;
    return Promise.resolve(new Response("{}"));
  };
  assertEquals(await createApnsSender(null, fakeFetch as typeof fetch)(["a"], { title: "t", body: "b" }), { invalid: [] });
  assertEquals(calls, 0);
});

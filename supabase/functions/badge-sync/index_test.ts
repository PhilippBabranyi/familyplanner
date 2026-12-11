// Run with: BADGE_SYNC_TEST=1 deno test --allow-env supabase/functions/badge-sync
import { assertEquals } from "jsr:@std/assert@1";
import type { PushMessage } from "../_shared/push.ts";
import { type Dependencies, handleRequest, type Person, type Store } from "./index.ts";

const marina: Person = { userId: "u-marina", familyId: "f1" };

/** "When Marina answers suggestions, my icon shows the new number without opening the app." */
function setup(
  options: { person?: Person | null; phones?: string[]; open?: number; invalid?: string[]; failPush?: boolean } = {},
) {
  const pushes: { tokens: string[]; message: PushMessage }[] = [];
  const asked: string[] = [];
  const deleted: string[] = [];
  const store: Store = {
    authenticate: () => Promise.resolve(options.person === undefined ? marina : options.person),
    loadDeviceTokens: (familyId) => {
      asked.push(familyId);
      return Promise.resolve(options.phones ?? ["phone-marina", "phone-phil"]);
    },
    deleteDeviceTokens: (tokens) => {
      deleted.push(...tokens);
      return Promise.resolve();
    },
    countOpenSuggestions: () => Promise.resolve(options.open ?? 4),
  };
  const push = (tokens: string[], message: PushMessage) => {
    if (options.failPush) return Promise.reject(new Error("apns down"));
    pushes.push({ tokens, message });
    return Promise.resolve({ invalid: options.invalid ?? [] });
  };
  const deps: Dependencies = { store, push };
  return { deps, pushes, asked, deleted };
}

const call = (deps: Dependencies, init: RequestInit = { method: "POST", headers: { authorization: "Bearer t" } }) =>
  handleRequest(new Request("https://example.test/badge-sync", init), deps);

Deno.test("all phones of the family get the number of open suggestions, without a banner", async () => {
  const { deps, pushes, asked } = setup({ open: 4 });
  const response = await call(deps);
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { open: 4, sent: 2 });
  assertEquals(pushes.length, 1);
  assertEquals(pushes[0].tokens, ["phone-marina", "phone-phil"], "also the phone of the other person");
  assertEquals(pushes[0].message.silent, true);
  assertEquals(pushes[0].message.badge, 4);
  assertEquals(asked, ["f1"], "the family comes from the login, not from the request");
});

Deno.test("when nothing is open any more the number goes away", async () => {
  const { deps, pushes } = setup({ open: 0 });
  await call(deps);
  assertEquals(pushes[0].message.badge, 0);
});

Deno.test("without a login nothing is sent", async () => {
  const { deps, pushes } = setup();
  assertEquals((await call(deps, { method: "POST" })).status, 401);
  assertEquals((await call(deps, { method: "POST", headers: { authorization: "Bearer " } })).status, 401);
  assertEquals(pushes.length, 0);
});

Deno.test("a login without access to a family gets nothing and sends nothing", async () => {
  const { deps, pushes } = setup({ person: null });
  assertEquals((await call(deps)).status, 401);
  assertEquals(pushes.length, 0);
});

Deno.test("only POST is accepted", async () => {
  const { deps } = setup();
  assertEquals((await call(deps, { method: "GET", headers: { authorization: "Bearer t" } })).status, 405);
});

Deno.test("a family without phones sends nothing and is still fine", async () => {
  const { deps, pushes } = setup({ phones: [] });
  const response = await call(deps);
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { open: 4, sent: 0 });
  assertEquals(pushes.length, 0);
});

Deno.test("phones that Apple no longer accepts are removed and not counted", async () => {
  const { deps, deleted } = setup({ invalid: ["phone-marina"] });
  const response = await call(deps);
  assertEquals(deleted, ["phone-marina"]);
  assertEquals((await response.json()).sent, 1);
});

Deno.test("when the push service fails the app gets an error, which it may ignore", async () => {
  const { deps } = setup({ failPush: true });
  assertEquals((await call(deps)).status, 500);
});

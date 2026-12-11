// Edge Function `badge-sync`.
//
// The number on the app icon is the number of open suggestions of the family. The app sets it when it is opened,
// and a new suggestion sets it by push. But when somebody answers suggestions, the other phones kept the old
// number until their app was opened. The app calls this function after it has answered a suggestion: it counts what
// is still open and sends that number to all phones of the family, without a banner and without a sound.
//
// Deploy with "Verify JWT" ON (the default): the caller is the app with the user's login. The function also checks
// that the login belongs to a family member (role admin or family) and takes the family from there, never from
// the request. Nothing secret is stored in this file.

import { type ApnsConfig, createApnsSender, type PushSender } from "../_shared/push.ts";

/** The signed-in person: who they are and which family they belong to. */
export interface Person {
  userId: string;
  familyId: string;
}

/** Everything the handler needs from the database. Replaced by a fake in the tests. */
export interface Store {
  /** The family member behind the login token, or null if the token is not valid or the person has no access. */
  authenticate(token: string): Promise<Person | null>;
  /** Push addresses of all phones of the family. */
  loadDeviceTokens(familyId: string): Promise<string[]>;
  deleteDeviceTokens(tokens: string[]): Promise<void>;
  /** How many suggestions of the family are still open: the number on the app icon. */
  countOpenSuggestions(familyId: string): Promise<number>;
}

export interface Dependencies {
  store: Store;
  push: PushSender;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

export async function handleRequest(req: Request, deps: Dependencies): Promise<Response> {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const header = req.headers.get("authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7).trim() : "";
  if (!token) return json({ error: "unauthorized" }, 401);

  try {
    const person = await deps.store.authenticate(token);
    if (!person) return json({ error: "unauthorized" }, 401);

    const open = await deps.store.countOpenSuggestions(person.familyId);
    const tokens = await deps.store.loadDeviceTokens(person.familyId);
    if (tokens.length === 0) return json({ open, sent: 0 });
    const { invalid } = await deps.push(tokens, { title: "", body: "", badge: open, silent: true });
    if (invalid.length > 0) await deps.store.deleteDeviceTokens(invalid);
    return json({ open, sent: tokens.length - invalid.length });
  } catch (error) {
    console.error("badge-sync failed", error instanceof Error ? error.message : "unknown error");
    return json({ error: "server error" }, 500);
  }
}

async function createStore(): Promise<Store> {
  const { createClient } = await import("jsr:@supabase/supabase-js@2");
  const client = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  return {
    async authenticate(token) {
      const { data: user, error } = await client.auth.getUser(token);
      if (error || !user.user) return null;
      const { data, error: memberError } = await client.from("family_members").select("family_id,role")
        .eq("user_id", user.user.id).maybeSingle();
      if (memberError) throw new Error(memberError.message);
      if (!data || !["admin", "family"].includes(data.role)) return null;
      return { userId: user.user.id, familyId: data.family_id };
    },
    async loadDeviceTokens(familyId) {
      const { data, error } = await client.from("device_tokens").select("token").eq("family_id", familyId);
      if (error) throw new Error(error.message);
      return (data ?? []).map((row) => row.token as string);
    },
    async deleteDeviceTokens(tokens) {
      const { error } = await client.from("device_tokens").delete().in("token", tokens);
      if (error) throw new Error(error.message);
    },
    async countOpenSuggestions(familyId) {
      const { count, error } = await client.from("inbox_items").select("id", { count: "exact", head: true })
        .eq("family_id", familyId).eq("status", "new").neq("suggestion->>kind", "none");
      if (error) throw new Error(error.message);
      return count ?? 0;
    },
  };
}

// The tests import this file and set BADGE_SYNC_TEST so that no server is started.
if (!Deno.env.get("BADGE_SYNC_TEST")) {
  const store = await createStore();
  const keyPem = Deno.env.get("APNS_KEY_P8");
  const keyId = Deno.env.get("APNS_KEY_ID");
  const teamId = Deno.env.get("APNS_TEAM_ID");
  const apns: ApnsConfig | null = keyPem && keyId && teamId
    ? { keyPem, keyId, teamId, topic: Deno.env.get("APNS_TOPIC") ?? "de.babranyi.familyplanner" }
    : null;
  if (!apns) console.error("push is off: APNS_KEY_P8, APNS_KEY_ID or APNS_TEAM_ID is not set");
  const push = createApnsSender(apns);
  Deno.serve((req) => handleRequest(req, { store, push }));
}

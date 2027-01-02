// Edge Function `text-intake`.
//
// A signed-in family member pastes a text (for example a WhatsApp message from a parents' group) into the app.
// The function asks the AI model (the same analysis as for mails, ../_shared/analyze.ts) what there is to do and
// saves the suggestion in `inbox_items`, where it shows up in the bell like a mail suggestion.
//
// Deploy with "Verify JWT" ON (the default): the caller is the app with the user's login. The function also checks
// that the login belongs to a family member (role admin or family) and takes the family from there, never from
// the request. The text is only passed to the model; it is not stored. The key for the model is the Supabase
// secret ANTHROPIC_API_KEY. Nothing secret is stored in this file.

import { type Appointment, loadAppointments } from "../_shared/appointments.ts";
import { type Analyzer, createAnthropicAnalyzer, type Suggestion } from "../_shared/analyze.ts";
import { type Lang, parseLang, sendByLanguage } from "../_shared/lang.ts";
import { createListSorter, type ListSorter, MAX_SORT_ITEMS, type SortItem } from "../_shared/listsort.ts";
import { createRecipeReader, type RecipeReader } from "../_shared/recipe.ts";
import { type ApnsConfig, buildPushMessage, createApnsSender, type PushSender } from "../_shared/push.ts";

/** The signed-in person: who they are and which family they belong to. */
export interface Person {
  userId: string;
  familyId: string;
}

/** A row for `inbox_items` (no mailbox, no mail link). */
export interface NewRow {
  familyId: string;
  messageId: string;
  position: number;
  subject: string;
  suggestion: Suggestion;
  /** Who the suggestion comes from; "Eingefügter Text" if missing. */
  sender?: string;
}

/** Everything the handler needs from the database. Replaced by a fake in the tests. */
export interface Store {
  /** The family member behind the login token, or null if the token is not valid or the person has no access. */
  authenticate(token: string): Promise<Person | null>;
  /** How many suggestions from pasted text the family got since the given moment. */
  countRecent(familyId: string, since: Date): Promise<number>;
  loadContext(familyId: string): Promise<string>;
  /** The coming appointments; empty if they cannot be read. */
  loadAppointments(familyId: string, today: string): Promise<Appointment[]>;
  saveItems(rows: NewRow[]): Promise<number>;
  /** Push addresses of the phones of this one person. */
  loadDeviceTokens(userId: string): Promise<string[]>;
  /** The language of the phones by push address. An extra: missing in older fakes and before its migration. */
  loadDeviceLanguages?(tokens: string[]): Promise<Record<string, Lang>>;
  deleteDeviceTokens(tokens: string[]): Promise<void>;
  /** How many suggestions of the family are still open: the number on the app icon. */
  countOpenSuggestions(familyId: string): Promise<number>;
}

export interface Dependencies {
  store: Store;
  analyze: Analyzer;
  /** Reads a photo of a recipe. Missing: recipe calls are answered with 503. */
  readRecipe?: RecipeReader;
  /** Sorts a list on request. Missing: sort calls are answered with 503. */
  sortList?: ListSorter;
  push: PushSender;
  /** Today in Europe/Berlin as YYYY-MM-DD. */
  today: () => string;
  now: () => Date;
}

export const MAX_TEXT_CHARS = 4000;
export const MAX_BODY_BYTES = 64 * 1024;
/** A photo (shrunk by the app to a few hundred KB) comes as base64 in the body. */
export const MAX_IMAGE_BODY_BYTES = 4 * 1024 * 1024;
export const IMAGE_TYPES = ["image/jpeg", "image/png"];
/** Every call is one model call that costs money, so there is a limit per family and hour. */
export const MAX_PER_HOUR = 30;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

/** The first line of the text, short, as the title line of the suggestion. */
export function titleLine(text: string): string {
  const first = text.split("\n").map((line) => line.trim()).find((line) => line.length > 0) ?? "";
  return first.slice(0, 80);
}

/**
 * Tells the sender's own phones that the suggestion is in the bell. The sender wrote the text, so the others are not
 * disturbed. This matters most for the watch, which shows nothing after dictating. A failing push never fails the
 * request.
 */
async function notifySender(person: Person, useful: Suggestion[], deps: Dependencies): Promise<void> {
  try {
    const tokens = await deps.store.loadDeviceTokens(person.userId);
    if (tokens.length === 0) return;
    const open = await deps.store.countOpenSuggestions(person.familyId);
    const roll = Math.random();
    await sendByLanguage(
      tokens, deps.store, deps.push,
      (lang) => buildPushMessage(useful, Math.max(open, useful.length), () => roll, lang),
    );
  } catch (error) {
    console.error("notify failed", error instanceof Error ? error.message : "unknown error");
  }
}

export async function handleRequest(req: Request, deps: Dependencies): Promise<Response> {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const header = req.headers.get("authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7).trim() : "";
  if (!token) return json({ error: "unauthorized" }, 401);

  const raw = await req.text();
  const bytes = new TextEncoder().encode(raw).length;
  if (bytes > MAX_IMAGE_BODY_BYTES) return json({ error: "too large" }, 413);

  try {
    const person = await deps.store.authenticate(token);
    if (!person) return json({ error: "unauthorized" }, 401);

    let parsed: Record<string, unknown>;
    try {
      parsed = (JSON.parse(raw) as Record<string, unknown>) ?? {};
    } catch {
      return json({ error: "invalid json" }, 400);
    }
    // A list is only sorted and handed back: nothing is saved, nothing lands in the bell, no push.
    if (parsed.sortList !== undefined) return await sortResponse(parsed.sortList, deps);

    const photo = parsed.image as { mediaType?: unknown; data?: unknown } | undefined;
    const text = parsed.text;
    let image: { mediaType: string; data: string } | undefined;
    const wantsRecipe = parsed.recipe === true;
    if (wantsRecipe && photo === undefined) return json({ error: "image missing" }, 400);
    if (photo !== undefined) {
      if (
        typeof photo !== "object" || photo === null || typeof photo.data !== "string" || photo.data.length === 0 ||
        typeof photo.mediaType !== "string" || !IMAGE_TYPES.includes(photo.mediaType)
      ) return json({ error: "image invalid" }, 400);
      image = { mediaType: photo.mediaType, data: photo.data };
    } else {
      if (bytes > MAX_BODY_BYTES) return json({ error: "too large" }, 413);
      if (typeof text !== "string" || text.trim().length === 0) return json({ error: "text missing" }, 400);
      if (text.length > MAX_TEXT_CHARS) return json({ error: "text too long" }, 413);
    }

    // A recipe is only read and handed back: nothing is saved, nothing lands in the bell, no push.
    if (wantsRecipe && image) {
      if (!deps.readRecipe) return json({ error: "recipe unavailable" }, 503);
      try {
        return json({ recipe: await deps.readRecipe(image, parseLang(parsed.language)) });
      } catch (error) {
        console.error("recipe failed", error instanceof Error ? error.message : "unknown error");
        return json({ error: "analysis unavailable" }, 503);
      }
    }

    const hourAgo = new Date(deps.now().getTime() - 3600 * 1000);
    if ((await deps.store.countRecent(person.familyId, hourAgo)) >= MAX_PER_HOUR) {
      return json({ error: "too many requests" }, 429);
    }

    let suggestions: Suggestion[];
    try {
      suggestions = await deps.analyze({
        sender: image ? "Foto" : "Eingefügter Text",
        subject: image ? "Foto" : titleLine(text as string),
        receivedAt: deps.now().toISOString(),
        body: image ? "" : (text as string),
        ...(image ? { image } : {}),
        context: await deps.store.loadContext(person.familyId),
        appointments: await deps.store.loadAppointments(person.familyId, deps.today()),
        today: deps.today(),
        language: parseLang(parsed.language),
      });
    } catch (error) {
      console.error("analysis failed", error instanceof Error ? error.message : "unknown error");
      return json({ error: "analysis unavailable" }, 503);
    }

    const useful = suggestions.filter((suggestion) => suggestion.kind !== "none");
    if (useful.length === 0) return json({ saved: 0, nothingToDo: true });
    const messageId = `paste-${crypto.randomUUID()}`;
    const subject = image ? "Foto" : titleLine(text as string);
    const sender = image ? "Foto" : undefined;
    const saved = await deps.store.saveItems(
      useful.map((suggestion, position) => ({
        familyId: person.familyId, messageId, position, subject, suggestion, ...(sender ? { sender } : {}),
      })),
    );
    await notifySender(person, useful, deps);
    return json({ saved, nothingToDo: false });
  } catch (error) {
    console.error("text-intake failed", error instanceof Error ? error.message : "unknown error");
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
    async countRecent(familyId, since) {
      const { count, error } = await client.from("inbox_items").select("id", { count: "exact", head: true })
        .eq("family_id", familyId).is("mailbox_id", null).gte("created_at", since.toISOString());
      if (error) throw new Error(error.message);
      return count ?? 0;
    },
    loadAppointments: (familyId, today) => loadAppointments(client, familyId, today),
    async loadContext(familyId) {
      const { data, error } = await client.from("mail_context").select("context").eq("family_id", familyId)
        .maybeSingle();
      if (error) throw new Error(error.message);
      return data?.context ?? "";
    },
    async loadDeviceTokens(userId) {
      const { data, error } = await client.from("device_tokens").select("token").eq("user_id", userId);
      if (error) throw new Error(error.message);
      return (data ?? []).map((row) => row.token as string);
    },
    async loadDeviceLanguages(tokens) {
      const { data, error } = await client.from("device_tokens").select("token,language").in("token", tokens);
      // Before the SQL for the language has been run every phone is German.
      if (error && error.code === "42703") return {};
      if (error) throw new Error(error.message);
      return Object.fromEntries((data ?? []).map((row) => [row.token as string, parseLang(row.language)]));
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
    async saveItems(rows) {
      const now = new Date().toISOString();
      const { data, error } = await client.from("inbox_items").insert(rows.map((row) => ({
        family_id: row.familyId,
        mailbox_id: null,
        gmail_message_id: row.messageId,
        gmail_thread_id: row.messageId,
        position: row.position,
        sender: row.sender ?? "Eingefügter Text",
        subject: row.subject,
        received_at: now,
        link: "",
        suggestion: row.suggestion,
        analyzed_at: now,
      }))).select("id");
      if (error) throw new Error(error.message);
      return data?.length ?? 0;
    },
  };
}

/** Checks the list that the app sent and lets the model sort it. */
async function sortResponse(raw: unknown, deps: Dependencies): Promise<Response> {
  const body = raw as { kind?: unknown; items?: unknown } | null;
  if (typeof body !== "object" || body === null || !Array.isArray(body.items)) return json({ error: "items missing" }, 400);
  if (body.items.length === 0 || body.items.length > MAX_SORT_ITEMS) return json({ error: "items invalid" }, 400);
  const items: SortItem[] = [];
  for (const entry of body.items) {
    const e = entry as Record<string, unknown> | null;
    if (typeof e !== "object" || e === null || typeof e.id !== "string" || e.id.length === 0 || e.id.length > 64) {
      return json({ error: "items invalid" }, 400);
    }
    if (typeof e.name !== "string" || e.name.trim().length === 0 || e.name.length > 200) {
      return json({ error: "items invalid" }, 400);
    }
    const quantity = typeof e.quantity === "string" ? e.quantity.slice(0, 40) : "";
    const section = typeof e.section === "string" ? e.section.slice(0, 40) : "";
    items.push({ id: e.id, name: e.name.trim(), quantity, section });
  }
  if (!deps.sortList) return json({ error: "sort unavailable" }, 503);
  try {
    const kind = typeof body.kind === "string" ? body.kind.slice(0, 20) : "general";
    return json({ sorted: await deps.sortList({ kind, items }) });
  } catch (error) {
    console.error("sort failed", error instanceof Error ? error.message : "unknown error");
    return json({ error: "analysis unavailable" }, 503);
  }
}

// The tests import this file and set TEXT_INTAKE_TEST so that no server is started.
if (!Deno.env.get("TEXT_INTAKE_TEST")) {
  const store = await createStore();
  const analyze = createAnthropicAnalyzer(
    Deno.env.get("ANTHROPIC_API_KEY"),
    Deno.env.get("ANTHROPIC_MODEL") ?? "claude-haiku-5-5",
  );
  const readRecipe = createRecipeReader(
    Deno.env.get("ANTHROPIC_API_KEY"),
    Deno.env.get("ANTHROPIC_MODEL") ?? "claude-haiku-5-5",
  );
  const sortList = createListSorter(
    Deno.env.get("ANTHROPIC_API_KEY"),
    Deno.env.get("ANTHROPIC_MODEL") ?? "claude-haiku-5-5",
  );
  const today = () => new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Berlin" }).format(new Date());
  const keyPem = Deno.env.get("APNS_KEY_P8");
  const keyId = Deno.env.get("APNS_KEY_ID");
  const teamId = Deno.env.get("APNS_TEAM_ID");
  const apns: ApnsConfig | null = keyPem && keyId && teamId
    ? { keyPem, keyId, teamId, topic: Deno.env.get("APNS_TOPIC") ?? "de.babranyi.familyplanner" }
    : null;
  if (!apns) console.error("push is off: APNS_KEY_P8, APNS_KEY_ID or APNS_TEAM_ID is not set");
  const push = createApnsSender(apns);
  Deno.serve((req) => handleRequest(req, { store, analyze, readRecipe, sortList, push, today, now: () => new Date() }));
}

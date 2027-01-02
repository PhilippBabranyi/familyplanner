// The language of a phone's push messages, for the functions that send pushes on their own (mail-intake,
// text-intake). The app tells the backend when it registers its push address (table `device_tokens`, column
// `language`). A phone without a known language gets German, as before. `daily-digest/lang.ts` has the same small
// helpers for that function.

import type { PushMessage, PushSender } from "./push.ts";

export type Lang = "de" | "en";

/** Anything but "en" is German. */
export function parseLang(value: unknown): Lang {
  return value === "en" ? "en" : "de";
}

/** Splits push addresses by the language of their phone, so that each group gets its own wording. */
export function groupByLanguage(tokens: string[], languages: Record<string, Lang>): Map<Lang, string[]> {
  const groups = new Map<Lang, string[]>();
  for (const token of tokens) {
    const lang = parseLang(languages[token]);
    groups.set(lang, [...(groups.get(lang) ?? []), token]);
  }
  return groups;
}

/**
 * The language for things that belong to the whole family (summaries of mails): English only if the family has
 * phones and every one of them is English; otherwise German. A failing look-up means German.
 */
export async function familyLanguage(tokens: string[], store: LanguageStore): Promise<Lang> {
  if (tokens.length === 0) return "de";
  const languages: Record<string, Lang> = await store.loadDeviceLanguages?.(tokens).catch(() => ({})) ?? {};
  return tokens.every((token) => parseLang(languages[token]) === "en") ? "en" : "de";
}

/** What `sendByLanguage` needs from a store: the languages (an extra) and the way to forget dead addresses. */
export interface LanguageStore {
  loadDeviceLanguages?(tokens: string[]): Promise<Record<string, Lang>>;
  deleteDeviceTokens(tokens: string[]): Promise<void>;
}

/**
 * Sends a push to these push addresses, each phone in its own language (`build` makes the message for one
 * language). A store without languages, or a failing look-up, means German for everybody. Addresses that Apple no
 * longer accepts are deleted.
 */
export async function sendByLanguage(
  tokens: string[],
  store: LanguageStore,
  push: PushSender,
  build: (lang: Lang) => PushMessage,
): Promise<void> {
  if (tokens.length === 0) return;
  const languages = await store.loadDeviceLanguages?.(tokens).catch(() => ({})) ?? {};
  for (const [lang, group] of groupByLanguage(tokens, languages)) {
    const { invalid } = await push(group, build(lang));
    if (invalid.length > 0) await store.deleteDeviceTokens(invalid);
  }
}

// The language of a phone's push messages. The app tells the backend when it registers its push address
// (table `device_tokens`, column `language`). A phone without a known language gets German, as before.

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

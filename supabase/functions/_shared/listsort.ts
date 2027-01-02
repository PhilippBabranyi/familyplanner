// Sorts a list of the family on request: puts the open items under headings in the order of a walk through the shop
// and finds doubles. Used by the Edge Function `text-intake`. Nothing is stored: the app shows the proposal and only
// saves it when the person agrees.

import { AnalysisUnavailable, parseModelAnswer } from "./analyze.ts";

export interface SortItem {
  id: string;
  name: string;
  quantity: string;
  /** The heading the item is under now; "" for none. */
  section: string;
}

export interface Placement {
  id: string;
  section: string;
}

export interface Merge {
  keepId: string;
  removeIds: string[];
  name: string;
  quantity: string;
}

/** `placements` are in the new order and contain every item that is not removed by a merge. */
export interface SortResult {
  placements: Placement[];
  merges: Merge[];
}

export interface SortInput {
  kind: string;
  items: SortItem[];
}

export type ListSorter = (input: SortInput) => Promise<SortResult | null>;

export const MAX_SORT_ITEMS = 300;
const FALLBACK_SECTION = "Sonstiges";

function text(value: unknown, max: number): string {
  return typeof value === "string" ? value.trim().slice(0, max) : "";
}

/**
 * Takes over what the model said and repairs it: only known items count, no item twice, no item lost (what the model
 * forgot goes to the end under its old heading), merges only between known items that are not used elsewhere.
 * Null if the answer has no sections at all.
 */
export function checkListSort(raw: unknown, items: SortItem[]): SortResult | null {
  if (typeof raw !== "object" || raw === null) return null;
  const r = raw as Record<string, unknown>;
  if (!Array.isArray(r.sections)) return null;
  const known = new Map(items.map((item) => [item.id, item]));

  // Merges first, so that removed items can be left out of the order.
  const merges: Merge[] = [];
  const removed = new Set<string>();
  const kept = new Set<string>();
  for (const entry of Array.isArray(r.merges) ? r.merges : []) {
    if (typeof entry !== "object" || entry === null) continue;
    const e = entry as Record<string, unknown>;
    const keepId = typeof e.keep === "string" ? e.keep : "";
    const keeper = known.get(keepId);
    if (!keeper || removed.has(keepId) || !Array.isArray(e.remove)) continue;
    const removeIds = [...new Set(e.remove.filter((id): id is string => typeof id === "string"))].filter((id) =>
      id !== keepId && known.has(id) && !removed.has(id) && !kept.has(id)
    );
    if (removeIds.length === 0) continue;
    removeIds.forEach((id) => removed.add(id));
    kept.add(keepId);
    merges.push({
      keepId,
      removeIds,
      name: text(e.name, 80) || keeper.name,
      quantity: text(e.quantity, 40),
    });
  }

  const placements: Placement[] = [];
  const placed = new Set<string>();
  for (const section of r.sections) {
    if (typeof section !== "object" || section === null) continue;
    const s = section as Record<string, unknown>;
    const title = text(s.title, 40) || FALLBACK_SECTION;
    if (!Array.isArray(s.ids)) continue;
    for (const id of s.ids) {
      if (typeof id !== "string" || !known.has(id) || placed.has(id) || removed.has(id)) continue;
      placed.add(id);
      placements.push({ id, section: title });
    }
  }
  for (const item of items) {
    if (placed.has(item.id) || removed.has(item.id)) continue;
    placements.push({ id: item.id, section: item.section });
  }
  return { placements, merges };
}

export const LIST_SORT_PROMPT =
  `You sort a list of a family. You get the open items of one list as JSON, with an id, a name, an amount and the heading each item is under now.
- Answer in German. Put every item under a heading ("section") and put the headings in a sensible order. The items may be named in German or in English ("milk", "2 bananas"): sort them the same way, and write the headings only with the German names given here, never in English.
- For a shopping list ("kind": "shopping") order the headings like a walk through a German supermarket: "Obst & Gemüse", "Brot & Backwaren", "Milch & Kühlregal", "Fleisch & Fisch", "Tiefkühl", "Konserven & Vorrat", "Backen", "Gewürze & Öle", "Getränke", "Haushalt", "Sonstiges". Use only the headings that are needed. Reuse a heading that the list already has when it fits.
- For another kind of list use the headings that are already there when they fit; otherwise make short headings that fit the content (for a packing list: "Kleidung", "Hygiene", "Technik", "Dokumente", ...).
- Inside a heading put things that belong together next to each other.
- "merges": only for items that are clearly the same thing ("Tomaten" and "2 Tomaten"). "keep" is the id that stays, "remove" are the ids that go, "name" is the name and "quantity" the added amount ("3", "500 g + 2 Stk" if the units differ). Never merge different things ("Milch" and "Hafermilch").
- Use every id once, only ids that were given, and never invent an item. Do not change the names of items that are not merged.
Answer with JSON only: {"sections":[{"title":"","ids":[""]}],"merges":[{"keep":"","remove":[""],"name":"","quantity":""}]}`;

/** Calls the Anthropic Messages API. API errors throw; an answer that cannot be read gives null. */
export function createListSorter(
  apiKey: string | undefined,
  model: string,
  fetchImpl: typeof fetch = fetch,
): ListSorter {
  return async (input) => {
    if (!apiKey) throw new AnalysisUnavailable("ANTHROPIC_API_KEY is not set");
    for (let attempt = 1; attempt <= 2; attempt++) {
      const response = await fetchImpl("https://api.anthropic.com/v1/messages", {
        method: "POST",
        headers: { "content-type": "application/json", "x-api-key": apiKey, "anthropic-version": "2023-06-01" },
        body: JSON.stringify({
          model,
          max_tokens: 8000,
          system: LIST_SORT_PROMPT,
          messages: [{ role: "user", content: JSON.stringify({ kind: input.kind, items: input.items }) }],
        }),
        signal: AbortSignal.timeout(30_000),
      });
      if (!response.ok) throw new AnalysisUnavailable(`Anthropic API answered with ${response.status}`);
      const data = await response.json();
      const blocks: { text?: string }[] = Array.isArray(data?.content) ? data.content : [];
      const parsed = parseModelAnswer(blocks.map((block) => block.text ?? "").join(""));
      if (parsed === null) continue;
      return checkListSort(parsed, input.items);
    }
    return null;
  };
}

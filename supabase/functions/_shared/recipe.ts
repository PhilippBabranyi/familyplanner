// Reads a photo of a recipe and returns its ingredients. Used by the Edge Function `text-intake` when the app asks
// for a recipe. Nothing is stored: the app scales the amounts and puts them on a shopping list.

import { AnalysisUnavailable, parseModelAnswer } from "./analyze.ts";

/** The headings of the shopping list in the app (see ShoppingGroup). */
export const RECIPE_GROUPS = ["Obst & Gemüse", "Backen", "Haushalt", "Sonstiges"] as const;
export type RecipeGroup = typeof RECIPE_GROUPS[number];

export interface RecipeIngredient {
  name: string;
  /** Amount for the portions of the recipe; null if the recipe gives none ("Salz nach Geschmack"). */
  amount: number | null;
  unit: string;
  group: RecipeGroup;
}

export interface Recipe {
  title: string;
  /** For how many portions the recipe is written; null if it does not say. */
  servings: number | null;
  ingredients: RecipeIngredient[];
}

export type RecipeReader = (image: { mediaType: string; data: string }) => Promise<Recipe | null>;

export const MAX_INGREDIENTS = 60;
export const MAX_SERVINGS = 100;

function text(value: unknown, max: number): string {
  return typeof value === "string" ? value.trim().slice(0, max) : "";
}

/** Takes over what the model said, repairs what can be repaired and drops the rest. Null if no ingredient is left. */
export function checkRecipe(raw: unknown): Recipe | null {
  if (typeof raw !== "object" || raw === null) return null;
  const r = raw as Record<string, unknown>;
  if (!Array.isArray(r.ingredients)) return null;
  const ingredients: RecipeIngredient[] = [];
  for (const entry of r.ingredients) {
    if (typeof entry !== "object" || entry === null) continue;
    const e = entry as Record<string, unknown>;
    const name = text(e.name, 80);
    if (!name) continue;
    const amount = typeof e.amount === "number" && Number.isFinite(e.amount) && e.amount > 0 ? e.amount : null;
    const group = RECIPE_GROUPS.find((candidate) => candidate === e.group) ?? "Sonstiges";
    ingredients.push({ name, amount, unit: text(e.unit, 12), group });
    if (ingredients.length === MAX_INGREDIENTS) break;
  }
  if (ingredients.length === 0) return null;
  const servings = typeof r.servings === "number" && Number.isInteger(r.servings) && r.servings >= 1 &&
      r.servings <= MAX_SERVINGS
    ? r.servings
    : null;
  return { title: text(r.title, 80) || "Rezept", servings, ingredients };
}

export const RECIPE_PROMPT =
  `You read a photo of a recipe (cookbook page, magazine, screenshot, handwritten card) for a family's shopping list.
- Find the list of ingredients and the number of servings the recipe is written for. Read all text on the photo.
- Answer in German. Keep the names short and in the singular or the usual form on a shopping list ("Zwiebel", "Mehl"), without preparation hints ("fein gehackt").
- "amount" is a number for the servings of the recipe, "unit" is the unit as written ("g", "ml", "EL", "TL", "Stk", "Bund", "Dose"), or "" for pieces. Convert fractions to decimals (1/2 = 0.5). If the recipe gives no amount ("Salz nach Geschmack"), "amount" is null. Never invent an amount.
- "servings" is the number of servings or people of the recipe as an integer. If the recipe does not say, it is null. Never guess.
- "group" is the area of the supermarket: "Obst & Gemüse" (fruit, vegetables, herbs), "Backen" (flour, sugar, baking powder, chocolate, nuts), "Haushalt" (non-food), or "Sonstiges" for everything else.
- Only list what has to be bought. Leave out water and the headings of the recipe.
- If the photo shows no recipe with ingredients, answer with an empty list of ingredients.
Answer with JSON only: {"title":"","servings":null,"ingredients":[{"name":"","amount":null,"unit":"","group":"Sonstiges"}]}`;

/** Calls the Anthropic Messages API with the photo. API errors throw; an answer without a recipe gives null. */
export function createRecipeReader(
  apiKey: string | undefined,
  model: string,
  fetchImpl: typeof fetch = fetch,
): RecipeReader {
  return async (image) => {
    if (!apiKey) throw new AnalysisUnavailable("ANTHROPIC_API_KEY is not set");
    for (let attempt = 1; attempt <= 2; attempt++) {
      const response = await fetchImpl("https://api.anthropic.com/v1/messages", {
        method: "POST",
        headers: { "content-type": "application/json", "x-api-key": apiKey, "anthropic-version": "2023-06-01" },
        body: JSON.stringify({
          model,
          max_tokens: 8000,
          system: RECIPE_PROMPT,
          messages: [{
            role: "user",
            content: [
              { type: "image", source: { type: "base64", media_type: image.mediaType, data: image.data } },
              { type: "text", text: "Read the ingredients of this recipe." },
            ],
          }],
        }),
        signal: AbortSignal.timeout(30_000),
      });
      if (!response.ok) throw new AnalysisUnavailable(`Anthropic API answered with ${response.status}`);
      const data = await response.json();
      const blocks: { text?: string }[] = Array.isArray(data?.content) ? data.content : [];
      const parsed = parseModelAnswer(blocks.map((block) => block.text ?? "").join(""));
      if (parsed === null) continue;
      return checkRecipe(parsed);
    }
    return null;
  };
}

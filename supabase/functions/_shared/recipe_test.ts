// Run with: deno test --allow-env supabase/functions/_shared
import { assertEquals, assertRejects, assertStringIncludes } from "jsr:@std/assert@1";
import { AnalysisUnavailable } from "./analyze.ts";
import { checkRecipe, createRecipeReader, RECIPE_PROMPT, type Recipe } from "./recipe.ts";

const image = { mediaType: "image/jpeg", data: "AAAA" };

const good: Recipe = {
  title: "Pfannkuchen",
  servings: 4,
  ingredients: [
    { name: "Mehl", amount: 250, unit: "g", group: "Backen" },
    { name: "Milch", amount: 0.5, unit: "l", group: "Sonstiges" },
    { name: "Eier", amount: 3, unit: "", group: "Sonstiges" },
    { name: "Salz", amount: null, unit: "", group: "Sonstiges" },
  ],
};

Deno.test("a good recipe is taken over as it is", () => {
  assertEquals(checkRecipe(good), good);
});

Deno.test("no ingredients means no recipe", () => {
  assertEquals(checkRecipe({ title: "Nichts", servings: 2, ingredients: [] }), null);
  assertEquals(checkRecipe({ title: "Nichts", servings: 2 }), null);
  assertEquals(checkRecipe("text"), null);
  assertEquals(checkRecipe(null), null);
});

Deno.test("a missing or silly number of portions becomes null, so the app can ask", () => {
  for (const servings of [0, -2, 500, 2.5, "vier", null, undefined]) {
    assertEquals(checkRecipe({ ...good, servings })?.servings, null, String(servings));
  }
  assertEquals(checkRecipe({ ...good, servings: 6 })?.servings, 6);
});

Deno.test("ingredients without a name or with a silly amount are repaired or dropped", () => {
  const recipe = checkRecipe({
    title: "  Suppe  ",
    servings: 4,
    ingredients: [
      { name: "  Zwiebeln ", amount: 2, unit: "Stk", group: "Obst & Gemüse" },
      { name: "", amount: 1, unit: "g", group: "Backen" },
      { name: "Öl", amount: -3, unit: "EL", group: "Sonstiges" },
      { name: "Pfeffer", amount: "viel", unit: 5, group: "Gewürze" },
      { name: "Butter", amount: 0, unit: "g", group: "Backen" },
      "kaputt",
    ],
  });
  assertEquals(recipe?.title, "Suppe");
  assertEquals(recipe?.ingredients, [
    { name: "Zwiebeln", amount: 2, unit: "Stk", group: "Obst & Gemüse" },
    { name: "Öl", amount: null, unit: "EL", group: "Sonstiges" },
    { name: "Pfeffer", amount: null, unit: "", group: "Sonstiges" },
    { name: "Butter", amount: null, unit: "g", group: "Backen" },
  ]);
});

Deno.test("a recipe without title still works and the list of ingredients is limited", () => {
  const many = Array.from({ length: 100 }, (_, i) => ({ name: `Zutat ${i}`, amount: 1, unit: "g", group: "Backen" }));
  const recipe = checkRecipe({ servings: 4, ingredients: many });
  assertEquals(recipe?.title, "Rezept");
  assertEquals(recipe?.ingredients.length, 60);
});

function fakeFetch(answer: unknown, status = 200) {
  const calls: { url: string; body: Record<string, unknown> }[] = [];
  const impl = ((url: string, init: RequestInit) => {
    calls.push({ url, body: JSON.parse(init.body as string) });
    return Promise.resolve(
      new Response(JSON.stringify({ content: [{ type: "text", text: JSON.stringify(answer) }], stop_reason: "end_turn" }), {
        status,
      }),
    );
  }) as unknown as typeof fetch;
  return { impl, calls };
}

Deno.test("the photo goes to the model and the recipe comes back checked", async () => {
  const { impl, calls } = fakeFetch(good);
  const read = createRecipeReader("key", "model-x", impl);
  assertEquals(await read(image), good);
  assertEquals(calls.length, 1);
  const content = (calls[0].body.messages as { content: { type: string }[] }[])[0].content;
  assertEquals(content[0].type, "image");
  assertEquals(calls[0].body.model, "model-x");
  assertEquals(calls[0].body.system, RECIPE_PROMPT);
});

Deno.test("the prompt asks for German names, the portions of the recipe and no invented amounts", () => {
  assertStringIncludes(RECIPE_PROMPT, "German");
  assertStringIncludes(RECIPE_PROMPT, "servings");
  assertStringIncludes(RECIPE_PROMPT, "null");
});

Deno.test("an answer without a recipe gives null", async () => {
  const { impl } = fakeFetch({ title: "x", servings: 2, ingredients: [] });
  assertEquals(await createRecipeReader("key", "m", impl)(image), null);
});

Deno.test("a failing model or a missing key is reported, not hidden", async () => {
  const failing = fakeFetch(good, 500);
  await assertRejects(() => createRecipeReader("key", "m", failing.impl)(image), AnalysisUnavailable);
  await assertRejects(() => createRecipeReader(undefined, "m", fakeFetch(good).impl)(image), AnalysisUnavailable);
});

// Run with: TEXT_INTAKE_TEST=1 deno test --allow-env supabase/functions/text-intake
import { assertEquals } from "jsr:@std/assert@1";
import type { Analyzer } from "../_shared/analyze.ts";
import type { Recipe, RecipeReader } from "../_shared/recipe.ts";
import { type Dependencies, handleRequest, type NewRow, type Store } from "./index.ts";

const recipe: Recipe = {
  title: "Pfannkuchen",
  servings: 4,
  ingredients: [{ name: "Mehl", amount: 250, unit: "g", group: "Backen" }],
};

function setup(options: { reader?: RecipeReader | null; person?: boolean } = {}) {
  const saved: NewRow[] = [];
  const pushes: string[][] = [];
  const analyzed: string[] = [];
  const read: string[] = [];
  const languages: (string | undefined)[] = [];
  const store: Store = {
    authenticate: () => Promise.resolve(options.person === false ? null : { userId: "u1", familyId: "f1" }),
    countRecent: () => Promise.resolve(0),
    loadContext: () => Promise.resolve(""),
    loadAppointments: () => Promise.resolve([]),
    saveItems: (rows) => {
      saved.push(...rows);
      return Promise.resolve(rows.length);
    },
    loadDeviceTokens: () => Promise.resolve(["phone"]),
    deleteDeviceTokens: () => Promise.resolve(),
    countOpenSuggestions: () => Promise.resolve(1),
  };
  const analyze: Analyzer = (input) => {
    analyzed.push(input.body);
    return Promise.resolve([]);
  };
  const reader: RecipeReader = options.reader === undefined
    ? (image, lang) => {
      read.push(image.data);
      languages.push(lang);
      return Promise.resolve(recipe);
    }
    : (options.reader as RecipeReader);
  const deps: Dependencies = {
    store,
    analyze,
    push: (tokens) => {
      pushes.push(tokens);
      return Promise.resolve({ invalid: [] });
    },
    today: () => "2026-12-20",
    now: () => new Date("2026-12-20T20:00:00Z"),
    ...(options.reader === null ? {} : { readRecipe: reader }),
  };
  return { deps, saved, pushes, analyzed, read, languages };
}

const call = (deps: Dependencies, body: unknown, headers: Record<string, string> = { authorization: "Bearer jwt" }) =>
  handleRequest(
    new Request("https://example.test/text-intake", { method: "POST", headers, body: JSON.stringify(body) }),
    deps,
  );

const photo = { mediaType: "image/jpeg", data: "AAAA" };

Deno.test("a recipe photo comes back as a recipe and nothing lands in the bell", async () => {
  const { deps, saved, pushes, analyzed, read } = setup();
  const response = await call(deps, { image: photo, recipe: true });
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { recipe });
  assertEquals(read, ["AAAA"]);
  assertEquals(saved.length, 0);
  assertEquals(pushes.length, 0);
  assertEquals(analyzed.length, 0);
});

Deno.test("a photo without a recipe on it gives recipe null", async () => {
  const { deps } = setup({ reader: () => Promise.resolve(null) });
  const response = await call(deps, { image: photo, recipe: true });
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { recipe: null });
});

Deno.test("a recipe call needs a login", async () => {
  const { deps, read } = setup();
  assertEquals((await call(deps, { image: photo, recipe: true }, {})).status, 401);
  assertEquals((await call(setup({ person: false }).deps, { image: photo, recipe: true })).status, 401);
  assertEquals(read.length, 0);
});

Deno.test("a recipe call needs a photo", async () => {
  const { deps, read } = setup();
  assertEquals((await call(deps, { text: "Mehl, Eier", recipe: true })).status, 400);
  assertEquals((await call(deps, { image: { mediaType: "image/gif", data: "x" }, recipe: true })).status, 400);
  assertEquals(read.length, 0);
});

Deno.test("when the model is down the app is told to try again", async () => {
  const { deps } = setup({ reader: () => Promise.reject(new Error("api down")) });
  assertEquals((await call(deps, { image: photo, recipe: true })).status, 503);
});

Deno.test("without a recipe reader the function says it is unavailable", async () => {
  const { deps } = setup({ reader: null });
  assertEquals((await call(deps, { image: photo, recipe: true })).status, 503);
});

Deno.test("a normal photo still goes the old way", async () => {
  const { deps, read } = setup();
  const response = await call(deps, { image: photo });
  assertEquals(response.status, 200);
  assertEquals(read.length, 0);
});

Deno.test("the language of the app goes to the recipe reader; without one it is German", async () => {
  const { deps, languages } = setup();
  const photo = { mediaType: "image/jpeg", data: "AAAA" };
  await call(deps, { image: photo, recipe: true, language: "en" });
  await call(deps, { image: photo, recipe: true });
  await call(deps, { image: photo, recipe: true, language: "fr" });
  assertEquals(languages, ["en", "de", "de"]);
});

// Run with: TEXT_INTAKE_TEST=1 deno test --allow-env supabase/functions/text-intake
import { assertEquals } from "jsr:@std/assert@1";
import type { Analyzer } from "../_shared/analyze.ts";
import type { ListSorter, SortInput, SortResult } from "../_shared/listsort.ts";
import { type Dependencies, handleRequest, type NewRow, type Store } from "./index.ts";

const result: SortResult = {
  placements: [{ id: "a", section: "Obst & Gemüse" }],
  merges: [],
};

function setup(options: { sorter?: ListSorter | null; person?: boolean } = {}) {
  const saved: NewRow[] = [];
  const pushes: string[][] = [];
  const analyzed: string[] = [];
  const sorted: SortInput[] = [];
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
  const sorter: ListSorter = options.sorter === undefined
    ? (input) => {
      sorted.push(input);
      return Promise.resolve(result);
    }
    : (options.sorter as ListSorter);
  const deps: Dependencies = {
    store,
    analyze,
    push: (tokens) => {
      pushes.push(tokens);
      return Promise.resolve({ invalid: [] });
    },
    today: () => "2026-12-22",
    now: () => new Date("2026-12-22T08:00:00Z"),
    ...(options.sorter === null ? {} : { sortList: sorter }),
  };
  return { deps, saved, pushes, analyzed, sorted };
}

const call = (deps: Dependencies, body: unknown, headers: Record<string, string> = { authorization: "Bearer jwt" }) =>
  handleRequest(
    new Request("https://example.test/text-intake", { method: "POST", headers, body: JSON.stringify(body) }),
    deps,
  );

const items = [{ id: "a", name: "Tomaten", quantity: "", section: "" }];

Deno.test("a list comes back sorted and nothing lands in the bell", async () => {
  const { deps, saved, pushes, analyzed, sorted } = setup();
  const response = await call(deps, { sortList: { kind: "shopping", items } });
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { sorted: result });
  assertEquals(sorted, [{ kind: "shopping", items }]);
  assertEquals(saved.length, 0);
  assertEquals(pushes.length, 0);
  assertEquals(analyzed.length, 0);
});

Deno.test("sorting needs a login", async () => {
  const { deps, sorted } = setup();
  assertEquals((await call(deps, { sortList: { kind: "shopping", items } }, {})).status, 401);
  assertEquals((await call(setup({ person: false }).deps, { sortList: { kind: "shopping", items } })).status, 401);
  assertEquals(sorted.length, 0);
});

Deno.test("sorting needs items, and not too many", async () => {
  const { deps, sorted } = setup();
  assertEquals((await call(deps, { sortList: { kind: "shopping" } })).status, 400);
  assertEquals((await call(deps, { sortList: { kind: "shopping", items: [] } })).status, 400);
  const many = Array.from({ length: 301 }, (_, i) => ({ id: `i${i}`, name: "x", quantity: "", section: "" }));
  assertEquals((await call(deps, { sortList: { kind: "shopping", items: many } })).status, 400);
  assertEquals(sorted.length, 0);
});

Deno.test("an item without id or name is refused", async () => {
  const { deps, sorted } = setup();
  assertEquals((await call(deps, { sortList: { kind: "x", items: [{ name: "Milch" }] } })).status, 400);
  assertEquals((await call(deps, { sortList: { kind: "x", items: [{ id: "a", name: "  " }] } })).status, 400);
  assertEquals(sorted.length, 0);
});

Deno.test("when the model is down the app is told to try again", async () => {
  const { deps } = setup({ sorter: () => Promise.reject(new Error("api down")) });
  assertEquals((await call(deps, { sortList: { kind: "shopping", items } })).status, 503);
});

Deno.test("without a sorter the function says it is unavailable", async () => {
  const { deps } = setup({ sorter: null });
  assertEquals((await call(deps, { sortList: { kind: "shopping", items } })).status, 503);
});

Deno.test("an answer the model could not give is null, not an error", async () => {
  const { deps } = setup({ sorter: () => Promise.resolve(null) });
  const response = await call(deps, { sortList: { kind: "shopping", items } });
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { sorted: null });
});

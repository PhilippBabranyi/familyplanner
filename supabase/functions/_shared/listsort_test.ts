import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { checkListSort, LIST_SORT_PROMPT, type SortItem } from "./listsort.ts";

const items: SortItem[] = [
  { id: "a", name: "Tomaten", quantity: "", section: "" },
  { id: "b", name: "2 Tomaten", quantity: "", section: "" },
  { id: "c", name: "Seife", quantity: "", section: "Haushalt" },
  { id: "d", name: "Milch", quantity: "1 l", section: "" },
];

Deno.test("the order and the headings of the model are taken over", () => {
  const result = checkListSort({
    sections: [{ title: "Milch & Kühlregal", ids: ["d"] }, { title: "Haushalt", ids: ["c", "a", "b"] }],
  }, items);
  assertEquals(result?.placements.map((p) => `${p.section}:${p.id}`), [
    "Milch & Kühlregal:d",
    "Haushalt:c",
    "Haushalt:a",
    "Haushalt:b",
  ]);
});

Deno.test("an item the model forgot is not lost: it goes to the end under its old heading", () => {
  const result = checkListSort({ sections: [{ title: "Obst & Gemüse", ids: ["a"] }] }, items);
  assertEquals(result?.placements.map((p) => p.id), ["a", "b", "c", "d"]);
  assertEquals(result?.placements.find((p) => p.id === "c")?.section, "Haushalt");
});

Deno.test("an unknown id is dropped and an id used twice counts once", () => {
  const result = checkListSort({ sections: [{ title: "X", ids: ["a", "zzz", "a"] }, { title: "Y", ids: ["a", "b"] }] }, items);
  assertEquals(result?.placements.filter((p) => p.id === "a").length, 1);
  assertEquals(result?.placements.some((p) => p.id === "zzz"), false);
  assertEquals(result?.placements.find((p) => p.id === "a")?.section, "X");
});

Deno.test("a heading without a title becomes Sonstiges and a long title is cut", () => {
  const result = checkListSort({ sections: [{ title: " ", ids: ["a"] }, { title: "x".repeat(100), ids: ["b"] }] }, items);
  assertEquals(result?.placements[0].section, "Sonstiges");
  assertEquals(result?.placements[1].section.length, 40);
});

Deno.test("a merge takes the removed item out of the order", () => {
  const result = checkListSort({
    sections: [{ title: "Obst & Gemüse", ids: ["a", "b"] }],
    merges: [{ keep: "a", remove: ["b"], name: "Tomaten", quantity: "3" }],
  }, items);
  assertEquals(result?.merges, [{ keepId: "a", removeIds: ["b"], name: "Tomaten", quantity: "3" }]);
  assertEquals(result?.placements.some((p) => p.id === "b"), false);
  assertEquals(result?.placements.some((p) => p.id === "a"), true);
});

Deno.test("a merge with an unknown item, or that removes the kept item, is ignored", () => {
  const result = checkListSort({
    sections: [{ title: "X", ids: ["a", "b"] }],
    merges: [
      { keep: "zzz", remove: ["a"], name: "?", quantity: "" },
      { keep: "a", remove: ["a"], name: "?", quantity: "" },
      { keep: "a", remove: ["zzz"], name: "?", quantity: "" },
    ],
  }, items);
  assertEquals(result?.merges, []);
  assertEquals(result?.placements.length, 4);
});

Deno.test("an item cannot be removed twice or kept after it was removed", () => {
  const result = checkListSort({
    sections: [{ title: "X", ids: ["a", "b", "c"] }],
    merges: [
      { keep: "a", remove: ["b"], name: "A", quantity: "" },
      { keep: "c", remove: ["b"], name: "C", quantity: "" },
      { keep: "b", remove: ["c"], name: "B", quantity: "" },
    ],
  }, items);
  assertEquals(result?.merges.length, 1);
});

Deno.test("the name of a merge falls back to the kept item", () => {
  const result = checkListSort({
    sections: [{ title: "X", ids: ["a"] }],
    merges: [{ keep: "a", remove: ["b"], name: "", quantity: "" }],
  }, items);
  assertEquals(result?.merges[0].name, "Tomaten");
});

Deno.test("an answer without sections gives null", () => {
  assertEquals(checkListSort({}, items), null);
  assertEquals(checkListSort("x", items), null);
  assertEquals(checkListSort(null, items), null);
});

Deno.test("English item names are sorted under the German headings of the app", () => {
  assertStringIncludes(LIST_SORT_PROMPT, "in German or in English");
  assertStringIncludes(LIST_SORT_PROMPT, "never in English");
  assertStringIncludes(LIST_SORT_PROMPT, '"Milch & Kühlregal"');
});

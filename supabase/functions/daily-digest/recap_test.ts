import { assertEquals } from "jsr:@std/assert@1";
import { monthlyRecap, previousMonth, recapDay } from "./recap.ts";

const NOVEMBER = previousMonth("2026-12-01");

Deno.test("the recap is due on the first of a month only", () => {
  assertEquals(recapDay("2026-12-01"), true);
  assertEquals(recapDay("2026-12-02"), false);
  assertEquals(recapDay("2026-12-11"), false);
});

Deno.test("the recap looks back at the month before", () => {
  assertEquals(NOVEMBER, { start: "2026-11-01", end: "2026-12-01", name: "November", nameEn: "November" });
});

Deno.test("in January the recap looks back at December of the year before", () => {
  assertEquals(previousMonth("2027-01-01"), { start: "2026-12-01", end: "2027-01-01", name: "Dezember", nameEn: "December" });
});

Deno.test("the recap names the finished tasks per person, most first, and what is still open", () => {
  const finished = [
    ...Array(2).fill({ assignee: "Alex" }),
    ...Array(3).fill({ assignee: "Sam" }),
  ];
  assertEquals(monthlyRecap(NOVEMBER, finished, 2), {
    title: "Rückblick November",
    body: "5 Aufgaben erledigt (Sam 3, Alex 2), 2 noch offen.",
  });
});

Deno.test("tasks without an owner are counted too", () => {
  const message = monthlyRecap(NOVEMBER, [{ assignee: "Alex" }, { assignee: null }], 0);
  assertEquals(message?.body, "2 Aufgaben erledigt (Alex 1, ohne Zuständigen 1), nichts mehr offen.");
});

Deno.test("one task is not called tasks", () => {
  assertEquals(monthlyRecap(NOVEMBER, [{ assignee: "Alex" }], 1)?.body, "1 Aufgabe erledigt (Alex 1), 1 noch offen.");
});

Deno.test("a month without finished tasks gets no recap", () => {
  assertEquals(monthlyRecap(NOVEMBER, [], 4), null);
});

Deno.test("the recap reads English for an English phone, with the same numbers", () => {
  const finished = [...Array(2).fill({ assignee: "Alex" }), ...Array(3).fill({ assignee: "Sam" })];
  assertEquals(monthlyRecap(NOVEMBER, finished, 2, "en"), {
    title: "Recap November",
    body: "5 tasks done (Sam 3, Alex 2), 2 still open.",
  });
  assertEquals(monthlyRecap(NOVEMBER, [{ assignee: "Alex" }, { assignee: null }], 0, "en")?.body,
    "2 tasks done (Alex 1, unassigned 1), nothing left open.");
  assertEquals(monthlyRecap(NOVEMBER, [{ assignee: "Alex" }], 1, "en")?.body, "1 task done (Alex 1), 1 still open.");
});

Deno.test("the English recap names the English month and stays quiet when nothing was finished", () => {
  assertEquals(monthlyRecap(previousMonth("2027-01-01"), [{ assignee: "Sam" }], 0, "en")?.title, "Recap December");
  assertEquals(monthlyRecap(NOVEMBER, [], 3, "en"), null);
});

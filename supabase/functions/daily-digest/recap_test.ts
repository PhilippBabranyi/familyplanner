import { assertEquals } from "jsr:@std/assert@1";
import { monthlyRecap, previousMonth, recapDay } from "./recap.ts";

const NOVEMBER = previousMonth("2026-12-01");

Deno.test("the recap is due on the first of a month only", () => {
  assertEquals(recapDay("2026-12-01"), true);
  assertEquals(recapDay("2026-12-02"), false);
  assertEquals(recapDay("2026-12-11"), false);
});

Deno.test("the recap looks back at the month before", () => {
  assertEquals(NOVEMBER, { start: "2026-11-01", end: "2026-12-01", name: "November" });
});

Deno.test("in January the recap looks back at December of the year before", () => {
  assertEquals(previousMonth("2027-01-01"), { start: "2026-12-01", end: "2027-01-01", name: "Dezember" });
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

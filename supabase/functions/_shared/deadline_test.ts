// Run with: MAIL_INTAKE_TEST=1 deno test --allow-env supabase/functions/_shared
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { type AnalyzeInput, createAnthropicAnalyzer, SYSTEM_PROMPT, type Suggestion } from "./analyze.ts";

// "Anmeldung bis 15.12." is a deadline: the task is due two days before it, so that there is time to do it.
const input = (today: string): AnalyzeInput => ({
  sender: "Club <club@example.test>",
  subject: "Swimming course",
  receivedAt: "2026-12-01T08:00:00.000Z",
  body: "Please register until 15 December.",
  context: "",
  today,
});

function fake(answer: unknown): typeof fetch {
  return (() =>
    Promise.resolve(
      new Response(JSON.stringify({ content: [{ type: "text", text: JSON.stringify(answer) }] }), { status: 200 }),
    )) as typeof fetch;
}

const task = (extra: Record<string, unknown> = {}) => ({
  suggestions: [{
    kind: "task", title: "Schwimmkurs anmelden", date: "2026-12-15", time: null, amount: null, currency: null,
    summary: "Anmeldung bis 15.12.", ...extra,
  }],
});

async function run(answer: unknown, today = "2026-12-10"): Promise<Suggestion[]> {
  return await createAnthropicAnalyzer("key", "model", fake(answer))(input(today));
}

Deno.test("a deadline makes the task due two days before it, and the title names the deadline", async () => {
  const [result] = await run(task({ deadline: "2026-12-15" }));
  assertEquals(result.date, "2026-12-13");
  assertEquals(result.title, "Schwimmkurs anmelden (bis 15.12.)");
  assertEquals(result.kind, "task");
});

Deno.test("the result carries no extra field for the deadline", async () => {
  const [result] = await run(task({ deadline: "2026-12-15" }));
  assertEquals(Object.keys(result).sort(), ["amount", "currency", "date", "kind", "summary", "time", "title"]);
});

Deno.test("a deadline in less than two days is due today", async () => {
  const [result] = await run(task({ deadline: "2026-12-15" }), "2026-12-14");
  assertEquals(result.date, "2026-12-14");
  assertEquals(result.title, "Schwimmkurs anmelden (bis 15.12.)");
});

Deno.test("a deadline today is due today", async () => {
  const [result] = await run(task({ deadline: "2026-12-15" }), "2026-12-15");
  assertEquals(result.date, "2026-12-15");
});

Deno.test("exactly two days ahead is due today", async () => {
  const [result] = await run(task({ deadline: "2026-12-15" }), "2026-12-13");
  assertEquals(result.date, "2026-12-13");
});

Deno.test("a deadline that has passed changes nothing", async () => {
  const [result] = await run(task({ deadline: "2026-12-15" }), "2026-12-20");
  assertEquals(result.date, "2026-12-15");
  assertEquals(result.title, "Schwimmkurs anmelden");
});

Deno.test("two days before works across the turn of the year", async () => {
  const [result] = await run(task({ deadline: "2027-01-01", date: "2027-01-01" }), "2026-12-20");
  assertEquals(result.date, "2026-12-30");
  assertEquals(result.title, "Schwimmkurs anmelden (bis 01.01.)");
});

Deno.test("two days before works across the end of a month and a leap day", async () => {
  const [march] = await run(task({ deadline: "2028-03-01", date: "2028-03-01" }), "2028-02-01");
  assertEquals(march.date, "2028-02-28");
});

Deno.test("a title that already names the deadline is not extended", async () => {
  const [result] = await run(task({ deadline: "2026-12-15", title: "Anmeldung bis 15.12." }));
  assertEquals(result.title, "Anmeldung bis 15.12.");
  assertEquals(result.date, "2026-12-13");
});

Deno.test("a deadline without a due date still gets one", async () => {
  const [result] = await run(task({ deadline: "2026-12-15", date: null }));
  assertEquals(result.date, "2026-12-13");
});

Deno.test("an event keeps its day even if the model sends a deadline", async () => {
  const [result] = await run(task({ kind: "event", time: "10:00", deadline: "2026-12-15" }));
  assertEquals(result.date, "2026-12-15");
  assertEquals(result.title, "Schwimmkurs anmelden");
});

Deno.test("a deadline that is not a date is ignored and the suggestion stays", async () => {
  const [result] = await run(task({ deadline: "bald" }));
  assertEquals(result.kind, "task");
  assertEquals(result.date, "2026-12-15");
  assertEquals(result.title, "Schwimmkurs anmelden");
});

Deno.test("a task without a deadline is untouched", async () => {
  const [result] = await run(task());
  assertEquals(result.date, "2026-12-15");
  assertEquals(result.title, "Schwimmkurs anmelden");
});

Deno.test("with several suggestions only the one with a deadline moves", async () => {
  const answer = {
    suggestions: [
      { ...task({ deadline: "2026-12-15" }).suggestions[0] },
      {
        kind: "event", title: "Elternabend", date: "2026-12-16", time: "19:00", amount: null, currency: null,
        summary: "Elternabend.",
      },
    ],
  };
  const result = await run(answer);
  assertEquals(result.map((s) => s.date), ["2026-12-13", "2026-12-16"]);
});

Deno.test("the model is told what a deadline is", () => {
  assertStringIncludes(SYSTEM_PROMPT, '"deadline"');
  assertStringIncludes(SYSTEM_PROMPT, "two days before");
});

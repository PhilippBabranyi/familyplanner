import { assertEquals } from "jsr:@std/assert@1";
import { createAnthropicAnalyzer, mergeSameDayPayment, SYSTEM_PROMPT, type Suggestion } from "./analyze.ts";

const show: Suggestion = {
  kind: "event", title: "Puppet show", date: "2026-12-20", time: "15:00", amount: null, currency: null,
  summary: "Puppet theatre in the town hall. Doors open 14:45.",
};
const entry: Suggestion = {
  kind: "task", title: "Pay entry (3 EUR per person)", date: "2026-12-20", time: null, amount: 3, currency: "EUR",
  summary: "Tickets only at the box office, bring 3 EUR per person in cash.",
};
const gift: Suggestion = {
  kind: "task", title: "Buy a gift", date: "2026-12-17", time: null, amount: null, currency: null,
  summary: "Gift for the party.",
};

Deno.test("a payment task on the day of the event becomes part of the event", () => {
  const out = mergeSameDayPayment([show, entry]);
  assertEquals(out.length, 1);
  assertEquals(out[0].kind, "event");
  assertEquals(out[0].amount, 3);
  assertEquals(out[0].currency, "EUR");
  assertEquals(out[0].summary.includes("bring 3 EUR per person in cash"), true);
  assertEquals(out[0].summary.includes("Doors open 14:45"), true);
});

Deno.test("the order of the entries does not matter", () => {
  assertEquals(mergeSameDayPayment([entry, show]).map((s) => s.kind), ["event"]);
});

Deno.test("a payment task on another day stays a task", () => {
  const early = { ...entry, date: "2026-12-18" };
  assertEquals(mergeSameDayPayment([show, early]).length, 2);
});

Deno.test("a task with a deadline is a real payment task and stays", () => {
  const invoice = { ...entry, deadline: "2026-12-20" };
  assertEquals(mergeSameDayPayment([show, invoice]).length, 2);
});

Deno.test("a task without an amount stays, a gift task before the party stays", () => {
  const out = mergeSameDayPayment([show, entry, gift]);
  assertEquals(out.map((s) => s.title), ["Puppet show", "Buy a gift"]);
  assertEquals(mergeSameDayPayment([show, { ...gift, date: "2026-12-20" }]).length, 2);
});

Deno.test("an event that already has an amount keeps it and the task stays", () => {
  const paid = { ...show, amount: 5, currency: "EUR" };
  assertEquals(mergeSameDayPayment([paid, entry]).length, 2);
});

Deno.test("without an event nothing changes", () => {
  assertEquals(mergeSameDayPayment([entry, gift]).length, 2);
});

Deno.test("the summary is not repeated when the event already says it", () => {
  const same = { ...show, summary: entry.summary };
  assertEquals(mergeSameDayPayment([same, entry])[0].summary, entry.summary);
});

Deno.test("two payment tasks on the day: the first merges, the second stays", () => {
  const second = { ...entry, title: "Pay parking", amount: 2 };
  const out = mergeSameDayPayment([show, entry, second]);
  assertEquals(out.map((s) => s.title), ["Puppet show", "Pay parking"]);
  assertEquals(out[0].amount, 3);
});

Deno.test("a photo of an invitation with an entry fee gives one complete entry", async () => {
  const answer = { suggestions: [show, entry].map((s) => ({ ...s })) };
  const fetchFake = (() =>
    Promise.resolve(
      new Response(JSON.stringify({ content: [{ type: "text", text: JSON.stringify(answer) }] }), { status: 200 }),
    )) as typeof fetch;
  const analyze = createAnthropicAnalyzer("key", "model", fetchFake);
  const out = await analyze({
    sender: "Photo", subject: "Photo", receivedAt: "2026-12-19T11:00:00.000Z", body: "", context: "",
    today: "2026-12-19", image: { mediaType: "image/jpeg", data: "AAAA" },
  });
  assertEquals(out.length, 1);
  assertEquals(out[0].kind, "event");
  assertEquals(out[0].amount, 3);
});

Deno.test("the prompt tells the model to keep a fee at the door inside the event", () => {
  assertEquals(SYSTEM_PROMPT.includes("entry fee"), true);
});

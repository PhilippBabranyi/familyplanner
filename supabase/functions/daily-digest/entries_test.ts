import { assertEquals } from "jsr:@std/assert@1";
import { entryPushes, type Member, type NewEntry, recipientsOf, whenText } from "./entries.ts";

const alex: Member = { userId: "u-alex", name: "Alex" };
const sam: Member = { userId: "u-sam", name: "Sam" };
const lou: Member = { userId: "u-lou", name: "Lou" };
const members = [alex, sam, lou];

const entry = (patch: Partial<NewEntry> = {}): NewEntry => ({
  kind: "event", title: "Dentist", date: "2026-12-03", time: "09:30:00", assignee: null, author: "u-sam", ...patch,
});

Deno.test("an entry for nobody in particular is told to everybody except the author", () => {
  assertEquals(recipientsOf(entry(), members).map((m) => m.userId), ["u-alex", "u-lou"]);
});

Deno.test("an entry for one person is told to that person only", () => {
  assertEquals(recipientsOf(entry({ assignee: "u-lou" }), members).map((m) => m.userId), ["u-lou"]);
});

Deno.test("what somebody enters for themselves tells nobody", () => {
  assertEquals(recipientsOf(entry({ assignee: "u-sam" }), members), []);
  assertEquals(entryPushes([entry({ assignee: "u-sam" })], members), []);
});

Deno.test("a single entry says what it is, from whom, and opens its day", () => {
  const [push] = entryPushes([entry({ assignee: "u-alex" })], members);
  assertEquals(push.userId, "u-alex");
  assertEquals(push.message.title, "🆕 Neuer Termin von Sam");
  assertEquals(push.message.body, "Dentist (3.12. um 09:30)");
  assertEquals(push.message.day, "2026-12-03");
});

Deno.test("a task has its own wording and may come without a day", () => {
  const [push] = entryPushes([entry({ kind: "task", title: "Pay school", date: null, time: null, assignee: "u-lou" })], members);
  assertEquals(push.message.title, "🆕 Neue Aufgabe von Sam");
  assertEquals(push.message.body, "Pay school");
  assertEquals("day" in push.message, false);
});

Deno.test("several entries become one push per person", () => {
  const pushes = entryPushes([entry({ title: "A" }), entry({ title: "B", assignee: "u-lou" })], members);
  const byUser = Object.fromEntries(pushes.map((p) => [p.userId, p.message]));
  assertEquals(Object.keys(byUser).sort(), ["u-alex", "u-lou"]);
  assertEquals(byUser["u-alex"].title, "🆕 Neuer Termin von Sam"); // only A is for Alex
  assertEquals(byUser["u-lou"].title, "🆕 2 neue Einträge von Sam");
  assertEquals(byUser["u-lou"].body, "• A (3.12. um 09:30)\n• B (3.12. um 09:30)");
});

Deno.test("a long list is cut and the rest is counted", () => {
  const many = ["A", "B", "C", "D", "E", "F"].map((title) => entry({ title, date: null, time: null }));
  const lou2 = entryPushes(many, members).find((p) => p.userId === "u-lou");
  assertEquals(lou2?.message.body.split("\n").length, 5);
  assertEquals(lou2?.message.body.endsWith("… und 2 weitere"), true);
});

Deno.test("entries from different people do not name one author", () => {
  const pushes = entryPushes([entry({ author: "u-sam" }), entry({ author: "u-alex", title: "B" })], members);
  assertEquals(pushes.find((p) => p.userId === "u-lou")?.message.title, "🆕 2 neue Einträge");
});

Deno.test("the day is written short, with the time if there is one", () => {
  assertEquals(whenText("2026-12-03", "09:30:00"), "3.12. um 09:30");
  assertEquals(whenText("2026-12-13", null), "13.12.");
  assertEquals(whenText(null, "09:30:00"), "");
});

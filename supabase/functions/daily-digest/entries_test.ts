import { assertEquals } from "jsr:@std/assert@1";
import { cancelEntry, entryPushes, type Member, type NewEntry, recipientsOf, whenText } from "./entries.ts";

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

Deno.test("a new entry for one person is told to everybody else too", () => {
  assertEquals(recipientsOf(entry({ assignee: "u-lou" }), members).map((m) => m.userId), ["u-alex", "u-lou"]);
});

Deno.test("what somebody enters for themselves still tells the others, never the author", () => {
  assertEquals(recipientsOf(entry({ assignee: "u-sam" }), members).map((m) => m.userId), ["u-alex", "u-lou"]);
  const pushes = entryPushes([entry({ assignee: "u-sam" })], members);
  assertEquals(pushes.map((p) => p.userId), ["u-alex", "u-lou"]);
});

Deno.test("in a family of two the other one is told of every new entry", () => {
  const two = [sam, lou];
  for (const assignee of [null, "u-sam", "u-lou"]) {
    assertEquals(entryPushes([entry({ assignee })], two).map((p) => p.userId), ["u-lou"]);
  }
});

Deno.test("a cancelled appointment of somebody else is told to that person only", () => {
  const cancelled = entry({ kind: "cancel", assignee: "u-lou" });
  assertEquals(recipientsOf(cancelled, members).map((m) => m.userId), ["u-lou"]);
  const [push] = entryPushes([cancelled], members);
  assertEquals(push.userId, "u-lou");
  assertEquals(push.message.title, "🚫 Termin fällt aus von Sam");
  assertEquals(push.message.body, "Dentist (3.12. um 09:30)");
  assertEquals(push.message.day, "2026-12-03");
});

Deno.test("cancelling your own appointment tells nobody", () => {
  const own = entry({ kind: "cancel", assignee: "u-sam" });
  assertEquals(recipientsOf(own, members), []);
  assertEquals(entryPushes([own], members), []);
});

Deno.test("a cancelled appointment of the whole family is told to everybody except the author", () => {
  const family = entry({ kind: "cancel", assignee: null });
  assertEquals(recipientsOf(family, members).map((m) => m.userId), ["u-alex", "u-lou"]);
});

Deno.test("cancellations and new entries together are called changes", () => {
  const pushes = entryPushes([entry({ kind: "cancel", assignee: "u-lou" }), entry({ title: "B" })], members);
  const lou2 = pushes.find((p) => p.userId === "u-lou");
  assertEquals(lou2?.message.title, "🔔 2 Änderungen von Sam");
});

Deno.test("a cancellation is built from the appointment and the day; an unknown appointment gives nothing", () => {
  const item = { title: "Piano", assignee: "u-lou", at_time: "16:00:00" };
  assertEquals(cancelEntry({ on_date: "2026-12-08" }, item, "u-sam"), {
    kind: "cancel", title: "Piano", date: "2026-12-08", time: "16:00:00", assignee: "u-lou", author: "u-sam",
  });
  assertEquals(cancelEntry({ on_date: "2026-12-08" }, null, "u-sam"), null);
  assertEquals(cancelEntry({}, item, "u-sam"), null);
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
  for (const user of ["u-alex", "u-lou"]) {
    assertEquals(byUser[user].title, "🆕 2 neue Einträge von Sam");
    assertEquals(byUser[user].body, "• A (3.12. um 09:30)\n• B (3.12. um 09:30)");
  }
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

Deno.test("the entry pushes read English for an English phone", () => {
  const [push] = entryPushes([entry({ assignee: "u-alex" })], members, "en");
  assertEquals(push.message.title, "🆕 New appointment from Sam");
  assertEquals(push.message.body, "Dentist (Dec 3 at 09:30)");
  assertEquals(push.message.day, "2026-12-03");
  const [task] = entryPushes([entry({ kind: "task", title: "Pay school", date: null, time: null })], members, "en");
  assertEquals(task.message.title, "🆕 New task from Sam");
  assertEquals(task.message.body, "Pay school");
});

Deno.test("a cancellation, several entries and a long list read English too", () => {
  const [cancel] = entryPushes([entry({ kind: "cancel", assignee: "u-lou" })], members, "en");
  assertEquals(cancel.message.title, "🚫 Appointment cancelled by Sam");
  const two = entryPushes([entry({ title: "A" }), entry({ title: "B" })], members, "en")[0];
  assertEquals(two.message.title, "🆕 2 new entries from Sam");
  const mixed = entryPushes([entry({ kind: "cancel", assignee: "u-lou" }), entry({ title: "B" })], members, "en")
    .find((p) => p.userId === "u-lou");
  assertEquals(mixed?.message.title, "🔔 2 changes from Sam");
  const many = ["A", "B", "C", "D", "E", "F"].map((title) => entry({ title, date: null, time: null }));
  const lou = entryPushes(many, members, "en").find((p) => p.userId === "u-lou");
  assertEquals(lou?.message.body.endsWith("… and 2 more"), true);
  const unknown = entryPushes([entry({ author: "u-nobody" })], members, "en")[0];
  assertEquals(unknown.message.title, "🆕 New appointment from Someone");
});

Deno.test("the day is written short in English, with the time if there is one", () => {
  assertEquals(whenText("2026-12-03", "09:30:00", "en"), "Dec 3 at 09:30");
  assertEquals(whenText("2026-12-13", null, "en"), "Dec 13");
  assertEquals(whenText("2026-01-05", null, "en"), "Jan 5");
  assertEquals(whenText(null, "09:30:00", "en"), "");
  assertEquals(whenText("2026-12-03", "09:30:00"), "3.12. um 09:30");
});

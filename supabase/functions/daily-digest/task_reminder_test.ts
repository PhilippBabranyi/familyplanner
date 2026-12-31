// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals } from "jsr:@std/assert@1";
import { type Clock, type FamilyData, type OpenTask, taskReminders } from "./digest.ts";

// "The day before a task is due I get a push in the evening. For a task of both of us, both get it; for a task of
// one person only that person." 2026-12-01 is a Tuesday, the task is due on Wednesday 2026-12-02.
const at = (hours: number, minutes = 0, date = "2026-12-01"): Clock => ({
  date,
  weekday: 2,
  minutes: hours * 60 + minutes,
});

const task = (extra: Partial<OpenTask> = {}): OpenTask => ({
  id: "t-1", title: "Steuer abgeben", assignee: "Sam", assigneeId: "u-sam", dueOn: "2026-12-02", dueTime: null,
  cashCents: null, ...extra,
});

const family = (tasks: OpenTask[], extra: Partial<FamilyData> = {}): FamilyData => ({
  children: [], items: [], holidays: [], tasks, ...extra,
});

Deno.test("a task due tomorrow is reminded at 18:00, to its person only", () => {
  const due = taskReminders(family([task()]), at(18, 0));
  assertEquals(due.length, 1);
  assertEquals(due[0].userId, "u-sam");
  assertEquals(due[0].taskId, "t-1");
  assertEquals(due[0].message.title, "📋 Steuer abgeben");
  assertEquals(due[0].message.body, "Morgen fällig");
});

Deno.test("a task for everybody goes to the whole family", () => {
  const due = taskReminders(family([task({ assignee: null, assigneeId: null })]), at(18, 0));
  assertEquals(due[0].userId, null);
});

Deno.test("a task for a child without an account goes to the whole family", () => {
  assertEquals(taskReminders(family([task({ assignee: "Kim", assigneeId: null })]), at(18, 0))[0].userId, null);
});

Deno.test("a task with a time says it", () => {
  const due = taskReminders(family([task({ dueTime: "09:30:00" })]), at(18, 0));
  assertEquals(due[0].message.body, "Morgen um 09:30 Uhr fällig");
});

Deno.test("only tasks due tomorrow count: not today, not long overdue, not the day after", () => {
  const tasks = [
    task({ id: "a", dueOn: "2026-12-01" }),
    task({ id: "b", dueOn: "2026-11-20" }),
    task({ id: "c", dueOn: "2026-12-03" }),
    task({ id: "d", dueOn: "2026-12-02" }),
  ];
  assertEquals(taskReminders(family(tasks), at(18, 0)).map((r) => r.taskId), ["d"]);
});

Deno.test("it is too early before 18:00 and too late after the catch-up time", () => {
  assertEquals(taskReminders(family([task()]), at(17, 59)), []);
  assertEquals(taskReminders(family([task()]), at(18, 0)).length, 1);
  assertEquals(taskReminders(family([task()]), at(19, 29)).length, 1);
  assertEquals(taskReminders(family([task()]), at(19, 30)), []);
  assertEquals(taskReminders(family([task()]), at(7, 0)), []);
});

Deno.test("the month changes: a task due on the 1st is reminded on the last day of the month", () => {
  const due = taskReminders(family([task({ dueOn: "2027-01-01" })]), at(18, 0, "2026-12-31"));
  assertEquals(due.length, 1);
});

Deno.test("a person who is away tomorrow is not reminded", () => {
  const away = { startsOn: "2026-12-02", endsOn: "2026-12-05", people: ["u-sam"], names: ["Sam"] };
  assertEquals(taskReminders(family([task()], { absences: [away] }), at(18, 0)), []);
  assertEquals(taskReminders(family([task({ assigneeId: null })], { absences: [away] }), at(18, 0)).length, 1);
});

Deno.test("a task without an id gets no reminder", () => {
  assertEquals(taskReminders(family([task({ id: undefined })]), at(18, 0)), []);
});

Deno.test("two tasks give two reminders", () => {
  const tasks = [task(), task({ id: "t-2", title: "Müll", assigneeId: null, assignee: null })];
  assertEquals(taskReminders(family(tasks), at(18, 30)).length, 2);
});

// "If a task is overdue, I get a reminder too" (31 Dec 2026). Overdue ones come in the same evening window, for the
// first three days after the due date, so a forgotten task does not nag for weeks.
Deno.test("a task that was due yesterday is reminded as overdue, to its person only", () => {
  const due = taskReminders(family([task({ dueOn: "2026-11-30" })]), at(18, 0));
  assertEquals(due.length, 1);
  assertEquals(due[0].userId, "u-sam");
  assertEquals(due[0].message.title, "⚠️ Steuer abgeben");
  assertEquals(due[0].message.body, "Seit gestern überfällig");
  assertEquals(due[0].day, "2026-12-01");
});

Deno.test("an overdue task says how many days it is late", () => {
  assertEquals(taskReminders(family([task({ dueOn: "2026-11-29" })]), at(18, 0))[0].message.body, "Seit 2 Tagen überfällig");
  assertEquals(taskReminders(family([task({ dueOn: "2026-11-28" })]), at(18, 0))[0].message.body, "Seit 3 Tagen überfällig");
});

Deno.test("after three days it is left alone, and a task due today is not overdue yet", () => {
  assertEquals(taskReminders(family([task({ dueOn: "2026-11-27" })]), at(18, 0)), []);
  assertEquals(taskReminders(family([task({ dueOn: "2026-12-01" })]), at(18, 0)), []);
});

Deno.test("an overdue task is reminded only in the evening window", () => {
  const late = family([task({ dueOn: "2026-11-30" })]);
  assertEquals(taskReminders(late, at(17, 59)), []);
  assertEquals(taskReminders(late, at(19, 30)), []);
  assertEquals(taskReminders(late, at(19, 29)).length, 1);
});

Deno.test("an overdue task for everybody goes to the whole family", () => {
  const due = taskReminders(family([task({ dueOn: "2026-11-30", assignee: null, assigneeId: null })]), at(18, 0));
  assertEquals(due[0].userId, null);
});

Deno.test("a person who is away today is not reminded of an overdue task", () => {
  const away = { startsOn: "2026-11-30", endsOn: "2026-12-05", people: ["u-sam"], names: ["Sam"] };
  assertEquals(taskReminders(family([task({ dueOn: "2026-11-30" })], { absences: [away] }), at(18, 0)), []);
});

Deno.test("the day before and overdue tasks come together, one reminder each", () => {
  const tasks = [task({ id: "a", dueOn: "2026-12-02" }), task({ id: "b", dueOn: "2026-11-30" })];
  assertEquals(taskReminders(family(tasks), at(18, 0)).map((r) => r.taskId), ["a", "b"]);
});

Deno.test("the overdue reminder across a month change counts the days correctly", () => {
  const due = taskReminders(family([task({ dueOn: "2026-12-30" })]), at(18, 0, "2027-01-01"));
  assertEquals(due[0].message.body, "Seit 2 Tagen überfällig");
});

import { assertEquals } from "jsr:@std/assert@1";
import { groupByLanguage, parseLang } from "./lang.ts";

Deno.test("only English is English, everything else is German", () => {
  assertEquals(parseLang("en"), "en");
  assertEquals(parseLang("de"), "de");
  assertEquals(parseLang("fr"), "de");
  assertEquals(parseLang(undefined), "de");
  assertEquals(parseLang(null), "de");
});

Deno.test("push addresses are split by the language of their phone", () => {
  const groups = groupByLanguage(["a", "b", "c"], { a: "en", b: "de", c: "en" });
  assertEquals(groups.get("en"), ["a", "c"]);
  assertEquals(groups.get("de"), ["b"]);
});

Deno.test("a phone whose language is not known counts as German", () => {
  const groups = groupByLanguage(["a", "b"], { a: "en" });
  assertEquals(groups.get("de"), ["b"]);
  assertEquals(groups.get("en"), ["a"]);
  assertEquals(groupByLanguage([], {}).size, 0);
});

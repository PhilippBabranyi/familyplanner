// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  addRain,
  type DayWeather,
  fetchWeather,
  type Hour,
  placeNamed,
  rainAround,
  weatherKind,
  weatherLine,
  weekWeatherLine,
} from "./weather.ts";
import { buildDigest, type CalendarItem, type ChildData, type FamilyData, planDay } from "./digest.ts";

/** A day with the same dry weather every hour, changed by `overrides` (hour -> values). */
function day(temp: number, overrides: Record<number, Partial<Hour>> = {}, min = temp, max = temp): DayWeather {
  const hours: Hour[] = Array.from({ length: 24 }, (_, hour) => ({
    hour,
    tempC: temp,
    rainMm: 0,
    rainChance: 0,
    ...overrides[hour],
  }));
  return { minC: min, maxC: max, hours };
}

Deno.test("a dry mild day says so and gives the temperatures", () => {
  assertEquals(weatherLine(day(9, {}, 4, 11)), "🌤️ 4° bis 11°, trocken");
});

Deno.test("rain in the afternoon says from when, and to take a rain jacket", () => {
  const rain = { 14: { rainMm: 1.2, rainChance: 80 }, 15: { rainMm: 0.8, rainChance: 70 } };
  assertEquals(weatherLine(day(8, rain, 6, 9)), "☔ 6° bis 9°, Regen ab 14 Uhr – Regenjacke mitgeben");
});

Deno.test("rain the whole day says the whole day", () => {
  const rain: Record<number, Partial<Hour>> = {};
  for (let hour = 6; hour <= 21; hour++) rain[hour] = { rainMm: 1, rainChance: 90 };
  assertStringIncludes(weatherLine(day(8, rain, 7, 9)) ?? "", "den ganzen Tag Regen");
});

Deno.test("rain at night alone does not ask for a rain jacket", () => {
  const night = { 2: { rainMm: 3, rainChance: 90 }, 3: { rainMm: 3, rainChance: 90 } };
  assertEquals(weatherLine(day(8, night, 7, 9)), "🌤️ 7° bis 9°, trocken");
});

Deno.test("a tiny chance of rain does not count", () => {
  assertEquals(weatherLine(day(8, { 14: { rainMm: 0, rainChance: 20 } }, 7, 9)), "🌤️ 7° bis 9°, trocken");
});

Deno.test("frost says to dress warm", () => {
  assertEquals(weatherLine(day(-1, {}, -3, 1)), "🥶 -3° bis 1°, Frost – warm anziehen");
});

Deno.test("heat says sun cream and water", () => {
  assertEquals(weatherLine(day(25, {}, 17, 30)), "🥵 17° bis 30°, heiß – Sonnencreme und Wasser mitgeben");
});

Deno.test("rain wins over frost in the hint, the rest stays in the numbers", () => {
  const rain = { 9: { rainMm: 1, rainChance: 80 } };
  assertStringIncludes(weatherLine(day(0, rain, -2, 2)) ?? "", "Regen ab 9 Uhr");
});

Deno.test("no weather data gives no line", () => {
  assertEquals(weatherLine(null), null);
});

/** A fake of the weather service: answers the place search and the forecast. */
function fakeService(options: { found?: boolean; failForecast?: boolean } = {}) {
  const calls: string[] = [];
  const fetcher = (input: string | URL | Request): Promise<Response> => {
    const url = String(input);
    calls.push(url);
    if (url.includes("geocoding-api")) {
      const results = options.found === false ? undefined : [{ latitude: 51.3, longitude: 6.8 }];
      return Promise.resolve(new Response(JSON.stringify({ results })));
    }
    if (options.failForecast) return Promise.resolve(new Response("nope", { status: 500 }));
    const time = Array.from({ length: 24 }, (_, h) => `2026-12-23T${String(h).padStart(2, "0")}:00`);
    return Promise.resolve(
      new Response(JSON.stringify({
        hourly: {
          time,
          temperature_2m: time.map(() => 5),
          precipitation: time.map((_, h) => (h === 13 ? 2 : 0)),
          precipitation_probability: time.map((_, h) => (h === 13 ? 90 : 0)),
        },
      })),
    );
  };
  return { fetcher, calls };
}

Deno.test("looks up the place, then the forecast of that day", async () => {
  const { fetcher, calls } = fakeService();
  const weather = await fetchWeather("Musterstadt", "2026-12-23", fetcher);
  assertEquals(weather?.hours.length, 24);
  assertEquals(weather?.hours[13].rainChance, 90);
  assertEquals(weather?.minC, 5);
  assertStringIncludes(calls[0], "name=Musterstadt");
  assertStringIncludes(calls[1], "start_date=2026-12-23");
  assertStringIncludes(calls[1], "latitude=51.3");
});

Deno.test("a place that is not found gives no weather and no forecast call", async () => {
  const { fetcher, calls } = fakeService({ found: false });
  assertEquals(await fetchWeather("Nirgendwo", "2026-12-23", fetcher), null);
  assertEquals(calls.length, 1);
});

Deno.test("a broken weather service gives no weather instead of an error", async () => {
  const { fetcher } = fakeService({ failForecast: true });
  assertEquals(await fetchWeather("Musterstadt", "2026-12-23", fetcher), null);
  const broken = () => Promise.reject(new Error("offline"));
  assertEquals(await fetchWeather("Musterstadt", "2026-12-23", broken), null);
});

// ---- Rain at the place of an appointment and at the school ----

const PLACES = [{ name: "Zuhause", search: "Musterstadt" }, { name: "Schule", search: "Beispielburg" }];

function swimming(place: string | null): CalendarItem {
  return {
    title: "Schwimmen", startsOn: "2026-12-03", atTime: "15:30:00", weekdays: [], repeatUntil: null,
    skipHolidays: false, assignee: null, cashCents: null, place,
  };
}

const kim: ChildData = {
  id: "c-kim", name: "Kim", pickupNotes: [], pickupNoteOverrides: {},
  pickups: { 4: "16:20:00" }, pickupRemind: {}, pickupDrivers: {}, pickupOverrides: {},
};

function planWith(items: CalendarItem[], children: ChildData[] = []) {
  const family: FamilyData = { children, items, holidays: [], tasks: [] };
  return planDay(family, "2026-12-03"); // a Thursday
}

/** A lookup that knows the weather of some places and counts how often it was asked. */
function lookup(known: Record<string, DayWeather | "fail">) {
  const asked: string[] = [];
  const fn = (search: string) => {
    asked.push(search);
    const answer = known[search];
    return answer === "fail" ? Promise.reject(new Error("down")) : Promise.resolve(answer ?? null);
  };
  return { fn, asked };
}

const rainAt = (hour: number) => day(6, { [hour]: { rainMm: 2, rainChance: 90 } });

Deno.test("rain in the hour of the appointment or the hour after counts, later rain does not", () => {
  assertEquals(rainAround(rainAt(15), "15:30"), true);
  assertEquals(rainAround(rainAt(16), "15:30"), true);
  assertEquals(rainAround(rainAt(17), "15:30"), false);
  assertEquals(rainAround(rainAt(14), "15:30"), false);
});

Deno.test("an appointment with its own place gets the rain mark of that place, not of home", async () => {
  const { fn, asked } = lookup({ "Schwimmbad Essen": rainAt(15), Musterstadt: day(6) });
  const plan = await addRain(planWith([swimming("Schwimmbad Essen")]), PLACES, fn);
  assertEquals(plan.items[0].rain, true);
  assertEquals(asked, ["Schwimmbad Essen"]);
});

Deno.test("a place that is the name of a family place uses the town of that family place", async () => {
  const { fn, asked } = lookup({ Beispielburg: rainAt(15) });
  const plan = await addRain(planWith([swimming("Schule")]), PLACES, fn);
  assertEquals(plan.items[0].rain, true);
  assertEquals(asked, ["Beispielburg"]);
});

Deno.test("an appointment without a place asks nothing and gets no mark", async () => {
  const { fn, asked } = lookup({});
  const plan = await addRain(planWith([swimming(null)]), PLACES, fn);
  assertEquals(plan.items[0].rain, undefined);
  assertEquals(asked, []);
});

Deno.test("dry weather at the place gives no rain mark", async () => {
  const { fn } = lookup({ "Schwimmbad Essen": day(6) });
  const plan = await addRain(planWith([swimming("Schwimmbad Essen")]), PLACES, fn);
  assertEquals(plan.items[0].rain, false);
});

Deno.test("the same place is asked only once even if several things happen there", async () => {
  const { fn, asked } = lookup({ Beispielburg: rainAt(16) });
  const plan = await addRain(planWith([swimming("Schule")], [kim]), PLACES, fn);
  assertEquals(asked, ["Beispielburg"]);
  assertEquals(plan.children[0].rain, true);
});

Deno.test("rain at the school at pickup time marks the pickup", async () => {
  const { fn } = lookup({ Beispielburg: rainAt(16) });
  const plan = await addRain(planWith([], [kim]), PLACES, fn);
  assertEquals(plan.children[0].rain, true);
  assertStringIncludes(buildDigest("morning", plan, () => 0).body, "Abholung Kim 16:20");
  assertStringIncludes(buildDigest("morning", plan, () => 0).body, "☔");
});

Deno.test("without a place called Schule the pickup is not marked", async () => {
  const { fn, asked } = lookup({});
  const plan = await addRain(planWith([], [kim]), [{ name: "Zuhause", search: "Musterstadt" }], fn);
  assertEquals(plan.children[0].rain, undefined);
  assertEquals(asked, []);
});

Deno.test("a weather service that fails leaves the plan without marks", async () => {
  const { fn } = lookup({ "Schwimmbad Essen": "fail", Beispielburg: "fail" });
  const plan = await addRain(planWith([swimming("Schwimmbad Essen")], [kim]), PLACES, fn);
  assertEquals(plan.items[0].rain, undefined);
  assertEquals(plan.children[0].rain, undefined);
});

Deno.test("no weather service at all gives the plan back as it is", async () => {
  const before = planWith([swimming("Schwimmbad Essen")]);
  assertEquals(await addRain(before, PLACES, undefined), before);
});

Deno.test("the push shows the place after the title and the rain mark behind it", async () => {
  const { fn } = lookup({ "Schwimmbad Essen": rainAt(15) });
  const plan = await addRain(planWith([swimming("Schwimmbad Essen")]), PLACES, fn);
  assertStringIncludes(buildDigest("morning", plan, () => 0).body, "15:30 Schwimmen @ Schwimmbad Essen ☔");
});

Deno.test("an appointment with a place but dry weather shows the place without a mark", async () => {
  const { fn } = lookup({ "Schwimmbad Essen": day(6) });
  const plan = await addRain(planWith([swimming("  Schwimmbad Essen ")]), PLACES, fn);
  assertEquals(buildDigest("morning", plan, () => 0).body, "15:30 Schwimmen @ Schwimmbad Essen");
});

Deno.test("a place name is found whatever the capital letters", () => {
  assertEquals(placeNamed(PLACES, " SCHULE ")?.search, "Beispielburg");
  assertEquals(placeNamed(PLACES, "Opa"), null);
});

// ---- The week at a glance (Sunday evening push) ----

Deno.test("the kind of a day: rain wins over frost, frost over heat, else dry", () => {
  assertEquals(weatherKind(rainAt(14)), "rain");
  assertEquals(weatherKind(day(-1, {}, -3, 1)), "frost");
  assertEquals(weatherKind(day(25, {}, 17, 30)), "heat");
  assertEquals(weatherKind(day(9, {}, 4, 11)), "dry");
  assertEquals(weatherKind(day(0, { 9: { rainMm: 1, rainChance: 80 } }, -2, 2)), "rain");
});

Deno.test("the week line names the days with rain, frost and heat", () => {
  const week = [
    { name: "Mo", weather: day(9) },
    { name: "Di", weather: rainAt(10) },
    { name: "Mi", weather: rainAt(12) },
    { name: "Do", weather: day(-1, {}, -3, 1) },
    { name: "Fr", weather: day(25, {}, 17, 30) },
    { name: "Sa", weather: day(9) },
    { name: "So", weather: day(9) },
  ];
  assertEquals(weekWeatherLine(week), "🌦️ Regen: Di, Mi · 🥶 Frost: Do · 🥵 Hitze: Fr");
});

Deno.test("a dry week says so", () => {
  const week = ["Mo", "Di", "Mi"].map((name) => ({ name, weather: day(9) }));
  assertEquals(weekWeatherLine(week), "🌤️ Die ganze Woche trocken");
});

Deno.test("days without weather data are left out, and no data at all gives no line", () => {
  assertEquals(
    weekWeatherLine([{ name: "Mo", weather: null }, { name: "Di", weather: rainAt(10) }]),
    "🌦️ Regen: Di",
  );
  assertEquals(weekWeatherLine([{ name: "Mo", weather: null }, { name: "Di", weather: null }]), null);
  assertEquals(weekWeatherLine([]), null);
});

Deno.test("the town is looked up only once, however many days are asked for", async () => {
  const { fetcher, calls } = fakeService();
  await fetchWeather("Einmalstadt", "2026-12-23", fetcher);
  await fetchWeather("Einmalstadt", "2026-12-24", fetcher);
  assertEquals(calls.filter((url) => url.includes("geocoding-api")).length, 1);
  assertEquals(calls.filter((url) => url.includes("api.open-meteo.com/v1/forecast")).length, 2);
});

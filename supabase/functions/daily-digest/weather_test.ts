// Run with: DIGEST_TEST=1 deno test --allow-env supabase/functions/daily-digest
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { type DayWeather, fetchWeather, type Hour, weatherLine } from "./weather.ts";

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

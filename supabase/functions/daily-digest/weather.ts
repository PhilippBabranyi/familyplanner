// The weather line of the pushes. Pure functions for the wording (easy to test) and one small function that asks
// Open-Meteo (free, no key). Whatever goes wrong with the weather service, the push goes out without the line.

import type { DayPlan } from "./digest.ts";
import type { Lang } from "./lang.ts";

export interface Hour {
  /** 0 to 23 */
  hour: number;
  tempC: number;
  rainMm: number;
  /** Chance of rain in percent. */
  rainChance: number;
}

export interface DayWeather {
  minC: number;
  maxC: number;
  /** The 24 hours of the day. */
  hours: Hour[];
}

/** Rain only counts while people are up: from 6 to 21 o'clock. */
const DAY_FROM = 6;
const DAY_TO = 21;
/** From this many rainy hours in the daytime it rains "the whole day". */
const WHOLE_DAY_HOURS = 8;
const HEAT_FROM_C = 28;

function isRainy(hour: Hour): boolean {
  return hour.rainChance >= 50 || hour.rainMm >= 0.3;
}

function degrees(value: number): number {
  const rounded = Math.round(value);
  return rounded === 0 ? 0 : rounded; // no "-0"
}

export type WeatherKind = "rain" | "frost" | "heat" | "dry";

/** How a day counts: rain wins over frost, frost over heat. */
export function weatherKind(weather: DayWeather): WeatherKind {
  if (weather.hours.some((h) => h.hour >= DAY_FROM && h.hour <= DAY_TO && isRainy(h))) return "rain";
  if (degrees(weather.minC) <= 0) return "frost";
  if (degrees(weather.maxC) >= HEAT_FROM_C) return "heat";
  return "dry";
}

/** The week at a glance for the Sunday push: which days have rain, frost or heat. No data at all, no line. */
export function weekWeatherLine(
  days: { name: string; weather: DayWeather | null }[],
  lang: Lang = "de",
): string | null {
  const known = days.filter((day) => day.weather && day.weather.hours.length > 0);
  if (known.length === 0) return null;
  const parts: string[] = [];
  const kinds: [WeatherKind, string][] = lang === "en"
    ? [["rain", "🌦️ Rain"], ["frost", "🥶 Frost"], ["heat", "🥵 Heat"]]
    : [["rain", "🌦️ Regen"], ["frost", "🥶 Frost"], ["heat", "🥵 Hitze"]];
  for (const [kind, label] of kinds) {
    const names = known.filter((day) => weatherKind(day.weather!) === kind).map((day) => day.name);
    if (names.length > 0) parts.push(`${label}: ${names.join(", ")}`);
  }
  return parts.length > 0 ? parts.join(" · ") : lang === "en" ? "🌤️ Dry all week" : "🌤️ Die ganze Woche trocken";
}

/** One short line for the push: temperatures and what to take along. No data, no line. */
export function weatherLine(weather: DayWeather | null | undefined, lang: Lang = "de"): string | null {
  if (!weather || weather.hours.length === 0) return null;
  const low = degrees(weather.minC);
  const high = degrees(weather.maxC);
  const range = low === high ? `${low}°` : `${low}° ${lang === "en" ? "to" : "bis"} ${high}°`;
  const rainy = weather.hours.filter((h) => h.hour >= DAY_FROM && h.hour <= DAY_TO && isRainy(h));
  if (lang === "en") {
    if (rainy.length >= WHOLE_DAY_HOURS) return `☔ ${range}, rain all day – pack a rain jacket`;
    if (rainy.length > 0) return `☔ ${range}, rain from ${rainy[0].hour}:00 – pack a rain jacket`;
    if (low <= 0) return `🥶 ${range}, frost – dress warmly`;
    if (high >= HEAT_FROM_C) return `🥵 ${range}, hot – pack sunscreen and water`;
    return `🌤️ ${range}, dry`;
  }
  if (rainy.length >= WHOLE_DAY_HOURS) return `☔ ${range}, den ganzen Tag Regen – Regenjacke mitgeben`;
  if (rainy.length > 0) return `☔ ${range}, Regen ab ${rainy[0].hour} Uhr – Regenjacke mitgeben`;
  if (low <= 0) return `🥶 ${range}, Frost – warm anziehen`;
  if (high >= HEAT_FROM_C) return `🥵 ${range}, heiß – Sonnencreme und Wasser mitgeben`;
  return `🌤️ ${range}, trocken`;
}

type Fetcher = (input: string | URL | Request, init?: RequestInit) => Promise<Response>;

const TIMEOUT_MS = 5000;

/** Where a town is. Kept for the life of the server, so a week of forecasts asks for the town only once. */
const knownTowns = new Map<string, { latitude: number; longitude: number }>();

/** The weather of one day at a place (a town or district), or null if anything is missing or goes wrong. */
export async function fetchWeather(
  search: string,
  date: string,
  fetcher: Fetcher = fetch,
): Promise<DayWeather | null> {
  try {
    let place = knownTowns.get(search);
    if (!place) {
      const found = await fetcher(
        `https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(search)}&count=1&language=de&country=DE`,
        { signal: AbortSignal.timeout(TIMEOUT_MS) },
      );
      if (!found.ok) return null;
      place = (await found.json()).results?.[0];
      if (!place) return null;
      knownTowns.set(search, { latitude: place.latitude, longitude: place.longitude });
    }
    const forecast = await fetcher(
      `https://api.open-meteo.com/v1/forecast?latitude=${place.latitude}&longitude=${place.longitude}` +
        `&hourly=temperature_2m,precipitation,precipitation_probability&timezone=Europe%2FBerlin` +
        `&start_date=${date}&end_date=${date}`,
      { signal: AbortSignal.timeout(TIMEOUT_MS) },
    );
    if (!forecast.ok) return null;
    const hourly = (await forecast.json()).hourly;
    const times: string[] = hourly?.time ?? [];
    if (times.length === 0) return null;
    const hours: Hour[] = times.map((time, index) => ({
      hour: Number(time.slice(11, 13)),
      tempC: hourly.temperature_2m[index],
      rainMm: hourly.precipitation[index] ?? 0,
      rainChance: hourly.precipitation_probability[index] ?? 0,
    }));
    const temps = hours.map((h) => h.tempC);
    return { minC: Math.min(...temps), maxC: Math.max(...temps), hours };
  } catch {
    return null;
  }
}

/** A named place of the family ("Zuhause", "Schule") and what the weather service looks up for it. */
export interface Place {
  name: string;
  search: string;
}

/** The place with this name; capital letters and blanks around it do not matter. */
export function placeNamed(places: Place[], name: string): Place | null {
  const wanted = name.trim().toLowerCase();
  return places.find((place) => place.name.trim().toLowerCase() === wanted) ?? null;
}

export type WeatherLookup = (search: string, date: string) => Promise<DayWeather | null>;

/** The weather line for a day at home, or null: no home place, no data, or a service that fails. */
export async function homeWeatherLine(
  places: Place[],
  lookup: WeatherLookup | undefined,
  date: string,
  lang: Lang = "de",
): Promise<string | null> {
  return weatherLine(await homeWeather(places, lookup, date), lang);
}

/** The weather data for a day at home (so that the line can be worded once for every language), or null. */
export async function homeWeather(
  places: Place[],
  lookup: WeatherLookup | undefined,
  date: string,
): Promise<DayWeather | null> {
  const home = placeNamed(places, "Zuhause");
  if (!home || !lookup) return null;
  try {
    return await lookup(home.search, date);
  } catch {
    return null;
  }
}

/** True if it rains in the hour of `time` ("15:30") or the hour after it. */
export function rainAround(weather: DayWeather, time: string): boolean {
  const hour = Number(time.slice(0, 2));
  return weather.hours.some((h) => (h.hour === hour || h.hour === hour + 1) && isRainy(h));
}

/**
 * Marks the appointments with a place and the pickups at the school where it rains at that time. The place of an
 * appointment can be the name of a family place ("Schule") or free text for the weather service. A place without
 * weather data (unknown, or the service fails) simply stays unmarked. Every place is asked for only once.
 */
export async function addRain(plan: DayPlan, places: Place[], lookup: WeatherLookup | undefined): Promise<DayPlan> {
  if (!lookup) return plan;
  const asked = new Map<string, Promise<DayWeather | null>>();
  const weatherAt = (search: string) => {
    if (!asked.has(search)) asked.set(search, lookup(search, plan.date).catch(() => null));
    return asked.get(search)!;
  };
  const items = await Promise.all(plan.items.map(async (item) => {
    if (!item.place) return item;
    const weather = await weatherAt(placeNamed(places, item.place)?.search ?? item.place);
    return weather ? { ...item, rain: rainAround(weather, item.time) } : item;
  }));
  const school = placeNamed(places, "Schule");
  const children = await Promise.all(plan.children.map(async (child) => {
    if (!school || !child.pickup) return child;
    const weather = await weatherAt(school.search);
    return weather ? { ...child, rain: rainAround(weather, child.pickup) } : child;
  }));
  return { ...plan, items, children };
}

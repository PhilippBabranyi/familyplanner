// The weather line of the pushes. Pure functions for the wording (easy to test) and one small function that asks
// Open-Meteo (free, no key). Whatever goes wrong with the weather service, the push goes out without the line.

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

/** One short line for the push: temperatures and what to take along. No data, no line. */
export function weatherLine(weather: DayWeather | null | undefined): string | null {
  if (!weather || weather.hours.length === 0) return null;
  const low = degrees(weather.minC);
  const high = degrees(weather.maxC);
  const range = low === high ? `${low}°` : `${low}° bis ${high}°`;
  const rainy = weather.hours.filter((h) => h.hour >= DAY_FROM && h.hour <= DAY_TO && isRainy(h));
  if (rainy.length >= WHOLE_DAY_HOURS) return `☔ ${range}, den ganzen Tag Regen – Regenjacke mitgeben`;
  if (rainy.length > 0) return `☔ ${range}, Regen ab ${rainy[0].hour} Uhr – Regenjacke mitgeben`;
  if (low <= 0) return `🥶 ${range}, Frost – warm anziehen`;
  if (high >= HEAT_FROM_C) return `🥵 ${range}, heiß – Sonnencreme und Wasser mitgeben`;
  return `🌤️ ${range}, trocken`;
}

type Fetcher = (input: string | URL | Request, init?: RequestInit) => Promise<Response>;

const TIMEOUT_MS = 5000;

/** The weather of one day at a place (a town or district), or null if anything is missing or goes wrong. */
export async function fetchWeather(
  search: string,
  date: string,
  fetcher: Fetcher = fetch,
): Promise<DayWeather | null> {
  try {
    const found = await fetcher(
      `https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(search)}&count=1&language=de&country=DE`,
      { signal: AbortSignal.timeout(TIMEOUT_MS) },
    );
    if (!found.ok) return null;
    const place = (await found.json()).results?.[0];
    if (!place) return null;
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
): Promise<string | null> {
  const home = placeNamed(places, "Zuhause");
  if (!home || !lookup) return null;
  try {
    return weatherLine(await lookup(home.search, date));
  } catch {
    return null;
  }
}

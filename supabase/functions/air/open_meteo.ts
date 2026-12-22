import type { FoundPlace, Hours, Provider } from "./handler.ts";

const date = (day: number) => new Date(day * 86_400_000).toISOString().slice(0, 10);

/** Free for non-commercial use only. Replace before earning money (ADR-0011). */
export function openMeteo(fetcher: typeof fetch = fetch): Provider {
  const get = async (url: string) => {
    const res = await fetcher(url);
    if (!res.ok) throw new Error(`Open-Meteo replied ${res.status}`);
    return res.json();
  };
  return {
    async hourly(lat, lon, fromDay, toDay) {
      const { hourly } = await get(
        "https://air-quality-api.open-meteo.com/v1/air-quality" +
          `?latitude=${lat}&longitude=${lon}&hourly=pm2_5&timezone=UTC` +
          `&start_date=${date(fromDay)}&end_date=${date(toDay)}`,
      );
      const hours: Hours = {};
      hourly.time.forEach((t: string, i: number) => {
        const pm = hourly.pm2_5[i];
        if (pm !== null) hours[Date.parse(`${t}Z`) / 3_600_000] = pm;
      });
      return hours;
    },
    async search(query) {
      const { results = [] } = await get(
        "https://geocoding-api.open-meteo.com/v1/search" +
          `?count=8&name=${encodeURIComponent(query)}`,
      );
      return results.map((r: Record<string, never>): FoundPlace => ({
        label: [r.name, r.admin1, r.country].filter(Boolean).join(", "),
        lat: r.latitude,
        lon: r.longitude,
        country: r.country_code ?? null,
      }));
    },
  };
}

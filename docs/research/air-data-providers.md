# Free air data for an app that earns money

**Status:** Research · 2026-12-25 · For ticket [29](../tickets/29-paid-air-data.md) · Affects [ADR-0011](../adr/0011-air-quality-via-edge-function.md) and [ADR-0041](../adr/0041-server-limits.md) · Nothing is decided or built

Marks: **[C]** read on the official page or measured here. **[L]** seen only in a search result. This is not legal advice.

## Short answer

1. **We can probably keep the same air data for nothing.** Open-Meteo's free *API* is non-commercial only [C]. But it also publishes the files behind it in a public AWS bucket under CC BY 4.0 [C], a licence that allows commercial use. In our tests the files gave exactly the API's numbers.
2. **Ask Open-Meteo first** (info@open-meteo.com) whether a paid app may read the bucket directly. The licence says yes, but no page we found answers it in those words.
3. **Fallback: Open-Meteo's paid Standard plan,** about $29 a month [L]. It needs a new address and a key, nothing else.
4. **City search needs replacing too.** It uses the same non-commercial API. The GeoNames list behind it is free for commercial use.
5. **No other free service fits as well.** OpenWeather is the only close one.

## What FeFu needs

- Hourly PM2.5 anywhere in the world, up to 92 days back and 3 days ahead
- The right to use it in a paid app, and to **keep the hours for years**: a lung that comes back on another phone needs them ([ADR-0044](../adr/0044-google-sign-in.md))
- City search

## Comparison

| Provider | Free in a paid app? | Hours back / ahead | May we store it? | Verdict |
|---|---|---|---|---|
| **Open-Meteo files on AWS** | Yes, CC BY 4.0 [C] | Since Aug 2022 / about 4 days [C] | Yes [C] | **First choice** |
| **OpenWeather** Air Pollution | Yes, ODbL. 60 calls a minute, 1M a month [C] | Since Nov 2020 / 4 days [C] | Yes, but share-alike [C] | Backup |
| **CAMS** direct (Copernicus) | Yes, CC BY [C] | Since 2015 / 5 days | Yes [C] | Same data, more work: needs a job that converts large files |
| **NASA GEOS-CF** | Probably [L] | Since 2018 / 5 days [C] | Probably [L] | Independent model, one run a day. Its point API is by request |
| Open-Meteo free API | **No** [C] | 92 days / 3 days (what we use) | Yes [C] | Must stop before earning |
| WeatherAPI.com | Yes, 100,000 calls a month [C] | **1 day** / 3 days [C] | Forecasts 24 hours at most [C] | Too little history |
| Google Air Quality | 10,000 calls a month, 70,000 on the India price list [C] | 30 days / 4 days [L] | Forecasts **1 hour** at most [C] | Its terms allow only route planning, and risk indices and research [C] |
| WAQI (aqicn.org) | **No**, "paid applications" are excluded [C] | – | No [C] | Out |
| Weatherbit | **No** [C] | – | – | Out |
| OpenAQ | Unclear: its pages disagree, and each source has its own licence | Measured only, no forecast | Depends on the source | Only to check our numbers |
| CPCB (India) | Open licence, but data.gov.in says it has no API [L] | – | – | Out for now |

Not settled: IQAir (its page blocked us), Visual Crossing (free commercial use, 1,000 records a day, but we did not confirm air quality on that plan), Tomorrow.io (free-plan terms not checked) and Ambee (no public prices).

## The first choice in detail

**Tested on 2026-12-25** by reading the files from this computer and comparing them with the live API:

| Place | Hours compared | Identical |
|---|---|---|
| Mumbai, 92 days back | 2,304 | 2,304 |
| Mumbai, Bengaluru, New York, London, São Paulo (world data) | 312 each | all |
| Delhi (world data) | 216 | 216 |
| London, Paris (European data) | 193 each | all |

- **Small:** about 34 KB for 92 days and 8 KB for 12 days. The files are about 47 MB each, but only the needed part is read.
- **Quick enough:** 1.5 to 5 seconds here, for 15 to 60 small requests.
- **Fresh enough:** new data every 12 hours. Our refresh every 3 hours could become rarer.
- **No key, AWS account or server of our own.** It should run inside today's Supabase function, behind the same `Provider` interface, without an app update.

**Risks**
- **Supabase allows 2 seconds of processor time per worker** [C], and a worker can serve several requests. 92 days took about 0.5 seconds here. **Not yet tried on Supabase.** Older days can be fetched in smaller parts.
- **No promise of uptime.** AWS sponsors the bucket, and it could change or end. The cache, and a switch to the paid plan, cover this.
- **The nearest grid cell needs care.** Cells are 0.4° wide and some of our places lie exactly between two. Delhi's neighbours differed by up to 115 µg/m³ in the same hour. Our first try picked the wrong cell for Delhi and São Paulo, so this needs tests against the API.
- **Europe uses separate, finer files** (0.1°). To keep today's numbers there, both sets must be read.
- **The reader library** (`@openmeteo/file-reader`, version 0.0.21) is young and GPL-2.0. That is fine on our server, but it must not go into the app.

**What we must show:** credit and a link to Open-Meteo wherever the data appears, a link to the licence, and a note if we change the data [C]. Settings already names Open-Meteo and CAMS. Check the links.

**City search:** load a GeoNames city list into Postgres. It is CC BY 4.0, commercial use allowed [L], and needs its own credit. We did not measure its size or the quality of its search.

## If we pay instead

| Plan | Price | Calls | Places in use all day, at 8 calls each |
|---|---|---|---|
| Open-Meteo Standard | about $29 a month, $348 a year, **$2,088 for 6 years** [L] | 1M a month [C] | about 4,100 |
| OpenWeather Startup | $40 a month [C] | 10M a month | about 41,000 |

- Open-Meteo's Standard plan includes air quality and city search [C]. The price comes from its 2023 announcement and newer third-party pages, some of which say €29. **Check it at checkout.**
- The cost is the same for one user or thousands, because users in one grid cell share the answer.

## Why OpenWeather is only the backup

- **Share-alike:** a database built from its data may have to be offered under the same open licence once the app shows results from it [C]. Our air cache might count. Keep it apart from user data, and ask a lawyer before relying on this.
- **Its pages disagree:** the price page lists the Air Pollution API as free for everyone, another page only for paid plans [C]. Test with a real free key.
- **Other numbers:** it does not match today's data, so lungs would change speed.

## How good is the data?

CAMS is a model on a coarse grid, not a street measurement. One 2026 study of India is reported to find it about 56 µg/m³ too high [L]; we did not read it in full. Today's data has the same limit, so switching to the files makes it neither better nor worse.

## Suggested next steps

1. The owner emails Open-Meteo: "May a paid app read the CAMS files in your AWS bucket directly, with credit?"
2. Try the reader in a Supabase function and measure its processor time.
3. If both are fine, build it, with GeoNames for city search. If not, take the Standard plan.
4. Record the choice in ADR-0011 and set new limits in ADR-0041.

## Sources

Open-Meteo: [pricing](https://open-meteo.com/en/pricing), [terms](https://open-meteo.com/en/terms), [licence](https://open-meteo.com/en/licence), [open data](https://github.com/open-meteo/open-data), [AWS registry](https://registry.opendata.aws/open-meteo/), [2023 prices](https://openmeteo.substack.com/p/api-subscriptions-for-commercial) · OpenWeather: [prices](https://openweathermap.org/price), [licensing](https://openweathermap.org/guide), [Air Pollution API](https://openweathermap.org/api/air-pollution) · [ODbL](https://opendatacommons.org/licenses/odbl/1-0/) · [CAMS forecasts](https://ads.atmosphere.copernicus.eu/datasets/cams-global-atmospheric-composition-forecasts) · [GEOS-CF](https://gmao.gsfc.nasa.gov/gmao-products/geos-cf/faq_geos-cf/) · WeatherAPI.com: [prices](https://www.weatherapi.com/pricing.aspx), [terms](https://www.weatherapi.com/terms.aspx) · Google: [prices](https://developers.google.com/maps/billing-and-pricing/pricing), [India prices](https://developers.google.com/maps/billing-and-pricing/pricing-india), [terms](https://cloud.google.com/maps-platform/terms/maps-service-terms) · [WAQI terms](https://aqicn.org/api/tos/) · [Weatherbit](https://www.weatherbit.io/pricing) · [Visual Crossing](https://www.visualcrossing.com/weather-data-editions/) · [OpenAQ terms](https://docs.openaq.org/about/terms) · [data.gov.in](https://data.gov.in/resource/real-time-air-quality-index-various-locations) · [GeoNames](https://www.geonames.org/export/) · [Supabase limits](https://supabase.com/docs/guides/functions/limits) · [India study](https://link.springer.com/article/10.1007/s10661-026-16161-9)

# ADR-0037: An automatic backdrop

**Status:** Proposed · 2026-12-24 · Extends ADR-0031 · Ticket [10](../tickets/10-auto-backdrop.md)

## Context
The backdrop was always picked by hand, so most people would only ever see the open sky. The owner asked for one that follows where the user is.

## Decision

**Auto is one of the choices**
- It is the first one, and says which backdrop it stands for now, such as “Auto: Coast”.
- **New users start on it.** People who already use the app keep the backdrop they have. One picked by hand always wins.
- PM2.5 still decides the colour of the air.

**The rule.** The first that fits:
1. **Aurora:** from 62° north, while the sun is at least 6° below the horizon in that place. In Tromsø that is most of the day in January, and never in June.
2. **Coast:** the sea is within 10 km.
3. **Mountains:** at 2500 m or more, or at 1000 m or more where the land rises by 400 m within 10 km. High plains, such as Johannesburg, are not mountains, and neither is the shore of a deep lake, such as Kampala.
4. **City:** a city of a million people or more: within 10 km of its middle, or within 40 km of it where at least half of the land is built up.
5. **Meadow** everywhere else.

With no place known, it is the open sky.

**The map**
- It comes with the app as `assets/land.bin` (104 KB) and is read on the phone. **Nothing more about the place is sent anywhere**, and it works offline.
- It has one cell for each tenth of a degree, which is as fine as the place the app keeps (ADR-0004). So the distances above are from the middle of a cell, which can be up to 8 km from the user. It is found by the position, so a city picked by hand works too.
- `tool/build_land.dart` writes it from:
  - [Natural Earth 5](https://www.naturalearthdata.com/about/terms-of-use/), public domain: the land, the lakes, the built-up areas, and the cities with their size.
  - [ETOPO1](https://coastwatch.pfeg.noaa.gov/erddap/info/etopo180/index.html) by NOAA (Amante and Eakins, 2009), free to use and pass on: the heights.

## Rejected
- **Asking a map service:** it would send the place to one more company, and need a connection.
- **The country or city name:** says nothing about a village, and little about the sea or the hills.
- **The phone’s clock for the aurora:** summer in the far north has no night, and a city picked by hand can be half a day away.

## Consequences
- The backdrop can change by itself: at the next location update after a trip, or as it gets dark in the far north. It fades over.
- Whether the land is drawn as by day or by night still follows the phone’s dark mode, like the words on it. So an aurora can stand in a light sky.
- The records hold a `backdrop` of `null` for auto. No record at all means the open sky, which is what everybody had before.
- Without the map, auto is the open sky. The lung still loads.
- Natural Earth counts wide river mouths as sea, so Montréal and Philadelphia are on the coast. Large lakes are not the sea, so Chicago is a city.
- The map is as old as its sources. A town that has grown past a million since then stays a meadow until it is written again.

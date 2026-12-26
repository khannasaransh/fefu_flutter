# ADR-0016: Cigarette-equivalents as the headline, local AQI shown smaller

**Status:** Accepted · 2026-12-22 · Today's air adds up by the hour since [ADR-0055](0055-usual-day-and-air-so-far.md)

## Decision
- The headline is **cigarette-equivalents**: "≈ 4 cigarettes today".
- The local AQI is shown smaller. The scale is picked automatically from the user's country:
  - **US AQI** (US EPA), as the default;
  - **European index (EAQI)** in Europe;
  - **India's scale (NAQI)**, calculated ourselves from PM2.5 using the official breakpoints.
- A setting lets the user override the scale.
- The **country** also picks the quitline. It comes from:
  - the city, when the user picked one by hand;
  - otherwise a lookup of the position by the phone's own service (Google on Android, Apple on iOS and macOS). It is sent the rounded position only (about 11 km), each time the app takes a position. The location step and the location setting say so;
  - on web, Windows and Linux, which have no such service, the device's **time zone**, matched to a country with a table built into the app (IANA data, `tool/build_zone_countries.dart`). Nothing is sent anywhere. It is wrong only while the device's clock is set to another country's zone.
- If the lookup fails, the last known country is kept, and the next time the app is opened it tries again.

## Why not the device's language
It was used at first. A phone in Delhi set to English (US) then got the US scale and the US quitline.

## Consequences
- The model still only uses PM2.5 (ADR-0002). AQI is display only.

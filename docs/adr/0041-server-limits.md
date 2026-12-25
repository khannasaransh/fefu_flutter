# ADR-0041: Limits that protect the server

**Status:** Proposed · 2026-12-24 · Extends ADR-0011 and ADR-0012 · Extended by ADR-0045 · Ticket [14](../tickets/14-connect-supabase.md)

## Context
The project address and the publishable key are inside the app, so anyone can take them out and use them. Checked on 2026-12-24:
- Open-Meteo's free plan allows 10,000 calls a day, 5,000 an hour and 600 a minute, for the whole app. Each two weeks of data count as one call. It may block those who go over.
- Supabase's own check before a server function lets the publishable key through, so it does not prove that someone is signed in.
- Supabase allows 30 anonymous sign-ins an hour from one internet address.

## Decision

**The air server function**
- It answers only signed-in users, hidden accounts included. It checks this itself.
- It counts calls to the provider, not questions. An answer from the shared cache is free.
- **200 calls a day for one user.** A normal day needs about 10: the air is fetched again after three hours, and each city search is one call.
- **9,000 a day for everyone together,** a little under the provider's limit.
- Over a limit, a place whose hours are all in the cache still gets them, even if they are a few hours old. Otherwise the app keeps the air it has and tries again later. The count starts again at midnight UTC.
- The count holds only user ids and numbers. The first call of a new day deletes those of the day before, and a deleted user’s count goes with them.

**Anonymous sign-ins**
- The limit stays at 30 an hour during testing. Many phones on one mobile network can share an address, so it has to go up before the release (ticket [28](../tickets/28-store-listing.md)).
- Someone who is refused still has a working lung. It has no new air and no city search until the next try, and the records wait on the phone.
- No CAPTCHA. It would put a test in front of a login the user never sees. Think again if someone really makes accounts in bulk.
- Questions asked at the same time share one sign-in. Before this, a first start could make two accounts.

**The database**
- Every table says who may use it. Users can add and read their own records and nothing else (ADR-0010), except delete their whole account ([ADR-0042](0042-export-and-delete.md)).

**Bad-air alerts** ([ADR-0045](0045-bad-air-alerts.md))
- The `alerts` function needs about one call a day for each grid cell with a phone that wants them. It counts for one user of that cell.
- It answers only the schedule in the database.

## Consequences
- 9,000 calls are enough for about 1,100 grid cells in use all day. Beyond that, or before earning money, a paid plan is needed (ticket [29](../tickets/29-paid-air-data.md)), and these numbers change with it.
- Someone who makes many accounts can still use up the day's calls for everyone. Places in the cache go on working.
- The provider’s limits per hour and minute are not enforced. Only many accounts working together could reach them, and the provider may then refuse for a while.
- Not limited: how many records one user can add, and the size of the air cache. The cache grows by about 8,800 rows a year for each cell in use, and nothing deletes old hours. A lung that comes back on another phone needs them ([ADR-0044](0044-google-sign-in.md)). The free plan's database holds 500 MB. Someone who used up the day’s calls on long periods could add roughly 3 million rows in a day, which may be more than half of that. Watch its size in the dashboard.
- `dart run tool/check_server.dart` checks the rules on the real project from the outside.

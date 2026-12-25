# 25: Privacy policy

**What to build:** Users and both app stores can read in plain words what FeFu collects, why, where it goes and how to delete it. It has to match what the app really does, so it comes after the features that send data.

A person who knows the law should read it before launch.

**Written:** `assets/privacy.md`, for what the app does today. The app has no crash reports, analytics or purchases yet, so the text says there are none. Tickets [20](20-crash-reports.md), [21](21-usage-analytics.md) and [42](42-buy-first-lung.md) change it when they add them. That is why the first two boxes stay open.

**Still to do, by the owner:** a name and a public address for questions, both marked in the text, then approve it and put it on the web (README, “Privacy policy”).

**Blocked by:** [15: Export and delete my data](15-export-and-delete-data.md), [21: Usage analytics](21-usage-analytics.md), [22: Bad-air alerts](22-bad-air-alerts.md), [43: A new lung after a death](43-buy-next-lung.md)

**Status:** ready-for-human (written 2026-12-25, not committed)

- [ ] It covers smoking records, rough location (only while the app is open, [ADR-0043](../adr/0043-no-background-location.md)), the hidden account, what Google passes on when signing in (name, email address, picture address, [ADR-0044](../adr/0044-google-sign-in.md)), crash reports, analytics, alerts and purchases, including what the server keeps about a purchase after deleting
- [ ] It names the services that receive data: Supabase, Firebase, the air data provider, Google for signing in, and Google and Apple for payments
- [x] It says how long Supabase keeps technical logs after deleting, and that an exported file stays with the user ([ADR-0042](../adr/0042-export-and-delete.md))
- [ ] It explains how to export and delete data, and how to reach the owner
- [x] Every claim is checked against the app and the server
- [x] It says that the app is for people aged 18 and over
- [ ] The owner has approved it and put it on a public web address
- [x] It can be opened from Settings and during onboarding

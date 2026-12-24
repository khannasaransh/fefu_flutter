# 25: Privacy policy

**What to build:** Users and both app stores can read in plain words what FeFu collects, why, where it goes and how to delete it. It has to match what the app really does, so it comes after the features that send data.

A person who knows the law should read it before launch.

**Blocked by:** [15: Export and delete my data](15-export-and-delete-data.md), [21: Usage analytics](21-usage-analytics.md), [22: Bad-air alerts](22-bad-air-alerts.md), [43: A new lung after a death](43-buy-next-lung.md)

**Status:** ready-for-agent

- [ ] It covers smoking records, rough location, the hidden account, crash reports, analytics, alerts and purchases, including what the server keeps about a purchase after deleting
- [ ] It names the services that receive data: Supabase, Firebase, the air data provider, and Google and Apple for payments
- [ ] It says how long Supabase keeps technical logs after deleting, and that an exported file stays with the user ([ADR-0042](../adr/0042-export-and-delete.md))
- [ ] It explains how to export and delete data, and how to reach the owner
- [ ] Every claim is checked against the app and the server
- [ ] It says that the app is for people aged 18 and over
- [ ] The owner has approved it and put it on a public web address
- [ ] It can be opened from Settings and during onboarding

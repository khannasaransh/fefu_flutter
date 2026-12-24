# 29: Paid air data before earning money

**What to build:** The free air data is only for apps that make no money (ADR-0011). Before FeFu has ads, sales or subscriptions, it needs a paid plan or another provider. Lungs will be sold from the first public release (ADR-0035), so this comes before the launch. One payment has to cover up to 6 years of air data.

**Blocked by:** None (can start immediately)

**Status:** ready-for-human

- [ ] Prices and terms of the current provider and at least one other are compared for the expected number of users
- [ ] A plan is chosen, with its yearly cost
- [ ] The server function uses it, without an app update
- [ ] The daily limits of the server function match the new plan, with a new file in `supabase/migrations/` (ADR-0041)
- [ ] The source named in the app is still correct
- [ ] ADR-0011 records the choice

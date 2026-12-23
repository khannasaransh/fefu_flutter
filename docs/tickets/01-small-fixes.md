# 01: Four small fixes

**What to build:** Four rough edges found while using the app are gone:

- Home's headline can say "≈ 0.5 cigarettes" while the line below says "0.7 from the air". The two should agree.
- Trends treats an unfinished today like a full day, so the last point looks better or worse than it is.
- On the web, Enter does nothing on the cigarettes-a-day question in onboarding.
- On phones with a gesture bar, there is an empty gap above the link to Trends when the sheet on Home is pulled up.

**Blocked by:** None (can start immediately)

**Status:** done (2026-12-23, not committed)

- [x] With only air and no cigarettes logged, the headline and the air line on Home show the same amount
- [x] Trends either leaves today out of the lines or clearly marks it as unfinished
- [x] In a web build, Enter on the cigarettes-a-day question goes on to the next question, as it does for the name and age
- [x] The sheet on Home has no empty gap above its link to Trends, on a small and a large phone
- [x] Each fix has a test, or a note saying why it can only be checked by hand

**Found on the way, and fixed too**
- The sheet on Home sat behind the phone's gesture bar, and on small phones so did its handle.
- Enter was ignored only when pressed right after the last key. The daily total and the question after an absence had the same fault, and could save the number from before the last key. Naming a new lung ignored it too.

**Checked by eye:** how today is drawn in Trends (an outlined bar, dashes and an open dot) and what a touch on it shows. Charts are painted, so tests can only read the words around them.

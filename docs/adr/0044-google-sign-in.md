# ADR-0044: Google sign-in

**Status:** Proposed · 2026-12-24 · Replaces the phone-number sign-in of ADR-0012, and settles which phone sets the location (ADR-0010) · Ticket [17](../tickets/17-phone-sign-in.md)

## Context
Until now a new phone or a reinstall loses the lung. ADR-0012 planned a phone number with a code by SMS, which costs money for every message. The owner chose Google as the only way to sign in.

## Decision

**Signing in**
- It is optional. Settings offers it with the reason. The first screen offers it too, because after a reinstall there is no lung yet, and without a lung there are no Settings.
- The Google account is **linked to the hidden account**, whose id stays the same. No record moves.
- The app uses Google’s own account chooser on **Android**, and hands the proof it gives (an ID token with a nonce) to Supabase. Nothing is sent to Google before the user taps the button. For that reason only the Android part of the `google_sign_in` package is in the app: its web part loads a script from Google as soon as the page opens.
- Where it cannot work, it is not offered: on other platforms, and in a build without a `GOOGLE_CLIENT_ID`.

**When the Google account already has a lung**

The app looks into that account beside its own one, so that nothing changes before it is clear what to do.

| On this phone | In the Google account | What happens |
|---|---|---|
| No lung | A lung | The lung comes here |
| A lung | None | The lung goes there |
| A lung | The same one | The records are put together |
| A lung | Another one | **The user is asked** which one stays, and again before the other one is deleted. Cancelling changes nothing |

“The same one” means that one side has the birth of the other side’s newest lung.

- The lung that is given up is deleted on the server and on the phone. This is the second exception to records that stay for ever (ADR-0010), after “Delete my data” (ADR-0042).
- The server’s part comes first. If it fails, both lungs are as they were. If the app stops in the middle, signing in again goes on from there.
- Two phones that are both signed in, and each start a lung without a connection, have different lungs too. The second one to reach the server is signed out and stops its backup. Settings asks the user to sign in again, which brings up the question. Until then nothing on that phone can touch the Google account.

**Which account the records belong to**
- The phone remembers it. If a **hidden** account is gone, a new one gets every record again. Before this, records that had been sent were missing there.
- If a phone can no longer open its **Google** account, nothing is sent to a hidden one. Settings says “Sign in again”.

**The primary phone**
- The phone where the user signed in last sets the location, or the one that began the lung if several had signed in before. Tapping “Follow my location” on another one makes that the primary phone. This is a record (`phone`), so all phones know.
- A phone that shares its lung asks the server first, and only then looks for its position.
- Without any such record there is only one phone, and everything is as before.

**The air of a lung that came back**
- The provider has only about 90 days. The phone asks our server for what is older, and gets what was saved when the first phone needed it. This never calls the provider and does not count against the daily limits (ADR-0041).
- What is stored for good, a death or a milestone, waits for that air.

**Days away and permissions**
- Days count as away only if no phone was used. After coming back, that is since the last record.
- When a lung comes back, the phone asks at once for notifications and the location, if the lung uses them. The first questions, which do that otherwise, were skipped.

**Export and delete (ADR-0042)**
- The export has the name, the email address and everything else that Google passed on.
- Deleting the account on the server takes the link, the name, the email address and the picture address with it. The dialog says that the Google account may still list FeFu under its connected apps. After a restart, the phone can no longer take the app off that list itself.
- A phone that is signed out can only delete what is on it, and says so.

## Consequences
- Two phones that both signed in before there was a lung, both began one offline and both send it within the same second or so can still mix the two. The server cannot refuse the second one, and this is too unlikely to build something for.
- The owner has to set it up at Google and in Supabase ([README](../../README.md#google-sign-in)).
- If a phone was offline while another one became the primary, and it still has no connection, it can add its own location until it has one again.
- Another phone keeps its copy of the lung after everything was deleted on the first. Signing in there again backs that copy up again.
- A **mistake in the setup looks like cancelling** on Android: Google reports both the same way. The log has the details.
- There is no signing out, because nobody asked for it. Deleting everything signs out.
- **iPhone** has none yet. Apple usually asks for another private way to sign in beside Google (App Store guideline 4.8), so this has to be decided in ticket [27](../tickets/27-iphone-build.md).
- The hours of a place are kept on the server for good, so this grows with the number of places, not of users.

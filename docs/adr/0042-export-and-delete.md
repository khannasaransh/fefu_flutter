# ADR-0042: Export and delete my data

**Status:** Proposed · 2026-12-24 · Makes one exception to ADR-0010 · With a Google account: [ADR-0044](0044-google-sign-in.md) · What stays of a purchase: [ADR-0052](0052-how-buying-works.md) · Ticket [15](../tickets/15-export-and-delete-data.md)

## Context
App stores and privacy laws expect that users can get a copy of their data and delete it. Records are append-only, and users have no right to delete them on the server (ADR-0010).

## Decision

**Export**
- One CSV file, because any spreadsheet app opens it and other programs can read it too.
- One line for each record, oldest first: in plain words, then the time in UTC, the id, the kind and the stored data exactly as it is. A kind without words is still there.
- The id of the hidden account is in it too, so that the owner can find it when somebody asks for help. So is “estimates, not medical advice” (ADR-0002).
- It comes from the phone and needs no connection. The phone has every record, also those not sent yet.
- The user picks where to keep it. The app keeps no copy.
- Not in it: downloaded air data, which is not about the user, and the lung's state, which is worked out from the records.

**Delete**
- An exception to append-only. (The other one is giving up a lung when signing in, [ADR-0044](0044-google-sign-in.md).) It is all or nothing: single records still stay.
- It says what will be lost, and asks once more.
- **The server first, then the phone.** If the server cannot be asked, nothing is deleted, and the user can try again.
- On the server, `delete_my_account()` deletes the account of whoever asks. It takes no user id, so it can never be somebody else's. Every table that names a user has to do it with `on delete cascade`, and then goes with it.
- On the phone every table is emptied and the file is written anew, because deleted rows can otherwise still be read in it. Planned notifications are cancelled, the home-screen widget is cleared, and the last picture that was shared is deleted ([ADR-0047](0047-share-card.md)). If the app is closed in the middle, the next start finishes it, on the server too. The user had said yes twice.
- Backups and air downloads wait their turn. What arrives after deleting is thrown away, and no new hidden account is made for a user who is gone.
- **Android's own backup is off.** It copied the records to the user's Google account, where the app cannot delete them, and a reinstall could have brought them back. ADR-0012 says already that a reinstall loses the lung for now.

## Consequences
- After deleting, choosing a place makes a new, empty hidden account, like on a first start.
- If the server deletes the account but its answer gets lost, the app says that it could not finish. Trying again finishes it. Without that, the records on the phone stay, and a new hidden account gets them ([ADR-0044](0044-google-sign-in.md)).
- If the phone has lost its hidden account, it can no longer show whose records they are. Deleting then only reaches the phone. The owner can delete the account in the Supabase dashboard, if the user has its id from an export.
- Supabase may keep technical logs, with the internet address, for a short time after deleting. The privacy policy has to say so (ticket [25](../tickets/25-privacy-policy.md)).
- The date of a record is the day it counts for, and the time is shown for where the phone is now. After a long flight the two may not fit together. The UTC time beside them is exact.
- A file that was exported stays where the user put it.
- Both are in Settings, which needs a living lung. After days away the question about them has to be answered first, and after a death a new lung has to be named. Once lungs cost money, that has to change (ticket [43](../tickets/43-buy-next-lung.md)).
- `dart run tool/check_server.dart` deletes its own accounts, which checks all this on the real project.

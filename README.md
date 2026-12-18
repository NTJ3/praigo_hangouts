# PRAiGO — Join a Hangout

Spontaneous, same-day hangouts happening in the next 6 hours — create a meetup in seconds or grab an open spot before it fills up.
Built with Flutter (Material 3), Riverpod, and Supabase (Anonymous Auth, Postgres row-locked RPCs, and Realtime).

<!-- Screenshots / GIF placeholders -->
| Feed | Join / Full | Create hangout |
| --- | --- | --- |
| ![Feed screenshot](docs/screenshots/feed.png) | ![Join flow GIF](docs/screenshots/join.gif) | ![Create screenshot](docs/screenshots/create.png) |

---

## Run it

- **Flutter / Dart**: Flutter `3.41.0` (stable), Dart `3.11.0`

```bash
cp env.example.json env.json
# Fill in SUPABASE_URL and SUPABASE_KEY in env.json

flutter pub get
flutter run --dart-define-from-file=env.json
```

Target either an Android emulator or an iOS simulator (`--dart-define-from-file=env.json` is required so `AppConfig.fromEnvironment()` reads `SUPABASE_URL` and `SUPABASE_KEY` at compile time; if either is missing, the app shows a **Missing Supabase config** screen instead of crashing).

---

## Use my demo backend

Put these values in `env.json`:

```text
SUPABASE_URL=...
SUPABASE_KEY=...
```

_(Placeholders — fill in the demo project URL and publishable/anon key.)_

---

## Use your own backend

1. Create a new Supabase project.
2. Run [`supabase/migrations/0001_init.sql`](supabase/migrations/0001_init.sql) in the SQL Editor (creates `hangouts`, `hangout_attendees`, triggers, `join_hangout` / `leave_hangout` RPCs, RLS policies, and Realtime publication).
3. In **Authentication → Providers / Settings**, enable **Email** (with email confirmation off for demo testing) and **Anonymous Sign-Ins**.
4. Copy your project URL and publishable/anon key into `env.json` and run the app.

---

## How to test with two users

1. Create two accounts (or one account + **Continue as guest**) on two emulators/devices, **or** use the app bar overflow menu (**Sign out**) on one device to sign out and sign in as the other account (the app bar shows your email, or `Guest · <last4>` for guests).
2. As **User A**, tap **New hangout** and create a hangout with **Max people = 2** (host counts as 1, leaving `1 spot left`).
3. As **User B**, tap **Join** on that hangout. Both users immediately see **Full** (via optimistic update + Realtime).
4. Try joining with a third user — the button is disabled **Full**. If two users tap **Join** simultaneously on the last spot, the database row lock serializes them: one succeeds and the other rolls back and sees `"This hangout just filled up."`.

_Note: Email confirmation is off for the demo; at launch it would be on and restricted to college email domains._

---

## Architecture

- **`lib/models/`**: Immutable value types (`Hangout`, `NewHangout`) with `copyWith`, value equality, and derived getters (`spotsLeft`, `isFull`, `isJoinedBy`, `isHostedBy`, `hasStarted`).
- **`lib/domain/`**: Pure Dart with zero Flutter or Supabase imports (`join_rules.dart`, `hangout_validator.dart`, `hangout_exceptions.dart`). Keeping join/leave rules in pure Dart makes them fast to unit-test and lets the controller reuse the exact same checks for instant local feedback before hitting the network.
- **`lib/data/`**: `HangoutRepository` interface, `SupabaseHangoutRepository`, and `supabase_error_mapper.dart`. The server is the final authority: `join_hangout` / `leave_hangout` RPCs lock the hangout row (`FOR UPDATE`) to serialize concurrent joins, triggers validate start times and auto-add the creator, and RLS blocks direct inserts/deletes on `hangout_attendees`. All PostgREST/socket/timeout errors are mapped to typed `HangoutException`s inside the repository.
- **`lib/state/`**: Riverpod (`Notifier`, `AsyncNotifier`, `Provider`, `StreamProvider` — no codegen). `HangoutsController` performs optimistic updates with a `pendingHangoutIdsProvider` guard, rolls back on `HangoutException`, ignores stale fetch responses via a generation counter, preserves pending optimistic entries across silent refreshes, and listens to debounced (300 ms) Realtime changes. `feedProvider` combines `hangoutsControllerProvider`, `clockProvider`, and `tickerProvider` (30 s tick) so started hangouts drop off automatically.
- **`lib/ui/`**: Material 3 Feed and Create screens, missing-config / auth-loading / error gates, and an `AppLifecycleListener` that triggers a silent refresh on `AppLifecycleState.resumed` in case the Realtime socket dropped in the background.

---

## Edge cases handled

| Edge case | Where handled |
| --- | --- |
| Missing `SUPABASE_URL` / `SUPABASE_KEY` | `main.dart` skips `Supabase.initialize`; `app.dart` shows `MissingConfigScreen` |
| Concurrent last-spot join race | DB (`SELECT ... FOR UPDATE` in `join_hangout` RPC) + `HangoutsController` rollback + silent refresh + SnackBar |
| Double-tapping Join / Leave | `pendingHangoutIdsProvider` blocks duplicate calls and disables button with progress indicator |
| Silent refresh racing with pending join | `HangoutsController._mergeWithPendingOptimistic` preserves local optimistic item while ID is pending |
| Out-of-order fetch responses | `HangoutsController._fetchGeneration` discards responses from older fetch generations |
| Realtime socket drop while backgrounded | `FeedScreen` `AppLifecycleListener` triggers `silentRefresh()` on resume |
| Hangout starts while user views feed | `tickerProvider` (30 s) triggers `feedProvider` recomputation to filter out `startTime <= now` |
| Host trying to leave own hangout | `join_rules.leave` throws `CreatorCannotLeaveException` locally; UI shows `Hosting` chip; DB enforces `creator_cannot_leave` |
| Late-night time picker rollover (e.g. 11 PM → 1 AM) | `HangoutValidator.resolvePickedTime` rolls earlier clock times to tomorrow, then enforces the 6-hour rule |
| User lingers on create form until start time passes | Server trigger raises `start_time_in_past`; `CreateHangoutScreen` keeps form inputs and displays the mapped error |

---

## Trade-offs & next steps

- **Anonymous auth vs verified identity**: Anonymous sign-in removes friction for testing and demos, while a campus or community launch would swap in verified college email / SSO without changing domain or hangout state logic.
- **Abuse & spam protection**: No rate limiting or CAPTCHA is included yet; production should add Supabase Auth CAPTCHA / rate limits and per-user active hangout caps.
- **Attendee query shape**: Fetching `hangout_attendees(user_id)` per hangout is simple and fine at small group sizes (max 50), whereas higher scale would move to a view or RPC returning `attendee_count` + `joined_by_me` to avoid transferring full attendee lists.
- **Scope intentionally left out**: No hangout editing or cancellation, no waitlist when full, and no push notifications.

---

## Product note

### Who this is for & what I left out

### The number I'd watch in week one

### Biggest risk & one change

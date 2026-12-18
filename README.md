# PRAiGO: Join a Hangout

A Flutter mobile app where students see hangouts starting in the next 6 hours, create one, and join or leave with live spot counts.
Built with Material 3, Riverpod, and Supabase (Auth, Postgres row-locked RPCs, and Realtime).

Demo video: <link>

---

## Features

- Feed (next 6 h, soonest first, live updates)
- Create (title, place, start time with quick chips, max 2–50; host auto-joins)
- Join/leave with instant feedback
- Full hangouts can't be joined, even when two people tap the last spot at the same time
- Email/password sign-up and sign-in, or continue as guest

---

## Run it

- **Flutter**: `Flutter 3.41.0 • channel stable • https://github.com/flutter/flutter.git`

1. Clone the repository and fetch dependencies:
   ```bash
   git clone <repo-url>
   cd praigo_hangouts
   flutter pub get
   ```
2. Create `env.json` in the project root:
   ```json
   {
     "SUPABASE_URL": "https://<ref>.supabase.co",
     "SUPABASE_KEY": "<publishable-or-anon-key>"
   }
   ```
3. Run on an Android emulator or iOS simulator:
   ```bash
   flutter run --dart-define-from-file=env.json
   ```

> **Note:** Restart the app fully after changing `env.json` (hot reload will not pick up `--dart-define-from-file` changes).

---

## Demo backend (ready to use)

Put this in `env.json` to point directly at the demo backend:

```json
{
  "SUPABASE_URL": "https://ugropejilhbdvkizbgac.supabase.co",
  "SUPABASE_KEY": "sb_publishable_VXRiabK3HTNkROfnV3u-Ug_w8sK5FZC"
}
```

The publishable key is safe to share because Row Level Security and server-side functions protect the data; the project may need a minute to wake up if it was idle.

---

## Use your own Supabase project

1. Create a new Supabase project.
2. Run [`supabase/migrations/0001_init.sql`](supabase/migrations/0001_init.sql) in the SQL Editor.
3. Under **Authentication**, enable **Anonymous Sign-Ins**, enable **Email**, and turn **Confirm email** off for the demo.
4. Put the **Project URL** (without `/rest/v1` or trailing slash) and publishable/anon key into `env.json`.

---

## How to test the join logic (2 minutes)

1. Emulator A: create an account, create a hangout with max 2 — it shows "Hosting", 1 spot left.
2. Emulator B: continue as guest — the hangout appears live — tap Join — both show Full.
3. Emulator B: tap Leave — both go back to 1 spot left.
4. Last-spot race: tap Join on two devices at once — one gets in, the other sees "This hangout just filled up." and the card rolls back.
5. Run `flutter test`.

---

## Architecture

```text
lib/
  app.dart
  main.dart
  core/
    clock.dart
    config.dart
  data/
    auth_repository.dart
    hangout_repository.dart
    supabase_auth_repository.dart
    supabase_error_mapper.dart
    supabase_hangout_repository.dart
  domain/
    auth_exceptions.dart
    auth_validator.dart
    hangout_exceptions.dart
    hangout_validator.dart
    join_rules.dart
  models/
    app_user.dart
    hangout.dart
    new_hangout.dart
  state/
    auth_controller.dart
    create_hangout_controller.dart
    feed_provider.dart
    hangouts_controller.dart
    providers.dart
  ui/
    auth/
    create/
    feed/
    widgets/

test/
  data/
    supabase_error_mapper_test.dart
  domain/
    auth_validator_test.dart
    hangout_validator_test.dart
    join_rules_test.dart
  fakes/
    fake_auth_repository.dart
    fake_hangout_repository.dart
  state/
    hangouts_controller_test.dart
  ui/
    auth_screen_test.dart
    feed_screen_test.dart
```

- **Layers**: `models` / `domain` / `data` / `state` / `ui`.
- **Pure domain rules**: Join rules are pure Dart, unit-tested, and reused for instant optimistic UI.
- **Repository boundary**: The repository interface hides Supabase; tests use an in-memory fake with no network.
- **State management**: Riverpod `AsyncNotifier` with optimistic update + rollback, a pending set (double-tap guard), a fetch-generation counter (stale responses ignored), and realtime + refresh on resume.
- **Server authority**: `join_hangout` locks the hangout row (`SELECT … FOR UPDATE`) so concurrent joins are serialized; the primary key prevents double joins; RLS + minimal grants mean attendees can only change through the functions.

---

## Edge cases handled

| Edge case | Where it's handled |
| --- | --- |
| Last spot raced | DB (`join_hangout` `SELECT … FOR UPDATE`) + `HangoutsController` rollback + silent refresh + UI `SnackBar` |
| Double tap | `pendingHangoutIdsProvider` guard in `HangoutsController` + disabled button with spinner in `HangoutCard` |
| Join twice | `join_rules.join` (`AlreadyJoinedException`) locally + `join_hangout` RPC / composite primary key in DB |
| Join after start | `join_rules.join` (`HangoutStartedException`) locally + `join_hangout` RPC check in DB |
| Host tries to leave | `join_rules.leave` (`CreatorCannotLeaveException`) locally + `Hosting` chip in `HangoutCard` + `leave_hangout` RPC check in DB |
| Stale realtime refresh during a request | `HangoutsController._mergeWithPendingOptimistic` preserves local optimistic state while ID is pending + `_fetchGeneration` ignores older responses |
| Network failure (rollback + message) | `supabase_error_mapper.dart` (`NetworkException`) + `HangoutsController` rollback + UI `SnackBar` |
| Start time in the past / more than 6 h ahead | `HangoutValidator.validateStartTime` on client + `before_insert_hangout` trigger on server |
| Midnight time-picker rollover | `HangoutValidator.resolvePickedTime` rolls earlier picked clock times to tomorrow before applying the 6-hour rule |
| Time zones (UTC to server) | `SupabaseHangoutRepository` sends `toUtc().toIso8601String()` and parses responses with `.toLocal()` |
| Hangouts dropping off as time passes | `tickerProvider` (30 s stream) triggers `feedProvider` recomputation to filter `startTime > now` |

---

## Tests

38 tests passing (`flutter test --reporter expanded`, offline with fake repositories and a fixed clock):

- **Domain (`21`)**
  - `join_rules_test.dart` (`9`):
    - `1. join adds the user and reduces spotsLeft by 1`
    - `2. joining a full hangout throws HangoutFullException and input is unchanged`
    - `3. joining twice throws AlreadyJoinedException`
    - `4. joining after start throws HangoutStartedException`
    - `5. leave frees a spot and the same user can join again`
    - `6. leaving when not joined throws NotJoinedException`
    - `7. creator leaving throws CreatorCannotLeaveException`
    - `8. last spot: user A joins successfully, then user B throws HangoutFullException`
    - `9. already joined user on a full hangout gets AlreadyJoinedException`
  - `hangout_validator_test.dart` (`9`):
    - `valid input returns no errors`
    - `empty or whitespace-only title fails`
    - `title over 60 characters fails after trimming`
    - `empty or whitespace-only place fails`
    - `place over 80 characters fails after trimming`
    - `max people must be between 2 and 50 inclusive`
    - `start time in the past or equal to now fails`
    - `start time more than 6 hours ahead fails`
    - `picked time earlier than now rolls over to tomorrow and is validated`
  - `auth_validator_test.dart` (`3`):
    - `email requires non-empty valid format`
    - `password requires at least 6 characters`
    - `confirm password must match password on sign up`
- **Data (`4`)**
  - `supabase_error_mapper_test.dart` (`4`):
    - `maps every documented PostgrestException error code`
    - `maps unknown PostgrestException message to UnknownHangoutException`
    - `maps socket and timeout errors to NetworkException`
    - `maps arbitrary unknown errors to UnknownHangoutException`
- **State (`7`)**
  - `hangouts_controller_test.dart` (`7`):
    - `join updates state optimistically before repository future completes`
    - `concurrency: last spot taken before join reaches server rolls back and refreshes full state`
    - `double tap: two rapid join calls trigger exactly one repository call`
    - `silent refresh while join is pending keeps optimistic version`
    - `older fetch response arriving after newer one is ignored`
    - `leave as creator throws locally without calling repository`
    - `feed filters out started and >6h hangouts, sorts ascending, and drops started on tick`
- **UI & Auth (`6`)**
  - `feed_screen_test.dart` (`2`):
    - `tap Join updates spots chip and button becomes Leave; full hangout button is disabled`
    - `concurrent join conflict shows SnackBar and updates card to Full`
  - `auth_screen_test.dart` (`4`):
    - `tapping Continue as guest calls signInAsGuest once`
    - `submitting Create account with short password shows error and does not call signUp`
    - `signUp without session shows email confirmation message inline`
    - `invalid credentials maps to friendly inline error`

---

## Trade-offs & next steps

- Guest + email auth now → verified college email at launch.
- No rate limiting or CAPTCHA yet.
- The attendee list is fetched per hangout (fine at this scale; a view or RPC with counts at scale).
- No edit/cancel, waitlist, chat, or notifications.
- Natural-language/voice quick create ("chai at canteen in 20 for 4").

---

## Product note

### Who this first screen is for, and what I left out on purpose

### The number I'd watch in week one

### The biggest risk, and one change to reduce it

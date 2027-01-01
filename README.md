# PRAiGO: Join a Hangout
![CI](https://github.com/NTJ3/praigo_hangouts/actions/workflows/ci.yml/badge.svg) ![Tests](https://img.shields.io/badge/tests-56%20passing-brightgreen) ![Flutter](https://img.shields.io/badge/Flutter-3.41.0-02569B?logo=flutter) ![Riverpod](https://img.shields.io/badge/state-Riverpod-0553B1) ![Supabase](https://img.shields.io/badge/backend-Supabase-3ECF8E?logo=supabase)

A Flutter mobile app where students see hangouts starting in the next 6 hours, create one, and join or leave with live spot counts.
Built with Material 3, Riverpod, and Supabase (Auth, Postgres row-locked RPCs, and Realtime).

| Area | What's covered | Tests |
|---|---|---|
| Domain: join rules | join/leave/cancel/end, status transitions, lag guard, host rules, last-spot race | 19 |
| Domain: validators | title/place/max people/duration (15–480), past/too-far start, end-time rollover, auth | 14 |
| Data | Supabase error mapping | 4 |
| State | optimistic update/cancel/end, rollback, double-tap guard, stale refresh, 4-tab sorting | 9 |
| UI | join/leave, Starting… lag, Completed/Cancelled chips, attendee gate, host cancel/end, auth | 10 |
| **Total** | | **56** |

---

## Demo: 

| Demo 1 | Demo 2 |
| :---: | :---: |
| [Download Demo 1 (.mov, 34 MB)](https://github.com/NTJ3/praigo_hangouts/raw/main/demos/abcd@gmail.comuser.mov)<br>[View in repo](demos/abcd@gmail.comuser.mov) | [Download Demo 2 (.mp4, 36 MB)](https://github.com/NTJ3/praigo_hangouts/raw/main/demos/ntttest333andguestuser.mp4)<br>[View in repo](demos/ntttest333andguestuser.mp4) |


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

## Hangout lifecycle

```text
upcoming ──▶ ongoing ──▶ completed | ended
   │
   └──▶ cancelled
```

- **Stored status & four tabs**: Each hangout has a server-stored `status` (`upcoming`, `ongoing`, `completed`, `ended`, `cancelled`) mapped to four tabs:
  - **Upcoming**: `upcoming` (ascending by start time)
  - **Ongoing**: `ongoing` (ascending by end time)
  - **Completed**: `completed` and `ended` (descending by start time)
  - **Cancelled**: `cancelled` (descending by `cancelled_at`)
- **Enforced transitions**: Allowed transitions are enforced in Postgres by a `before update of status` trigger (`invalid_status_transition`) and mirrored in `domain/status_transitions.dart`.
- **pg_cron + host actions**: A `pg_cron` job advances `upcoming → ongoing` and `ongoing → completed` every minute, while host actions cover `cancel_hangout` (upcoming only) and `end_hangout` (ongoing only).
- **Cron-lag guard**: `join` and `leave` also check `start_time` against `now` (both locally and in the SQL RPCs), because `pg_cron` runs once a minute and can lag slightly behind wall-clock start time.
- **Completed vs ended**: `completed` (time elapsed) and `ended` (ended early by host) are stored separately for future analytics on early endings, but share the same `"Completed"` chip in the UI (with `"Ended early by host"` shown on the detail screen for `ended`).
- **Who can open what**: `upcoming` and `ongoing` hangouts can be opened by anyone; `completed`, `ended`, and `cancelled` hangouts can only be opened by people who joined (including the host).

What's next: see [docs/PENDING.md](docs/PENDING.md).

### Building together on the call

- Chat for attendees
- Online/offline presence (Supabase Presence)
- Waitlist with auto-promotion
- "Still coming?" confirmation
- Check-in / no-show tracking
- Edit hangout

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
    status_transitions.dart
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
    detail/
    feed/
    widgets/

test/
  data/
    supabase_error_mapper_test.dart
  domain/
    auth_validator_test.dart
    hangout_validator_test.dart
    join_rules_test.dart
    status_transitions_test.dart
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
| Hangouts moving between tabs | `pg_cron` advances `status` every minute and Supabase Realtime triggers a silent refresh |
| Cron lag at start time | `join`/`leave`/`cancel` reject `now >= startTime`; upcoming cards past `startTime` show `"Starting…"` with no Join button |

---

## Tests

Tests, static analysis and a format check run on every push via GitHub Actions (`.github/workflows/ci.yml`).

56 tests passing (`flutter test --reporter expanded`, offline with fake repositories and a fixed clock):

- **Domain (`33`)**
  - `status_transitions_test.dart` (`2`):
    - `HangoutStatus serialization fromDb and toDb round-trip every status`
    - `canTransition every allowed transition returns true and every other returns false`
  - `join_rules_test.dart` (`17`):
    - `1. join adds the user and reduces spotsLeft by 1`
    - `2. joining a full hangout throws HangoutFullException and input is unchanged`
    - `3. joining twice throws AlreadyJoinedException`
    - `4. joining after start throws HangoutStartedException even if status is still upcoming`
    - `5. leave frees a spot and the same user can join again`
    - `6. leaving when not joined throws NotJoinedException`
    - `7. creator leaving throws CreatorCannotLeaveException`
    - `8. last spot: user A joins successfully, then user B throws HangoutFullException`
    - `9. already joined user on a full hangout gets AlreadyJoinedException`
    - `10. joining or leaving a cancelled hangout throws HangoutCancelledException`
    - `11. leaving when status is upcoming but start time passed throws HangoutStartedException`
    - `12. host can cancel an upcoming hangout`
    - `13. non-host cannot cancel (NotHostException)`
    - `14. cannot cancel after start or when not upcoming (HangoutStartedException)`
    - `15. cannot cancel an already-cancelled hangout`
    - `16. host can end ongoing hangout or upcoming hangout once start time passed`
    - `17. non-host cannot end hangout and cannot end upcoming/completed/cancelled`
  - `hangout_validator_test.dart` (`11`):
    - `valid input returns no errors`
    - `empty or whitespace-only title fails`
    - `title over 60 characters fails after trimming`
    - `empty or whitespace-only place fails`
    - `place over 80 characters fails after trimming`
    - `max people must be between 2 and 50 inclusive`
    - `start time in the past or equal to now fails`
    - `start time more than 6 hours ahead fails`
    - `duration must be between 15 and 480 minutes inclusive`
    - `end-time picker rolls over midnight and rejects equal start/end over 480 min`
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
- **State (`9`)**
  - `hangouts_controller_test.dart` (`9`):
    - `join updates state optimistically before repository future completes`
    - `concurrency: last spot taken before join reaches server rolls back and refreshes full state`
    - `double tap: two rapid join calls trigger exactly one repository call`
    - `silent refresh while join is pending keeps optimistic version`
    - `older fetch response arriving after newer one is ignored`
    - `leave as creator throws locally without calling repository`
    - `tab providers group by stored status and sort correctly in all four tabs`
    - `cancel by host updates optimistically and moves to cancelled tab`
    - `end by host updates optimistically, moves to completed tab, and rolls back on error`
- **UI & Auth (`10`)**
  - `feed_screen_test.dart` (`6`):
    - `tap Join updates spots chip and button becomes Leave; full hangout button is disabled`
    - `concurrent join conflict shows SnackBar and updates card to Full`
    - `non-attendee tapping completed card sees SnackBar; attendee opens detail screen with attendee list`
    - `completed and ended render same Completed chip in Completed tab; cancelled shows only in Cancelled tab`
    - `host cancels upcoming hangout from detail screen after confirmation`
    - `host sees End hangout only on ongoing hangout and confirms early end`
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
It's for a student with a free gap in the next few hours who wants company without having to plan. They open the app with one question: "Is something happening soon that I can walk to, and is there room for me?" The feed answers only that: what, where, when and how many spots are left, soonest first, with one-tap Join. Creating should take about as long as saying it out loud: a title, a place, an "in 15 / 30 / 60 min" chip and a head count.

Left out on purpose:
- **Profiles, chat, photos.** These matter after people meet; they don't help the first hangout happen. Place and time are all the coordination needed.
- **Maps and location.** On one campus, "Canteen" or "Library, 2nd floor" is enough.
- **Notifications.** Useful later, but only once there are enough hangouts that a ping is a signal rather than noise.
- **Categories, filters, search.** With a 6-hour window the list is short; filters would solve a problem we don't have yet.
- **Edit/cancel and waitlists.** Real needs, but they come after we know people create and join at all.

### The number I'd watch in week one
**Fill rate: the share of hangouts that get at least one other person to join before they start.**

This is a two-sided product, and the creator side breaks first. Someone who posts "chai in 20" and gets nobody has a bad experience and probably won't post again. Fewer posts make an emptier feed, which means fewer joins. Fill rate shows whether that loop is closing.

If it's low, I'd break it down by time of day and campus area before building anything. The likely fix is density, not features: launch in one hostel or department and push peak times like lunch and evenings.

### The biggest risk, and one change to reduce it
**No-shows.** Joining costs one tap, so it's just as easy to join and not turn up. In small groups, one or two no-shows can leave the host sitting alone at the canteen, and the host is the person we most need to come back. No-shows also block real people: someone who would have come saw "Full" and moved on.

**Change: a "Still coming?" check 15 minutes before the start.** People who joined get a one-tap confirm. Anyone who hasn't confirmed by 5 minutes before the start loses their spot, and it reopens on the feed. This keeps "spots left" honest, gives late deciders a real chance, and tells the host who's actually coming. I'd measure it by asking hosts afterwards "how many showed up?" and comparing that with confirmed counts.

Safety is a close second. At launch I'd require a verified college email; the demo allows guests to make testing easy. That way everyone in a hangout is a known student from the same campus.

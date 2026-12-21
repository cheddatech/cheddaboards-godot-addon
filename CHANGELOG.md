# Changelog

All notable changes to the CheddaBoards Godot 4 SDK will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

This repo is the standalone home of the SDK from v2.2.5 onwards. History for v2.2.4 and earlier lives in the [cheddaboards-godot changelog](https://github.com/cheddatech/CheddaBoards-Godot/blob/main/docs/CHANGELOG.md), where the SDK previously shipped as part of the full template.

## [2.6.3] - 2026-12-21

One fix to account linking. Patch bump: no API changes.

### Fixed
- **Linking a guest to an existing account could rename that account to the guest's name.** A guest who picks a name before they exist on the server has it held locally until their first score lands. If they linked to an account that already existed before that happened, the held name was still waiting, and the next profile load sent it as a rename of the linked account. The held name is now dropped when the link is approved, so an existing account keeps its own name. A new account created by the link still takes the guest's name, as before. Most likely to be hit by a player who links before finishing their first run.

## [2.6.2] - 2026-12-02

Comments and docs only. No code changes besides the version number.

### Changed
- **Cloud saves are in early access, not a paid feature.** They are switched on per developer for now and are planned to open to all games, for players with a linked account. To get them for your games, email info@cheddaboards.com. 2.6.1's comments called them a Pro feature.

## [2.6.1] - 2026-12-02

Comments and docs only. No code changes besides the version number.

### Changed
- **Nothing to switch on per game.** Once a developer has cloud saves, they work for every game that developer owns, and a Cloud Saves tab in the developer dashboard shows each game's limits. 2.6.0's comments said to request them per game.
- **A board entry carries `displayName` only when the player has set a display name.** 2.6.0's comments said every entry carries it. `get_entry_name(entry)` already handles both cases, so leaderboard code doesn't change.

## [2.6.0] - 2026-12-01

Cloud saves, and display names for everyone. A linked player's game save is kept on CheddaBoards, so it follows them to every device, and every player can now set a display name in any language with nothing to turn on. Minor bump: new public API only, nothing existing changes. Cloud saves are in early access.

### Added
- **`save_cloud(slot, data, summary := "", public := false)`** and **`load_cloud(slot)`**, with the signals `cloud_saved(slot, meta)` and `cloud_loaded(slot, data, meta)`. `data` is a Dictionary, Array or String and comes back as the same type. It is sent as JSON and gzipped when that makes it smaller. An empty slot loads as `null`.
- **Linked accounts only.** Cloud saves need a Google or Apple sign-in; a guest's save already lives on their device. `cloud_saves_available()` says whether the current player can use them, and every call fails fast for guests with `cloud_save_failed` / `cloud_load_failed`.
- **Two devices never overwrite each other silently.** Each save carries the version this device last loaded or saved. If the cloud copy has moved on, `cloud_conflict(slot, local_meta, cloud_meta)` fires with both summaries so the game can ask "This device: Day 20. Cloud: Day 34. Keep which?", then call `resolve_cloud_conflict(slot, keep_local)`. Saves made while a conflict is unanswered are held, and "keep local" sends the newest one.
- **Call `save_cloud()` as often as you like.** The SDK sends one write at a time, waits out the game's minimum gap between writes, resends by itself if the server says "too soon", and only ever sends the newest data for a slot.
- **`list_cloud_saves()`** emits `cloud_saves_listed(saves, limits)`: each slot's version, summary, time and size (no save data), plus the game's limits. **`is_cloud_newer(slot)`** then tells a game at launch whether the cloud holds a save this device hasn't seen.
- **`delete_cloud_save(slot)`** (`cloud_save_deleted`), **`get_cloud_save_meta(slot)`**, **`get_cloud_limits()`**, **`has_cloud_conflict(slot)`**.
- **Public slots:** save with `public = true` and anyone can read that slot with **`load_public_save(nickname, slot)`** (`public_save_loaded`), signed in or not. For "visit another player" features. Only in games that allow public slots.
- **`get_shown_name()`** returns the signed-in player's display name if they have one and their nickname otherwise (`""` for an unnamed guest). Use it wherever a game shows "who am I".

### Changed
- **Display names are standard.** They used to need **International names** turned on per game in the dashboard; that switch is gone. Every player can set a display name, in any language, in every game. `set_display_name()`, `get_display_name()` and `get_entry_name(entry)` work as before.
- **`international_names` is always `true`.** It is kept so games that check it before showing a display-name box keep working unchanged, and `get_game_info()` is no longer needed first. Fonts are still yours to supply: see the 2.5.0 notes.
- **New players who never pick a name get a handle like `SwiftOtter42`** instead of `Player_1234`. This is a server change; existing names are untouched.

### Fixed
- `debug_status()` printed "v2.2.0" whatever the SDK version. It now prints the real one.

### Notes
- Cloud saves are in early access: switched on per developer for now (email info@cheddaboards.com). For a game without them every cloud call fails with "not enabled for this game".
- A cloud saves refusal ("not enabled for this game") never signs the player out. Only a dead session does.
- `logout()` forgets which cloud versions this device has seen, so the next account's saves are treated as new. A session that merely expires keeps them.
- JSON has one number type, so whole numbers in a loaded save arrive as floats, the same as any JSON save file in Godot.
- Smoke: `smoke/run-cloud.sh` (needs `CB_GAME_ID` and `CB_SESSION`, see `smoke/CloudSmoke.gd`).

## [2.5.0] - 2026-11-25

International display names. Players can show a name in their own language (日本語, 한국어, Кириллица, accented Latin and so on) next to their nickname. Minor bump: new public API only, nothing existing changes. Needs the CheddaBoards API from 25 Nov 2026 (canister v0.18.0, proxy v1.12.0), which is already live.

### Added
- **`set_display_name(name)` and `clear_display_name()`**, with the new signals `display_name_changed(display_name)` (empty means cleared) and `display_name_error(reason)`. The nickname is unchanged: still unique, ASCII, 3-16 characters, and the name every game can show. The display name is optional, one per account, doesn't have to be unique, and only works in games where the developer turned on **International names** in the dashboard. A name set before the player's first score is held by the API and applied with that first score.
- **The server normalises the name** (for example a full-width space becomes a normal one) and enforces the rules: 2-16 characters, one alphabet (Japanese, Chinese and Korean mixes are fine), no emoji. Show the value from `display_name_changed`, not the one you sent.
- **`get_display_name()`** returns the player's own display name, `""` if they have none or the game has International names off.
- **Board entries carry an optional `displayName`** in games with International names on. **`get_entry_name(entry)`** returns it when present and the nickname otherwise, so leaderboard rows can switch over with one call.
- **`get_game_info()` now emits `game_info_loaded(info)`** and sets **`international_names`**, so a game can show its display-name box only when the feature is on.

### Fonts
Godot's default font has no Japanese, Chinese or Korean glyphs, so those names render as boxes. Add a fallback font (for example Noto Sans CJK) to the theme's default font before turning International names on. See docs.cheddaboards.com for the steps.

### Tests
- The smoke test covers `get_entry_name()`, `game_info_loaded`, the refusal while International names is off, and, when it's on for the test game, the set / normalise / profile reload / mixed-alphabet refusal / clear round-trip.

## [2.4.0] - 2026-11-10

Setup is down to one line, `logout()` can hand the device to a brand-new guest, and a linked player is no longer shown as a guest after a restart. Minor bump: this release adds public API and changes one behaviour (listed under **Behaviour changes** below). Drop-in for existing games unless you relied on that.

### ⚠️ Behaviour changes
- **`login_anonymous()` is ignored while a linked session is active.** It used to flip the SDK to "guest" (`has_account()` false, `is_anonymous()` true) while every request still carried the linked account's session. Games that call `login_anonymous()` at startup therefore showed a restored linked player as a guest, with no way to log out, while their scores kept going to the account. The call is now logged and skipped, and `login_success` still fires with the linked nickname, so flows waiting on that signal carry on. To really switch to a guest, call `logout()` first.

### Added
- **The game ID is read from the API key.** Keys are `cb_<game-id>_<random>`, so `set_api_key()` alone is now enough; assigning `api_key` directly works too. `set_game_id()` is optional and still wins if you call it with a value, and a mismatch with the key is logged. `set_game_id("")` means "no override" and falls back to the key.
- **`logout(true)` starts a brand-new guest.** Pass `true` to also throw away the saved device ID, so the next `login_anonymous()` is a new anonymous player instead of the same device ID again. Useful on shared devices and for testing link and merge flows. The default is `false`, so plain `logout()` is unchanged.
- **`reset_device_id()`.** Deletes the saved device ID, resets per-player state and generates a new one. This is what `logout(true)` calls.

### Tests
- The smoke test (`smoke/`) now covers the 2.4.0 additions: game ID from the API key, `login_anonymous()` over a linked session, `logout(true)` and `reset_device_id()`. These checks are local and make no API calls. Added after the 2.4.0 tag; the SDK is unchanged.

## [2.3.2] - 2026-10-26

Setup Wizard fixes. The SDK itself is unchanged.

### Fixed
- **The Setup Wizard failed to load on Godot 4.3.** It used `ResourceLoader.get_cached_ref()`, which only exists from 4.4. Works on 4.3+ again.
- **Credentials written by the Setup Wizard could be lost.** If the target script (`Main.gd`, `MainMenu.gd`) was open in the script editor, the wizard wrote to disk but the open tab kept the old text, and pressing Play saved the tab back over the file. The wizard now updates the open tab as well as the file, and switches to it so you can see the block land. It no longer reloads the script, which could reset exported values on open scenes.
- **Re-running the wizard with the same key said "No startup script found".** It now says the script already has those credentials.
- **"Wrong path (uid://...), fixing..." on every run in Godot 4.4+.** Autoloads registered by UID were compared against a `res://` path, so the wizard "fixed" a correct autoload each time and asked for an editor restart. UIDs are now resolved before comparing.
- `VERSION` in `CheddaBoards.gd` (logged at startup) said 2.3.0; it now matches the release.
- Removed a deprecated `get_editor_interface()` call that printed a warning.

## [2.3.1]

### Fixed
- **Switching player with `set_player_id()` kept the previous player's state.** On a shared device (local roster, one ID per person) the existence flag, cached profile, name, pending rename and play session all carried over, so `change_nickname()` for a brand-new person was sent to the server for a player that didn't exist and the name was lost. `set_player_id()` now resets all per-player state when the ID changes; `logout()` resets the same set.
- **A per-player response still in flight when the player ID changed was applied to the new player.** Requests now carry a player generation; profile, rename, rank, session, submit and achievement responses (and queued requests) from a previous generation are dropped and logged `it was for the previous player`.

### Changed
- Switching person is now `set_player_id()` → `login_anonymous()` → `get_player_profile()`; calling `logout()` first is no longer required. See [Player names → Shared devices](https://docs.cheddaboards.com/concepts/player-names#shared-devices-several-players-one-install).

### Packaging
- Removed the unused `addons/cheddaboards/icon.png` (nothing referenced it) and the duplicate root `LICENSE`; the licence ships inside `addons/cheddaboards/` as before.

## v2.3.0 (2026-09-28)

Device code linking now survives a page reload, two helpers that never
worked are fixed, and failed achievement batches are no longer silent.
Minor bump: this release adds public API and changes two behaviours
(listed under **Behaviour changes** below). Drop-in for existing games
unless you relied on either of those.

### ⚠️ Behaviour changes
- **`login_with_device_code()` reuses a live code.** A second call while
  an unexpired code is pending re-emits `device_code_received` with the
  same code and keeps polling it, instead of minting a new one. This is
  what makes the reload fix below work, and it also stops a double-tap
  on "Sign In" from invalidating the code the player is already
  scanning. Pass `login_with_device_code(true)` to force a fresh code.
- **`get_weekly_leaderboard()` and `get_alltime_leaderboard()` hit real
  boards.** They requested scoreboard ids `weekly-scoreboard` and
  `all-time-new`, which no game has, so both have always returned an
  empty board with a "may not be configured" log line. They now request
  `weekly` and `all-time`, the ids the dashboard creates for every game.
  `get_daily_leaderboard()` / `get_monthly_leaderboard()` were already
  correct (`daily` / `monthly`, present only if you created them).
  If you were calling `get_scoreboard("weekly")` directly, nothing
  changes.

### Fixed
- **Device code linking survives a page reload.** On phones and
  home-screen web apps, tapping the link URL can reload the game when
  the player comes back, which wiped the pending code from memory. The
  login screen then called `login_with_device_code()` again, minted a
  fresh code, and the player looped forever: each approval landed on a
  code the SDK had already forgotten. The pending code (device_code,
  user_code, link URL, QR, expiry) is now saved to
  `user://cheddaboards_pending_link.cfg` when it arrives. On startup, if
  that file holds an unexpired code and there is no saved session,
  polling resumes on the **same** code, and a subsequent
  `login_with_device_code()` call re-emits it so the UI shows the code
  the player already approved. The file is cleared on approval, expiry,
  invalid-code, `cancel_device_code()` and `logout()`.
- **`get_game_stats()` works.** It requested `GET /game/stats`, a route
  the API doesn't have, and failed with `request_failed` on every call.
  The totals it was after (`totalPlayers`, `totalPlays`) are part of
  `GET /game`, so it now fetches that, identically to `get_game_info()`.
- **A failed `unlock_achievements_batch()` no longer hangs the caller.**
  A non-2xx response emitted nothing at all, so a game awaiting
  `achievements_loaded` waited forever. The SDK now parses and logs the
  server's error body and emits `request_failed("unlock_achievement_batch", msg)`
  followed by `achievements_loaded([])`, matching the non-batch failure
  path.

### Added
- `has_pending_device_code()` — true while an unexpired code is waiting
  for approval, whether requested this session or restored from disk.
  Unlike `is_device_code_pending()` it does not require polling to be
  active, so a login screen can skip straight to "waiting for approval"
  after a reload.
- `get_device_verification_url()` — link URL of the current code, so a
  popup can re-show a restored code without waiting for a new
  `device_code_received`.
- `get_device_code_seconds_remaining()` — real time left on the current
  code. A code restored after a reload has less than the original 300s,
  so countdown UIs should read this rather than assume five minutes.
- `ui/DeviceCodeLogin.tscn` — a drop-in sign-in popup (QR + code + link,
  countdown, mobile sizing) that already handles the edge cases: closing
  it is a soft dismiss, a code restored after a reload shows its real
  remaining time. Instantiate it, connect `signed_in`, call
  `start_sign_in()`. Previously only shipped in the template.

### Changed
- `logout()` now also cancels any in-flight device code, so a stale
  pending-link file can't outlive the account it belonged to.
- `cancel_device_code()` docs now say what it's for: an explicit
  "Cancel" / "use a different account" action, **not** closing the code
  popup. Closing the popup should just hide it and leave polling
  running; the player who dismisses the QR before their phone finishes
  still gets signed in. Otherwise they end up approved on the link page
  and still logged out in the game. The demo popup
  (`DeviceCodeLogin.gd` v1.4.0) and the template menu follow this.

### Verified against
Live API v1.8.0 with time validation **on**, via the new pre-tag smoke
test under `smoke/`, which runs every public SDK call against a test
game and asserts on signal contracts. It's what surfaced the two broken
helpers, the dead `/game/stats` route and the silent batch failure in
this release.

## v2.2.7 (2026-09-15)

Rename reliability plus two fixes and one repaired method on the
anonymous-player paths. No API changes — drop-in for existing games.

### Fixed
- **Renames no longer silently no-op.** `change_nickname()` gated the
  server rename on having a cached profile, so a rename fired while the
  cache was empty — right after a first submit, after a failed profile
  fetch, any time before one resolved — took a local-only branch:
  `nickname_changed` fired, nothing was sent, and the board kept the old
  name. The gate is now a backend-existence flag set by any successful
  submit or profile load. A name set before the player exists on the
  backend still applies instantly in the UI, rides the first submit, and
  is re-synced from the profile path if the server disagrees (capped
  retries). The same fix ships in the Unity SDK.
- **Rename responses without an echoed nickname are no longer dropped.**
  A 2xx `ok:true` rename whose body carried no `nickname` field
  previously did nothing at all — no signal, no error, no refresh. The
  SDK now falls back to the name it requested; an echoed name still wins
  when present, since the server may suffix on collision (`Name_1`).
- **`get_achievements()` works again.** It called
  `GET /players/{id}/achievements`, a route the API doesn't have — the
  server answered `"Unknown endpoint"` and `achievements_loaded` never
  fired with data. Achievements are only exposed on the profile, so the
  method now fetches the profile and surfaces
  `gameProfile.achievements` via `achievements_loaded`.
  `profile_loaded` does **not** fire for this call, so existing profile
  handlers aren't double-triggered — and reading achievements from
  `profile_loaded` directly still works exactly as before.
- **Submits no longer rename the player.** All three submit paths
  (`submit_score()`, `submit_score_with_achievements()`,
  `submit_score_to_board()`) always sent a nickname, filling in a
  generated `Player_XXXXXX` when `_nickname` was empty — so every
  submit by a returning anonymous player whose profile hadn't loaded
  yet silently overwrote their saved name with a fresh generated one.
  The `nickname` field is now omitted from the submit body unless the
  caller actually set one; the server keeps the existing profile name.
  The profile parser also no longer backfills a generated name into
  `_nickname` when a profile arrives unnamed — that read-path leak
  would have written a generated name back on the very next submit.
  Games that force-loaded the profile at startup to dodge this still
  work unchanged; the workaround is just no longer needed.
- **Batch achievement sync no longer reports "0 synced" on success.**
  The response parser read a `synced` count key the server doesn't
  send (the real key is `unlocked`) and accepted only one exact
  `results` shape, so a successful batch logged
  `Batch achievement sync complete: 0 synced` and
  `achievements_loaded` could fire empty — a false failure on a write
  that actually persisted. The reported count is now the number of ids
  actually parsed; the parser tolerates alternate array keys
  (`unlocked` / `syncedIds` / `achievements`), alternate id keys
  (`id` / `achievement`), plain id-string arrays, and non-bool success
  flags; and if an HTTP 2xx body still isn't recognised, the
  **requested** ids are reported as synced (raw body logged for
  diagnosis) — a 200 means the server stored them. Verified against
  live API v1.8.0: `data.results[]` of
  `{achievementId, success, message}`, where re-sends of
  already-unlocked ids also return `success: true`.

### Changed
- **One stable generated name instead of name churn.** With the submit
  fix above, the client never invents names. The server assigns a single
  `Player_NNNN` when the account is first created and keeps it until the
  player picks their own with `change_nickname()` — previously every
  early submit could overwrite the saved name with a fresh generated
  one. `get_nickname()` still returns `""` until a profile fetch or
  rename has told the SDK the name, so fetch the profile after the first
  submit if you want to display or highlight it; `"Guest"` fallbacks in
  existing UIs stay harmless.

## v2.2.6 (2026-09-04)

### ⚠️ Behavior change
- `get_leaderboard()` default limit is now **100** entries (was 1000),
  matching every other getter. Pass a limit explicitly if you need
  deeper results: `get_leaderboard("score", 1000)`. To find a specific
  player's position, use `get_player_rank()` instead of scanning the
  board.

### Fixed
- **Batch achievement signals**: the async batch path skipped response
  handling entirely, so batch unlocks synced server-side but
  `achievement_unlocked` / `achievements_loaded` never fired and
  internal sync counters were left dirty. Batches now go through a
  dedicated sender with a real completion handler — both signals fire
  with the confirmed ids.

### Changed
- **Read de-duplication**: an identical read request (same endpoint)
  that is already queued or in flight is dropped instead of being sent
  twice — the caller still gets its signal from the request already on
  the wire. Applies to idempotent reads only (leaderboards, ranks,
  profiles, scoreboards, archives, achievements); score submits and
  other writes are never de-duplicated.
  
## [2.2.5] - 2026-09-01

### Leaderboards, Direct from the Canister

Backwards-compatible release. Leaderboard reads now come straight from the CheddaBoards canister over the IC HTTP gateway instead of routing through the API proxy — noticeably faster board loads with no cold-start lag, and an automatic proxy fallback so nothing gets less reliable. Also hardens the SDK's internal request dispatch against a rare race. No breaking changes, no migration required.

### Added

**Direct Canister Reads (`CheddaBoards.gd`)**

- `get_scoreboard()` — and the `get_weekly_leaderboard()` / `get_daily_leaderboard()` / `get_alltime_leaderboard()` / `get_monthly_leaderboard()` helpers built on it — now fetches straight from the CheddaBoards canister (`fdvph-sqaaa-aaaap-qqc4a-cai.raw.icp0.io`), skipping the proxy hop entirely
- The response is byte-for-byte the same shape as the proxy's, so existing `scoreboard_loaded` handlers work unchanged — same JSON, same signals, same everything from your game code's point of view
- Direct reads are keyless and header-free: public board data only, no API key travels on this path, and web exports stay CORS-simple with no preflight
- Writes, ranks, archive readers (`get_scoreboard_archives()`, `get_last_archived_scoreboard()`, `get_last_week_scoreboard()`, and friends), and all authenticated calls stay on the proxy unchanged

**Automatic Proxy Fallback**

- If a direct read can't get through — a network that filters `raw.icp0.io`, a gateway hiccup, a non-JSON gateway error page — the SDK silently retries the identical request via the proxy
- After three consecutive direct failures, the SDK stops trying direct for the rest of the session, so affected players pay the detour cost at most three times and then behave exactly like v2.2.4
- One direct success resets the failure count
- A genuine `"Scoreboard not found"` from the canister is treated as the real answer, not retried — the canister is the source of truth

### Fixed

**Request Dispatch Race**

- Internal retries now route through the SDK's request queue instead of grabbing the `HTTPRequest` node directly, `_process_next_request()` guards against double-dispatch, and a busy node requeues the request for the next idle frame instead of dropping it with an error
- Fixes rare `HTTPRequest is processing a request` errors (and silently lost requests) when completions and queued requests landed in the same frame
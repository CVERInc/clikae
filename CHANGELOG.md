# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.47.1] — 2026-12-16

### Fixed

- **A codex tank's profile is read on a Mac whose `python3` is the system 3.9.** Reading `config.toml`
  needs python 3.11 or newer, and only `python3` was asked, so with Homebrew's `python3.13` installed
  beside it every codex burn reported `model undeclared, effort undeclared`. The reader now takes the
  first of `python3`, `python3.14` … `python3.11` that has a TOML parser.
- **The option readers know `claude --allow-account-switch`, `claude accept-program` and agy's
  `--resume` / `-r`.** The two agy options are aliases for `--conversation` and take its value; a
  session id given through them is recognized too.

## [0.47.0] — 2026-12-15

### Added

- **`clikae burn --memory-max <size>` [`--memory-high <size>`] puts the engine under a memory cap.** A cap
  put around `clikae burn` never reached the engine: burn hands it to tmux, so it ran in the tmux server's
  cgroup. With the option (or `CLIKAE_BURN_MEMORY_MAX` / `CLIKAE_BURN_MEMORY_HIGH`) each launch runs as
  `systemd-run --user --scope -p MemoryMax=… -p MemorySwapMax=0` in its own
  `clikae-burn-<run id>-l<n>-<nonce>.scope`, every reroute hop, retry and same-tank re-fire included, and
  `--json` and the status file carry `memory_max`, `memory_high` and `memory_unit`. The scope gets no swap:
  on a host with swap, a cap alone pages a runaway engine out instead of stopping it. When the engine exits,
  its scope is stopped: anything the engine left running in it is ended (SIGTERM, then SIGKILL after 10s),
  and burn names those processes, so an unattended lane leaves nothing behind. Only a scope this launch
  started is stopped: if the name is taken, systemd-run refuses the launch and the other unit is left
  alone. An engine the cap killed is reported as "ended by the memory cap (--memory-max …)", in the
  message and in `reason`, not as a real task failure. Processes the engine starts through tmux
  (`tmux new-session`, a nested `clikae burn`) run in the tmux server's cgroup, outside the cap; a nested
  burn is capped only through an inherited `CLIKAE_BURN_MEMORY_MAX`, in its own scope. Where the cap cannot
  apply — no `systemd-run`, no reachable user manager, no memory controller in its scopes, a scope that
  can still swap, an invalid size or one below 64M — the burn is refused before anything starts, and the
  refusal (message, `reason` and the `--json` object, which carries `memory_max` too) names the flag or the
  variable that set the value. Without the option nothing changes.

### Fixed

- **A Claude tank is labelled with the account it is signed in to now.** Claude Code keeps a
  `knownAccounts` list in `.claude.json`, and the label took the first `emailAddress` in the file, so
  a tank that had been moved to another account could show the account it used to be on. The same
  label decides which tanks share a usage limit, so those tanks were also grouped with the wrong
  siblings. The address is now read from inside `oauthAccount` only.
- **Eleven `grep -q` checks no longer read from a pipe.** Under `pipefail`, a `grep -q` that exits on
  its first match can leave the writer killed by SIGPIPE and turn a match into a failure. They now
  read a here-string or a process substitution, which also clears shellcheck's SC2337.
- **`clikae usage codex` distinguishes absent windows from unreadable ones**, including live
  app-server readings, and no longer guesses a window from its position when its duration is missing.
  Historical, per-model and agy group percentages now name the used unit too; older JSON names remain
  aliases for one release.
- **A one-off codex event that leaves out a window no longer erases it.** Each window comes from the
  newest of the last 16 rollout events that has it, so a plus plan keeps both readings, and
  `window_absent` / `weekly_absent` now mean no recent event showed that window (never on plus). A
  zero-length window is never chosen. A slot whose window is not the usual 300 or 10080 minutes
  states its length (`weekly_window_minutes: 43200` for a free plan's 30-day window).
- **`clikae burn` no longer reads an unreadable window as 0% used** when choosing a tank: such a
  tank ranks with the unread ones, or with the nearly empty ones when its readable window is at 90%
  or more.
- **`clikae cockpit --off` removes legacy guards regardless of their installation path**, including
  duplicates, and reports the number removed per tank. Moving or repairing the cockpit recognizes
  those guards too. A hook entry clikae did not write that may still run the guard (extra arguments, a
  wrapper, a relative path, or a matcher other than `Agent` that matches it) is kept and named, and
  `--off` exits 1 instead of saying `cockpit: off`. That includes an older unquoted copy whose path contains
  a space, even inside a group clikae marked: it is reported for you to remove. `clikae burn` warns when the
  calling session's tank differs from the recorded cockpit.

## [0.46.0] — 2026-11-19

### Added

- **`clikae burn` says which model and reasoning effort a task ran with, and lets you name them.** A burn
  is dispatched to a tank chosen for its quota, so the tank's profile decided both, and nothing in the
  output said what they were; "Effort: high" in a prompt changed nothing. Every burn now opens with
  `burn <engine>/<tank>: model <m> (<source>), effort <e> (<source>)` (a value that is `undeclared` or
  `unknown` is printed as that word alone), and `--json` and the status file carry `model`,
  `model_source`, `effort` and `effort_source`. A source is `flag`, `env`, `profile`, `undeclared`, or
  `unknown` when the argv after `--` or the tank's own config sets it in a way burn cannot read with
  certainty.
- **`burn --model <m>` and `--effort <e>`**, passed in each engine's own words: claude `--model` /
  `--effort`, codex `-m` / `-c model_reasoning_effort="<e>"`, agy `--model` / `--effort`. An engine that
  cannot honour one fails before anything starts. Named again in the arguments after `--`, in any
  spelling that engine accepts (for agy, `-model` / `-effort` too), the burn is refused as given twice.
- **`burn --to-model <m>`** names the model for a `--to` on another engine. A model name belongs to one
  engine, so `--model` never crosses that hop: `--model` with a cross-engine `--to` and no `--to-model`
  is refused before anything starts. `--effort` crosses only if the other engine accepts that level.
- **`burn --require-declared`** refuses to start, or to reroute onto a tank, when the model or the effort
  is undeclared or unknown.
- A Codex tank's `config.toml` is read with a TOML parser (`python3` 3.11 or newer). Without one the
  profile reads as `undeclared` and the burn says why; nothing else in clikae needs python.
- **A Codex tank that selects a profile is read in the layer the option documents.** With a root
  `profile = "<name>"` key in `config.toml`, or `-p` / `--profile` in the arguments after `--`, burn reads
  `<name>.config.toml` on top of `config.toml`, and reports a value only when no other selected layer
  (`[profiles.<name>]`, the key's own file) sets it to something else. Otherwise the value is `unknown`,
  the burn says why, and `--require-declared` refuses. A selected profile that exists nowhere is
  `unknown` too. `--model` and `--effort` still win and are reported as `flag`.
- For a Claude tank, a top-level `effortLevel` alone is reported as `undeclared`: Claude Code applies that
  key in a tank's own settings only to older models. The burn says so, and `--effort` pins it.
- **The Claude and agy arguments after `--` are read with each engine's own option syntax.** Text after
  the option terminator is not a flag (`burn claude w -- -p -- '--model=not-a-flag'` does not report
  `not-a-flag`), and neither is the value of another option (`--system-prompt --model x`; for agy,
  `-p --model=x`). Both readers stop at `--`, know which options take the next argument, and read the
  spellings the engine's `--help` lists: claude `--model` / `--effort` with a separate value or `=`,
  clustered short options letter by letter; agy the same two with one dash or two. A model or effort
  that cannot be read with certainty is `unknown`: one given twice with different values, an effort
  that is not a listed level, one after a claude subcommand, or one whose reading depends on an option
  the reader does not have. Such an option may be a flag or take a value: the arguments are read each
  way, and a model or effort is reported only when every reading gives the same one — never the
  profile's value in its place. The claude reader has every option the installed claude declares, the
  ones its `--help` omits (`--max-turns`, …) included, and applies claude's own rules: a value option
  takes the next argument even when that is `--`, an optional value is never an argument that starts
  with `-` (so `--debug -- --model` is a prompt), and a subcommand name that is an option's value
  (`--add-dir lib mcp`, `-r mcp`) is not a subcommand. agy's `-m`, which agy does not define, reads as
  `unknown`, not as the model. Not read: a model or effort inside claude's `--settings`; the burn
  reports the profile's value there.

### Changed

- **A `burn` with a cross-engine `--to` and a model or an effort in the arguments after `--` is refused
  before anything starts.** Those arguments reach both engines unchanged, so the other engine was handed
  a model or level it may not have. Name the destination's model with `--to-model`, and the effort with
  `--effort`, the form that crosses.

## [0.45.3] — 2026-11-05

### Fixed

- The PATH warning from 0.45.2 now names the command to look for: `agy`, not `antigravity`.
- **Warm `/compact` no longer judges the wrong conversation.** `/background` moves a Claude session to a new
  id, and the watcher kept measuring the old transcript while typing into the new one. One session got 18
  sends in a day, some of them just after a turn ended, and one compacted a summary that was already small.
  The watcher, `wake`, the status row and the board now follow the continuation, and it holds until the new
  transcript exists.
- **A continued session is listed once.** The board drops the older transcript. `clikae resume` keeps it,
  marked `[continued]`, and its file stays on disk.
- The board no longer cuts a tank name longer than seven columns at its end, where `shishamo` read as `shisha…`. The name column now fits the longest name on the board, and a name too long even for that loses its middle instead.

## [0.45.2] — 2026-11-04

### Fixed

- **A missing engine CLI no longer looks like a lapsed token.** Where the engine isn't on PATH (cron, a
  non-login ssh), the refresh before a usage reading could not run, and every tank read `needs-refresh`
  with nothing to say why. `clikae usage` and `tanks --available` now warn on stderr that the CLI is not on
  this PATH. The reason and the JSON are unchanged.

### Changed

- Help text and docs no longer mention a GUI. There isn't one.

## [0.45.1] — 2026-11-03

### Fixed

- **agy is judged on the model it will really run.** With no `--model`, the headline quota was always
  Gemini, even on a tank that runs Argon. It now follows the model the tank's last session selected,
  read from agy's log, and `headline_from` says where the choice came from.
- **`tanks --available` no longer offers an agy tank stuck at its first-run screen.** It is listed
  with reason `setup` until the terms are accepted.
- **A session that ends at once no longer warns about touch-scroll.** The server could go between
  the check and the binding, which printed a false warning and could fail a `burn` test at random.

## [0.45.0] — 2026-11-03

### Removed

- **Simplified Chinese, German, French, and Brazilian Portuguese.** The interface now ships in
  English, Traditional Chinese, Japanese, Korean, and Spanish. A saved or detected setting for
  any other language falls back to English.
- **`clikae conduct`, `demo`, `info`, and `migrate`.** Usage records on the maintainer's
  machines showed no use of the first three and almost none of `migrate`. For one prompt on
  several tanks, run one `burn` per tank. For a health check, use `clikae doctor`.
- **`clikae app` moved out of clikae** to the standalone `contrib/make-launcher.sh`. It is not
  installed by Homebrew; `clikae app` prints where to get it. Launchers you already made keep
  working. New tank launchers run `clikae <engine> <tank>` instead of the engine directly.

### Fixed

- **A `burn` test no longer fails at random.** The process-group probe stopped its child with TERM,
  and a child that had not started `sleep` yet could run the test's traps. It now uses KILL. `burn`
  itself runs the probe in a subshell without those traps, so real runs were not affected.
- **agy shows every quota window its plan has.** clikae now asks as the installed agy version,
  which is what makes the server answer with Gemini's 5h and weekly windows and Argon's weekly.
  Argon is its own group, so `tanks --available agy --group argon` can tell a tank with Argon left
  from one without. A window clikae does not recognize is listed but never counted as 5h or 7d, and
  no window is inferred from its reset time any more.
- **`clikae resume` and the board work on Ubuntu 26.04.** Its `stat` comes from uutils and does not
  call itself GNU, so clikae read files with the BSD flags and took file system details for session
  data. clikae now goes by whether `stat --version` answers at all.

## [0.44.0] — 2026-11-02

### Removed

- **The menu bar app skeleton (`gui/`) and the plan for a GUI.** It never shipped, and
  clikae stays a terminal tool. `clikae app --board`, the local launcher, is unchanged.

### Added

- **A size ruler in CI.** A pull request that grows a file already over 1500 lines
  gets a warning naming the file and the growth. It never fails the build.
- **`clikae tanks --available agy` shows Gemini and Claude/GPT separately.** The two
  quotas are independent, so one line names who can take each. `--group gemini` or
  `--group claude` prints names for one, and JSON carries each group's verdict.
- `clikae usage --json` states its unit and its gaps: `window_used_pct` and
  `weekly_used_pct` (`window_pct` and `weekly_pct` stay as older names),
  `window_absent` or `weekly_absent` when a plan has no such window, and
  `stale:true` on a reading over 6 hours old.
- `clikae usage --json` states its unit and its gaps: `window_used_pct` and
  `weekly_used_pct` (`window_pct` and `weekly_pct` stay as older names),
  `window_absent` or `weekly_absent` when a plan has no such window, and
  `stale:true` on a reading over 6 hours old.

### Changed

- **The board opens at once with what it last showed**, then updates in place when
  the scan behind it finishes. Opening used to wait for that scan. The saved board
  is per directory and private, and one over a day old is not used. A piped or
  redirected board still reads current data.
- **`--available` trusts less.** A model share above the weekly number now gates the
  tank, and a reading over six hours old is skipped with the reason `stale`.
- **Moving the cursor on the board no longer recomposes the frame.** Rows are
  cached and only the two that change are redrawn. Rows rebuild after any other
  key, and every 60 seconds while idle.
- **Reading usage never spends quota** (#195). `clikae usage` used to send a
  prompt to any tank whose access token had lapsed. It now refreshes with `claude
  auth status`, which runs no model, and only `--wake` sends a prompt. The board
  does the same on open, so idle tanks show real numbers.
- **Reading usage never spends quota** (#195). `clikae usage` used to send a
  prompt to any tank whose access token had lapsed. It now refreshes with `claude
  auth status`, which runs no model, and only `--wake` sends a prompt. The board
  does the same on open, so idle tanks show real numbers.
- **The board shows fuel left, as a bar**: `5h ███████░ 97%  7d ███████░ 89%`.
  Vendors disagree on used versus left, so one unit is shown everywhere a person
  reads a number: the board, the tmux row (no bar), and the `clikae usage` summary.
  `--json` still reports percent used, in `window_used_pct` and `weekly_used_pct`.
- **Moving the cursor on the board no longer recomposes the frame.** Rows are
  cached and only the two that change are redrawn. Rows rebuild after any other
  key, and every 60 seconds while idle.
- **Reading usage never spends quota** (#195). `clikae usage` used to send a
  prompt to any tank whose access token had lapsed. It now refreshes with `claude
  auth status`, which runs no model, and only `--wake` sends a prompt. The board
  does the same on open, so idle tanks show real numbers.
- **Reading usage never spends quota** (#195). `clikae usage` used to send a
  prompt to any tank whose access token had lapsed. It now refreshes with `claude
  auth status`, which runs no model, and only `--wake` sends a prompt. The board
  does the same on open, so idle tanks show real numbers.

### Fixed

- **The tmux row shows a tank's last reading when it has no current one**, with its
  age, as the board already did. It used to show `·` for a number the board could see.
- **agy shows its Gemini quota again.** agy's quota summary stopped naming the Gemini
  group, so a tank read as Claude/GPT only. clikae now builds that group from agy's
  per-model quota when the summary leaves it out.
- **An idle agy tank gets a number without spending anything.** A lapsed token is
  renewed through `agy models`, which runs no model, then measured. A login that
  really died stays `needs-refresh`.
- **Shared memory, `--ephemeral`, and session lookups work from a symlinked
  directory** (#194). clikae built the project path from the logical `$PWD` while
  Claude Code uses the resolved one, so a run from such a directory logged that
  memory was linked but never saw it. The log line now names the path it linked.
- **`burn agy` no longer reports a failed run as DONE** (#192). Its exit code was
  discarded, so a lapsed login's error text was saved as the artifact. A non-zero
  exit is now a failure, and a login failure names the tank to log in to. The
  claim that no OAuth is needed when switching tanks is gone from the burn log,
  because it can be false.
- **A plan with no 5-hour window reads correctly** (#195, #198). Claude tanks
  without one reported `unparseable`, and codex tanks had their 7-day number
  filed as the 5-hour one. Each window is now classified by its own length, and
  every reader accepts a tank with one window: usage, burn's ordering, and the
  tmux row.
- **A codex tank no longer reads as dry after it has recovered** (#196). Only
  `agent_message` counted as success and `codex exec` never writes it, so any
  limit marker from the last 7 days outlived every later run. A `task_complete`
  with no error now counts too.
- **Leaving a session no longer announces a limit it did not hit** (#196). The
  carry-on prompt now needs a limit newer than the session that just ended. For
  codex, a tank that reads dry is checked live on exit (no model runs), so a
  quota restored by a reset credit stops reading as dry.
- **A plan with no 5-hour window reads correctly** (#195, #198). Claude tanks
  without one reported `unparseable`, and codex tanks had their 7-day number
  filed as the 5-hour one. Each window is now classified by its own length, and
  every reader accepts a tank with one window: usage, burn's ordering, and the
  tmux row.
- **A codex tank no longer reads as dry after it has recovered** (#196). Only
  `agent_message` counted as success and `codex exec` never writes it, so any
  limit marker from the last 7 days outlived every later run. A `task_complete`
  with no error now counts too.
- **Leaving a session no longer announces a limit it did not hit** (#196). The
  carry-on prompt now needs a limit newer than the session that just ended. For
  codex, a tank that reads dry is checked live on exit (no model runs), so a
  quota restored by a reset credit stops reading as dry.

## [0.43.0] — 2026-10-21

### Added

- `clikae tanks --available`: list tanks that can take work, ordered by remaining
  quota per hour until reset. Supports an engine filter, cockpit inclusion, and
  JSON with scores and skip reasons; reads the current inventory and usage.

### Changed

- **`scripts/signet-lint.sh` no longer carries a local exception for the `❯`
  cursor** (#158). The pinned signet ref moves to `8849770` (signet main,
  2026-10-14), which includes CVERInc/signet#3: the cursor is a role in
  signet's own table and its linter whitelists U+276F, so the wrapper's
  strip-then-rescan block and the "cursor exception: N known ❯ line(s)" tally
  on the clean line are gone. Every emoji the linter reports now stands. The
  local clock-glyph scan (U+231A–231B, U+23E9–23FA) and `--self-test` are
  untouched.

### Fixed

- **`clikae usage codex --wake` refreshes a tank outside a git work tree** (#186).
  Its one-prompt burn uses a temporary directory and now passes codex's
  `--skip-git-repo-check` through the existing burn option before re-reading usage;
  this also covers the #177 codex auto-wake path (`usage_read` → `usage_wake_burn`).
- **A `--no-reroute` burn that runs dry is paused, not silently stopped**
  (#178). The quota window closing is a normal outcome of a pinned burn. By
  default the burn waits the reset out in place and re-fires the same tank
  (`--wait-for-reset <dur>` sets the window, `0` never retries,
  `$CLIKAE_BURN_DRY_PAUSE_WAIT` sets the 6h default). Whether it will retry
  is decided before anything terminal is written; while it sleeps the
  status file says the non-terminal `waiting-reset`, so the tank stays busy
  to other burns and `--queue`, and `clikae wait` keeps waiting for the real
  outcome. A burn that will not retry writes the terminal `state:
  dry-paused` (with `reset` / `reset_at`), on which `clikae wait` returns at
  once with rc 2. A reset already in the past gets one re-fire, never a
  spin. Either way a one-line pause note is left at the artifact path when
  nothing is there (so a waiter that only polls for the report wakes up and
  reads why) — created exclusively, and removed before a re-fire only if it
  is still exactly as written.
- **`clikae watch github` can no longer be alive but not working** (#166).
  Every poll rewrites `state/watch-github/<org>.heartbeat.json`
  (`last_poll_at`, `last_ok_at`, `consecutive_failures`, last error) as a
  display cache; `clikae watch github --status` prints the same fields
  counted from the per-failure records at read time, so a cache left stale
  by overlapping polls never changes what is reported or decided; three
  failed polls in a row (`$CLIKAE_WATCH_GITHUB_STALL_POLLS`; a poll that
  cannot get the org's poll lock counts as failed, and overlapping failures
  are each recorded in a file of their own, so none is lost) write ONE
  `state: fail` run per streak, in a run directory of its own even when an event
  lands in the same second, that `clikae wait --latest watch-github-<org>` returns
  on (a same-second tie now goes to the run written last, never the one
  listed first) and say so loudly; a failed poll re-checks `gh auth status` and a
  login that is gone exits 1 instead of spinning. Comment/review/mention
  events now carry `login` and `body` (first 200 bytes, cut on a UTF-8 boundary) —
  from the timeline event itself, or from the issue's own comments since
  the cursor when the timeline page has no actor at all (the shape that
  produced an hour of `by unknown` on 2026-09-29).
- **The wake watcher reloads itself after an upgrade and is never the window
  a human lands on** (#168). Once a tick it checks whether its own binary
  carries a different version or is gone (brew removed the Cellar) and
  re-execs the installed `clikae` — only once that replacement resolves and
  reads coherently (a wrapper whose target is not installed yet keeps the
  running watcher, which says why); creating the watcher window ends by
  selecting the engine window; the status line says `ctrl-b 0 returns to
  claude`.

- **The cockpit's tmux socket no longer lives in `/tmp`** (#176). A `/tmp`
  sweep that removed `/tmp/tmux-<uid>` left a two-day-old cockpit running but
  invisible: the board listed nothing, attach found nothing, a resume of the
  same transcript started a second engine, and `burn` died with "error
  creating /tmp/tmux-<uid>/default". The socket now defaults to
  `~/.clikae/state/tmux` (an explicit `TMUX_TMPDIR` or an inherited `$TMUX`
  still wins). A cockpit started by an older clikae stays on the `/tmp`
  socket until it is restarted — a tmux session cannot move between servers —
  and until then the board lists it, `clikae <tank>` attaches to it instead
  of spawning a twin, and per-session reads reach it — whichever of the two
  servers you type the command on: inside an old cockpit the board still
  lists the new server's sessions, and when the cockpit you asked for is on
  the other server your terminal is handed over to it (tmux cannot
  `switch-client` across servers). A server whose socket file was deleted is
  recovered before the board lists and before a launch decides, so a direct
  `clikae <engine> <tank>` lands in it instead of starting a second engine:
  clikae records each server's pid and start time at spawn and asks it
  (SIGUSR1) to re-create its socket — only after checking that the pid is
  still that same tmux server of yours. **To migrate a running cockpit:** quit the engine and start it
  again with the same `clikae <engine> <tank>`; the new session is born on
  the new socket. (DESIGN-tmux Rule 13.)
- **`clikae usage` refreshes a lapsed access token before it measures, and
  the word `expired` is retired** (#177, #179). An idle Claude tank whose
  access token had passed its expiry — with a perfectly good refresh token
  beside it — read `source:"expired"`, a terminal-sounding word that made a
  fleet dispatcher reroute six lanes off a tank that needed eleven seconds of
  refresh. `usage_read` now runs the same one-prompt burn `--wake` does and
  prints the vendor's numbers. Two words replace the one: `needs-refresh` (a
  reader that may not spend — the board, a live session's wake window, burn's
  ranking, `clikae watch` — or the refresh burn was refused by its own gates;
  a session clears it) and `relogin-required` (the refresh ran and the vendor
  still refused; a person signs in again). `CLIKAE_USAGE_AUTO_WAKE=0` is the
  opt-out. The board note, the tmux status row (`refresh` / `relogin`), the
  `?` page and the static board's footer say which; a cache written by an
  older version with `source:"expired"` is re-read, never served.
- **A stale reading looks stale** (#174). Every reading carries `age_sec`;
  the summary line prints the age past an hour (`claude 92 3h ago`), a
  last-known number prints its own age, and an axis whose `resets_at` is
  already behind now carries `window_reset_passed` / `weekly_reset_passed:
  true` and prints `reset` instead of the percentage it had before the reset.
- **A reroute's failure names the tank that failed** (#174). The engine's own
  lines under a `[ FAIL ]` line are headed `codex/B said (rerouted from
  codex/A):` — "OAuth session expired" no longer reads as A's login.
- **A refused Keychain read is `keychain-denied`, not `no-credentials`**
  (#179). A tmux-hosted wake window on a Mac cannot read the tank's Keychain
  item (no ACL, interaction not allowed); the claude adapter used to report
  that as "no login" and overwrite the last good numbers every five minutes,
  which is why the Mac board went grey. The read's own exit status now tells
  "refused" from "not found" (44), and a refused read serves the last reading
  with its age and leaves the cache untouched.
- **`5h` / `7d` are the quota labels everywhere a person reads them** —
  the board, the tmux row, codex's status note, `clikae usage`'s summary —
  defined once (`USAGE_LABEL_WINDOW` / `USAGE_LABEL_WEEKLY`). The JSON keys
  `window_pct` / `weekly_pct` are unchanged.
- **Waking a limited session reads that session, not the whole tank (#162).**
  The watcher's "is it parked?", the waiter's "did the vendor already
  continue it?" and the post-nudge "did it land?" now read the parked
  session's own transcript (the id clikae stamps at launch). A background
  subagent's reply, or another session on the same tank, no longer makes the
  watcher miss the limit or the waiter skip the nudge. With no stamped id the
  read is the whole tank, as before. The pane counts as moved to a newer
  conversation (`/clear`, `/resume`) only when a process in that pane holds
  its transcript open, and a conversation it moved on to that is not parked
  is never nudged. A newer conversation that nothing ties to the pane, such
  as a bare `claude` in another terminal, never makes the waiter skip: the
  read is the whole tank, only the launch-stamped conversation can count as
  "continued by itself", and the trace says the pane was treated as possibly
  parked.
- **The watcher's own usage refresh no longer hides a parked session (#163).**
  A post-reset usage reading still clears the tank on the board, but on the
  watcher's path it no longer answers "this conversation moved", so the
  hand-over at `reset passed · unverified` is seen.
- **The wake trace records what kind of screen it typed into, and a menu is
  closed first (#163).** Before the nudge the trace gets the screen's class
  (`prompt`, `menu(3 options, cursor on 1)`, `limit-text`, `unknown`) and a
  short hash, never the text on it, and the trace is private (0600 in a
  0700 directory). The screen counts as a menu only when the options are the
  last thing on it, with nothing below but blank rows, its box and the
  `Enter to confirm · Esc to cancel` footer. A numbered list above the prompt
  is not a menu. A menu gets Escape before typing; if it stays open, nothing
  is typed (Enter would pick an option) and the waiter gives up visibly.
  Options with anything else below them, such as a limit banner and its
  countdown, and a picker with only its selected row visible, get neither
  Escape nor the nudge: Escape can cancel the automatic limit wait.

## [0.42.0] — 2026-10-15

### Fixed

- **A per-model limit no longer reads as the whole tank over quota.** Claude's
  "You've reached your Fable limit" (`apiError: model_requires_usage_credits`,
  no reset phrase) was counted as the tank running dry, although every other
  model on the account still worked. The tank now stays usable — carry-onward
  (`next_tank`) no longer skips it — and the board row says which model is
  spent: `Fable dry · window 0% · weekly 79%`. `limit_tank_model_dry` exposes
  the model on its own. Other synthetic API errors (overloaded 529, a dropped
  connection) no longer count as a limit at all.
- **A codex limit no longer stays red past its own reset.** A usage limit
  with no reset phrase is believed for one 5h window from when it was seen,
  then reads `reset passed · unverified`, computed against now on every
  render — it heals with nobody touching the tank.
- **"Your workspace is out of credits" is its own state.** codex reports it
  with the same `usage_limit_exceeded` marker as plan quota; the board now
  labels it "workspace out of credits" (localised) instead of "over quota".
- Readings cached by the previous parser (`state/readings`, the board's
  generations) are re-read once instead of serving the old verdict.

## [0.41.0] — 2026-10-11

### Changed

- **The board's Tanks section speaks one language.** Every tank's fuel note
  now reads `window N% · weekly N% [· Model N%] [· age] [· state]` — spent,
  whole percents, for claude, codex and agy alike. codex rows no longer say
  `5h 100% left · weekly 12% left (…)` (that dialect stays on `clikae usage`
  and `burn --json`, where one engine speaks at a time); the weekly-BETA
  sentence reads `weekly 85%`; `99.0%` reads `99%`. The expired remedy
  (`clikae usage --wake <tank>`) left the row: the static board prints it as a
  footer line per expired tank; the interactive board does not print it, since
  Enter on the row is the fix there (a session renews the token) — the `?`
  page names `--wake` as the headless path. The
  note's colour follows the dot's band one step quieter (red / plain yellow /
  dim) instead of bold yellow on every row.
- **The interactive board shows a tank's account only on the cursor row**, on a
  detail line under the name (the shape Live and Resume rows already use), so
  the section is no longer a column of email addresses. Detail lines on the
  wide interactive board (tank, Live, Resume) now start at the name column,
  not two columns right of it. The static (piped,
  GUI) board keeps its account column. `docs/DESIGN-board-fuel-dots.md` has
  the reasoning.

## [0.40.0] — 2026-10-08

### Fixed

- **A dry tank is never carried onto an account tool.** The board's "carry
  onward" could pick a tool CLI (gh, npm, …) as the next tank — `next_tank`
  skipped agy, solo and dry tanks but not tool CLIs, while the board's tank
  list had its own filter — so `clikae handoff … --to gh/work` opened a window
  showing only FAIL. Both now share one rule (`engine_is_session_engine`);
  `clikae handoff --to` and `clikae relay` refuse a tool CLI up front with one
  line naming the AI engines to pick from, and the dry menu says so when no AI
  tank has fuel instead of picking something.
- **A session carried to another tank now lives in tmux like any other.**
  `clikae relay` / `clikae to`, and the board's "carry onward" for a dry tank
  (which runs relay), copied the transcript and then started the engine
  directly — no `clikae-<engine>-<tank>-*` tmux session, no scrollback capture,
  no wake watcher — so over SSH the session died with the connection
  (clikae-lab#1). Relay now launches the carried session exactly as
  `clikae <engine> <tank> -- --resume <id>` does. tmux is still optional:
  without it (or without a terminal), the engine runs in the foreground as
  before.
- **`clikae handoff --to <engine>/<tank>` launches through the same launcher.**
  The board's cross-engine "carry onward" started the target engine directly,
  outside tmux, like relay did. It now goes through `clikae <engine> <tank>`.
- **A tmux session no longer starts empty when its arguments contain non-ASCII
  text.** The quoting that hands the command to tmux used `sed`, which macOS's
  sed rejects ("illegal byte sequence") on the bytes `%q` leaves behind, so the
  pane ran `bash -c ''`. The quoting is now pure bash.
- **The board's fuel light shows up again on idle tanks.** A tank whose token
  had expired, or whose cache nobody refreshed, drew the no-reading `·` even
  with a vendor number on record. It now draws that number's band (●/◐/○)
  dimmed, beside its age; a recorded number stays usable for 14 days (was 7).
  Opening the board fires one background refresh per tank whose cache is
  older than `CLIKAE_USAGE_TTL` (a plain usage read; it never spends model
  quota), with an in-flight marker so re-opening does not stack them, and
  repaints for a minute so the new readings land. An expired token keeps its
  dim last-good light, and the note names the step: `clikae usage --wake <tank>`. An agy tank with
  no token file now says "no quota reading on this backend".

## [0.39.0] — 2026-10-02

### Added

- **The update prompt can upgrade a git checkout.** A clone of this repository
  (a Linux host with no brew, checked out at a release tag and reached through
  a `~/.local/bin` symlink) used to be `unknown`, so the board could only show
  the release page and the person had to leave clikae to update. It is now
  `git`: option 1 fetches tags and checks out the offered release's tag.

### Fixed

- **The home board no longer lists codex subagent threads (#153 on codex).**
  The terminal UI's multi-agent feature writes each thread it spawns as a
  rollout of its own, in the same store and the same directory as the session
  that spawned it — and with that session's `originator`, so the board read
  them as conversations a person had opened and filled the Continue list with
  the parent's briefs. What says otherwise is the rollout's own
  `thread_source` (`subagent`) and its `source`, an object keyed `subagent`
  rather than a string; either one is enough, and both are read before
  `originator`. Measured on a real tank: 8 of 8 subagent threads carried both,
  and the one session a person opened is the one row left.

## [0.38.0] — 2026-10-01

### Added

- **`clikae usage agy` reads a number (#151).** A tank whose saved access
  token is still live (Linux file backend) is measured through agy's own
  `v1internal:retrieveUserQuotaSummary`: `window_pct`/`weekly_pct`/resets in
  the same shape as the claude rows, `source:"quota-api"`, each quota bucket
  sorted into window or weekly by its own `window` name (`5h`/`weekly`). agy's
  Gemini and Claude/GPT groups are separate quotas: each has its own numbers
  under `groups`, and the top-level ones are `headline_group`'s (the model a
  burn passes agy, else Gemini). The text form prints both groups. The calls identify as agy (`User-Agent: antigravity`,
  `ideType: ANTIGRAVITY`); anything else is refused by the endpoint. Same TTL as claude. No live token, or any refusal, keeps today's
  `no-signal` row; the token never leaves the call.

### Fixed

- **Warm `/compact` no longer compacts a summary again.** A compaction writes
  no assistant turn, so the transcript's last `usage` stayed the pre-compact
  one and an idle cockpit was compacted again every 50 minutes (three sends an
  hour apart, all traced `context=757329`; the second took 5,008 tokens in and
  left 10,773). The context is now read only from turns after the last compact
  boundary; with none yet, the watcher holds.
- **`clikae burn --artifact <a directory>` no longer exits silently.** Sizing
  the artifact for the status file ran `wc -c` on the directory, and under
  `set -e` that ended the burn with exit 1 and nothing on screen. A non-file
  now sizes as unknown (`?` in the summary, `null` in `--json`). Found because
  two tests named the real `/tmp/x`, which was a directory on one machine;
  they use the test's own temp dir now.
- **wake checks that its nudge landed, and retries a refused one (#161).**
  A successful `send-keys` used to be the whole verdict, so a "go" Claude
  refused was logged `typed` and the waiter stopped. After typing it now
  watches the tank's transcript for up to `WAKE_VERIFY_SECONDS` (180 s): a
  new real turn is traced `confirmed`; a fresh limit line is `refused` and
  retried after the backoff, from the same `WAKE_RETRY_MAX` budget; neither
  is `no-effect`, logged and not retried, so wake never types a second "go"
  without evidence. A tank with no transcript to read is traced `unverified`.
  The check reads the whole tank's recent transcripts for now; #162 narrows
  it to the parked session.
- **An agy weekly wall is no longer recorded as a few-hour one (#151).** agy's
  429 sentence names one of two resets: a 2-5 h rolling window or a ~143 h
  weekly bucket. The dry check kept only the last "Resets in", so a window
  line after a weekly one made the tank look usable again in hours. Each
  phrase is now classified by its own length (more than 24 h is weekly), the
  last of each bucket is kept, and the weekly one is the reset that counts.

## [0.37.0] — 2026-09-27

### Changed

- **Below 60 columns the home board is the same board, laid out by
  subtraction (#155).** Measured at 46 columns (a phone held upright): every
  tank row carried its account email and wrapped, a dry tank's status repeated
  its timezone and landed at column 0 behind an orphaned `…`, the footer cut
  its own key hint (`Press [R] to see all…`) and the keybar split `[ ]` from
  `reorder`. Under 60 columns the board keeps the same sections, order,
  cursor and keys, and only drops or re-aligns: the email is hidden on tank
  rows; reset times read relative (`⟳6h`, `⟳3d`) and a status is one line cut
  at its end, beside the row when it fits and under the name column when it
  does not; the board uses one 2-column indent and every continuation line
  sits under the name column; key hints (the keybar, the resume footer, the
  static board's over-quota line) wrap whole and are never cut; resume titles
  take the full remaining width. At 60 columns and up the board is
  byte-identical to before, pinned by a 100-column golden rendered on a real
  tmux pane (`tests/bats/home-narrow.bats`).

## [0.36.0] — 2026-09-27

### Fixed

- **The home board no longer lists agy subagent conversations, and no title
  can flood it (#153).** A tank whose agent spawns subagents filled the
  Continue list with them, each titled with the parent's entire injected brief;
  on one machine the list's payload reached 1.2 MB and the board looked hung,
  and the conversation the human actually opened was pushed off it. The board
  now lists only sessions a person opened, decided by what each engine records
  about a session rather than its text: agy's conversation metadata (a parent
  conversation id, or an agent configuration — built-in agents included), claude's
  `entrypoint` (`sdk-cli` is headless), codex's `originator` (`codex_exec` is
  headless). agy's database is read from a private copy of the `.db` and its
  `-wal`, never opened in place. A session whose kind cannot be read stays on
  the board with a shorter title, and every title is now one line of bounded
  width before it is drawn. `clikae burn` on agy also records its own
  conversation when the agent spawned subagents during the run; before, the
  extra conversations made the run unattributable and nothing was recorded.

### Changed

- **The agy harness judges actions, not words (#152).** Its Stop rule used to
  match English claim phrases, so a session in any other language got no
  harness at all. It now reads the sequence of tool calls: every call is
  classified by an editable table in the script as mutating (file edits,
  write-type shell commands, MCP writes such as `save_page` / `set_theme` /
  `patch_page` / `publish_site`) or observing (reads, test runs,
  `inspect_page` / `probe_render`, screenshots; a build such as
  `build_preview` is neither, since producing a result is not measuring it),
  and a turn that changed
  something with no measurement after the last change is blocked with one
  fixed sentence. PreToolUse records the ledger interactively too, not only
  under dispatch. The English patterns stay as a secondary signal for the
  no-tool-call case. The header and docs now state what the harness does not
  cover, and `clikae doctor` names a tank whose harness copy differs from the
  shipped template.

- **`clikae usage`'s summary line names agy's idle time once.** With several
  agy tanks it printed `agy used 60d ago/used 0m ago/used 42d ago`; it now
  prints `agy last used 60d/0m/42d ago`.

## [0.35.0] — 2026-09-25

### Changed

- **A usage cell is never blank (#149).** A tank with no current reading now
  shows the last one that had numbers, its age, and one word for why:
  `expired`, `no-probe` or `no-signal` (board: `weekly 85% · 5h ago ·
  expired`). A failed read no longer overwrites the last good numbers in the
  cache. `clikae usage --json` adds `gap`, `last_window_pct`,
  `last_weekly_pct`, `last_at`, `last_age_sec` and `dry_marked_at` to a
  reading with no numbers; existing fields are unchanged. The plain form ends
  with a one-line summary on stderr (`claude 85/96/87(Fable 100)/?? · codex
  100 · agy used 3h ago`).
- **agy is on the board and in `clikae usage` with what can be known**:
  `no-signal · last used 2h ago`, from the tank's own log directory, instead
  of an empty green row.
- **A binding per-model limit is shown.** When the vendor's `models[]` has a
  row above the tank's weekly number, the board note and the summary name it
  (`weekly 87% · Fable 100%`), and a row at 100% turns a green dot yellow.
  No model name is built in.

### Added

- **codex tanks idle for over a week get a live reading** from `codex
  app-server`'s `account/rateLimits/read` (no turn is spent), used only when
  the rollout store has none. `CLIKAE_CODEX_USAGE_PROBE=0` turns it off.

### Fixed

- **A claude tank could stay dry on the board for days** after its limit
  reset, printing a stale date such as `resets Sep 20, 11pm` over a fresh 96%
  reading. The reset parser only knew `resets Sep 20 at 11pm`; the comma form
  never resolved to an instant, so it never read as passed. Both forms parse
  now, and a usage reading taken after the reset instant counts as recovery
  evidence, so the board draws the number.

## [0.34.0] — 2026-09-25

### Changed

- **Drag-to-scroll (`@clikae_touch_drag`) is now on by default (#108).**
  Measured on an iPhone through a-Shell, ssh and tmux 3.7b on 2026-09-25: a
  finger flick arrives as `MouseDown1Pane`, then `MouseDrag1Pane` rows, then
  `MouseDragEnd1Pane`, with no `MouseUp1Pane`; with the option off, tmux's
  stock drag-selection took the gesture and the screen could not be scrolled
  at all, and with it on, it scrolled. The cost falls on desktops: a mouse
  drag inside tmux now scrolls instead of selecting, and text is selected
  with the terminal's own modifier-drag (Option-drag in Terminal.app and iTerm2,
  Shift-drag in Ghostty and most Linux terminals), which bypasses tmux mouse mode. The answer is saved in
  `$CLIKAE_HOME/touch-drag` (absent means on) and every launch writes it to
  the server with plain `set-option -g` rather than `-o`, so a server an
  earlier launch left at `off` picks up the new default on the next session
  creation. To opt out, `clikae touch drag off`; the new `clikae touch drag
  [status|on|off]` verb saves the answer and applies it to the running
  server without a relaunch, and `clikae touch` shows both.

## [0.33.1] — 2026-09-24

### Fixed

- **The touch-scroll bindings are rewritten on every launch, not only on a
  server's first.** They sat in one `\;` command list behind five
  `set-option -o` defaults; `-o` fails with "already set" on any launch after
  the first and tmux stops the list at the first error, so the bind-keys
  silently never ran again, and `2>/dev/null || true` hid it. Found when a
  0.33.0 launch left the live server's nine bindings still naming a 0.31.0
  directory that `brew upgrade` had deleted, which is also why creating a
  new session did not repair a phone's scrolling after 0.33.0. The defaults
  are now one call each (an operator's own value still survives), the
  bindings are their own call, and a failure is logged instead of swallowed.
  tests/bats/touch-rebind.bats plants a binding to a vanished directory and
  asserts a second launch replaces it; it fails on the previous code.

## [0.33.0] — 2026-09-24

### Fixed

- **Live sessions survive a `brew upgrade` (#146).** Everything clikae tells
  tmux or an engine to run later (the tmux guard's shim dir on the pane PATH
  and in `clikae burn`'s launcher, the touch-scroll bindings, the status row,
  a cockpit tank's PreToolUse hook) was spelled with the versioned install
  path, which the upgrade deletes: touch scrolling ran
  `/opt/homebrew/Cellar/clikae/0.31.0/libexec/lib/core/touch_scroll.sh` and
  returned 127, and the live server still held nine bindings naming 0.31.0.
  These now name `$CLIKAE_HOME/runtime/lib`, a complete copy of the installed
  `lib/` refreshed atomically at each launch when the version changes or the
  source is newer, the
  same idea as #59's stable Claude path. `clikae doctor` names the cause for
  sessions started before this fix ("installed version moved (dir ... is
  gone)"): reattaching does not repair either, restarting the session repairs
  its PATH, and creating any new clikae session re-writes the server-wide
  bindings. Opt out with `CLIKAE_RUNTIME_STABLE=0`.

## [0.32.0] — 2026-09-24

### Added

- **Claude launches through a stable path so macOS file-access grants survive
  auto-updates (#59).** `$CLIKAE_HOME/bin/claude` is a hard link (copy across
  volumes) to the installed version, refreshed at launch; `clikae claude`,
  handoff and burn use it, `clikae doctor` reports it and flags a stale link.
  Opt out with `CLIKAE_CLAUDE_STABLE_PATH=0`. See docs/claude-on-macos.md.

- **`clikae init` seeds a new tank from `$CLIKAE_HOME/template/<engine>/`, if
  one exists (#95).** Files there (a theme, other per-tank config) are copied
  into the new tank — never overwriting a file init already wrote — and a
  `settings.json` in the template is MERGED (only the keys the tank doesn't
  already have, through the same jq/`_settings_snapshot`/`_settings_write_file`
  path `settings.sh` owns), instead of a maintainer copying those files by
  hand into every new tank. Hooks and MCP servers stay out of this — those
  are already fleet-wide via `clikae hooks share` / `clikae mcp share` — so
  this only ever handles the files/keys those two verbs don't cover. Silent
  when there's no template directory for the engine. `--no-template` now
  skips both this and the existing claude permissions template, one flag for
  both template steps.

- **agy tanks switch accounts on Linux (#96).** On Linux agy keeps its Google
  login in one file, `~/.gemini/antigravity-cli/antigravity-oauth-token`,
  instead of the macOS Keychain. That file lives inside each tank dir behind
  the `~/.gemini` symlink, so `clikae agy <tank>`, burn's auto-hop, `rename`
  and `remove` carry it with the tank. clikae now picks the login backend by
  `uname -s` (Keychain on macOS, unchanged; file on Linux), keeps the token
  0600 after a switch, warns instead of landing silently on a tank with no
  saved login, and `clikae doctor` names the active backend and which tanks
  carry a login.

- **`clikae burn --queue` waits behind a running burn on the same tank
  instead of refusing (#90).** The default is unchanged: a second burn on a
  busy tank is still refused (#40). `--queue` re-checks the tank under its
  lock every 5s, never takes it from a live holder, and starts once the holder
  finishes or dies. `--queue-timeout` bounds the wait (default `2h`); on expiry
  the burn fails with reason `queue timeout`. Progress goes to stderr
  ("waiting behind run <id> on <engine>/<tank>, started HH:MM"), and `--json`
  gains `queued_for_s`.

- **`clikae burn --resume-after-limit` (#36): wait out a quota limit and pick
  the task back up.** When a tank runs dry and its reset time parses, burn
  records the run in `~/.clikae/state/burn-<pid>.resume`, sleeps in-process
  until reset + 2 minutes, and relaunches the same task on the same tank from
  the same cwd with a resume note prepended to the prompt. At most 3 resumes;
  each is logged as `[ RESUME ]`. It never reroutes while waiting (an explicit
  `--to` still wins), `clikae home` shows the waiting burn as "resumes at
  HH:MM", and `--json` gains a `resumed` count. Off by default.

- **Warm `/compact` before the 1h prompt cache expires (#131).** The watcher
  window in each clikae tmux session now types `/compact` into an idle claude
  session once — after 50 minutes with no transcript writes, with an empty
  prompt line, no turn running, and a context of at least 200K tokens (read
  from the transcript's last `usage`; `CLIKAE_COMPACT_MIN_TOKENS`). Never while
  typing, never on a clock alone, once per idle stretch. On by default, asked
  once at launch, per-tank opt-out via `clikae watch compact off <engine>
  <tank>`. Each send and the next turn's `cache_creation_input_tokens` are
  written to `state/wake/` so the saving can be checked.


### Fixed

- **The test suite no longer picks up an installed clikae's tmux shim.** On a
  machine with clikae installed by brew, `command -v tmux` inside the suite
  resolved to the previous release's shim (`…/libexec/lib/shims`), and two
  tmux-shim tests went red in the pre-push gate for a change that never
  touched them. `tests/helpers.bash` now strips every `/lib/shims` PATH entry
  (`_strip_installed_shims`), covered by tests/bats/helpers-installed-shims.bats.

- **tmux guard shim follow-ups (#106).** `kill-session -C` (in any spelling:
  `-C`, `-aC`, `-Ca`, `-a -C`) only clears alerts and kills nothing, so it is
  no longer refused. An empty `PATH` entry (leading/trailing `:` or `::`) now
  means the current directory, as in any shell command lookup, instead of
  being skipped. With no real tmux binary on `PATH`, the hop fallback no
  longer re-picks the guard that just bounced the call back: hop N takes the
  Nth script candidate, so `shim : guard : usable script` reaches the script
  instead of failing at the hop ceiling.

- **`clikae rename agy <old> <new>` repoints the tank's harness hooks instead
  of leaving them naming the tank that no longer exists (#128).**
  `config/hooks.json`'s hook `command` is an absolute path into the tank
  (`agy_harness_install` bakes it in with `sed`), so a rename that only moved
  the directory left every tool call failing on `sh: <old>/config/clikae-harness.sh:
  No such file or directory` — and because agy's burn artifact is captured
  stdout, that failure showed up only when someone read the artifact, never
  in the `[ DONE ]` line. The rename now rewrites the stale path inside
  `hooks.json` atomically (temp file + rename) right after the directory
  move, and reports it the same way it reports the carried Keychain login.

- **`clikae burn codex` no longer reports a sandbox refusal as a task
  failure (#39, #69).** Codex's `workspace-write` sandbox writes only under
  its cwd (the first `--add-dir`) and `/tmp`. Burn now refuses up front,
  before any lock or state file, when `--artifact` lies outside those roots
  (naming both; `--json` reason `refused: artifact outside codex writable
  roots`), says once on stderr that extra `--add-dir` values are read-only,
  and classifies a no-artifact ending with an `Operation not permitted`
  signature as `sandbox refused the write` instead of `no fresh artifact and
  no limit`. `bypassPermissions` and tank-declared sandbox modes are not
  refused.


### Changed

- **The cockpit guard now fails closed on unknown model ids (#103).** An
  Agent spawn whose model id the guard cannot classify is refused outright
  instead of being run through the build/review tripwire and allowed when
  it did not trip. The refusal names the literal id and the one line to add
  to `$CLIKAE_HOME/state/cockpit-models` (`checked <id>` or `exempt <id>`)
  to admit it. Classification is now a table of shapes; Bedrock ids,
  gateway ids that name anthropic (`openrouter/anthropic/claude-opus-4.1`),
  `claude-3-5-sonnet-*`, bare `claude-sonnet` and `opus-4-5` are placed in
  their tier. Refusals read `an Agent spawn on model "<id>"`, and
  `clikae cockpit`'s "skipped" lines go to stderr in every branch.

- Closed the mechanical review leftovers from #65 (live titles round-6) and
  #105 (resume/burn PR #83 round-5): pinned `live_engine_alive`'s `#{pane_dead}`
  half with a remain-on-exit fixture, caught up two stale tmux comments,
  deduplicated the `?` overlay legend scan across its two tests, fixed
  macOS/BSD `fuser`'s always-0 exit status so burn's resume-gate can actually
  ACCEPT a resumed sid (and added the missing positive test for it) while still
  reading GNU/PSmisc `fuser` (PIDs on stdout, label on stderr, rc 1 when free)
  the same way, and
  hardened codex's `-C`/`--cd` arg parsing against an omitted or explicit-empty
  value.

## [0.31.0] — 2026-09-22

### Added

- **`clikae clean` gained a fourth guard: a session is never offered unless a
  backup has confirmed it is archived.** The live-session guard (v0.14.1)
  closed one way clean could destroy something unrecoverable; this closes
  another, from outside clikae entirely — a backup job that mirrors deletions
  turns a Trash move into a real loss, and a machine with no backup at all
  makes every Trash move permanent the moment it's emptied. clean now looks
  for one line, a Unix epoch, in `$CLIKAE_HOME/state/transcripts-archived-at`,
  which a backup job is expected to write on every SUCCESSFUL run — meaning
  "everything written before this instant is archived elsewhere". A session
  modified after that instant is withheld, in every section, under every
  flag, and the list says how many and why. With the marker missing,
  unreadable, not a plain number, or dated in the future (all "not archived"),
  clean offers nothing for session data by default and says so; the
  non-conversation GC sweeps (scrollback, burn sidecars, tank/prelaunch locks)
  are unaffected either way. `--no-archive-check` opts back in, for a machine
  with no backup job by choice.

- **`clikae hooks <share|unshare|list>` — fleet-wide hook sharing, and
  `clikae doctor` now checks both halves of a tank's own engine config
  (#141).** A tank's hooks live in its own `settings.json`, so recreating or
  renaming tanks silently left them behind: on one machine a memory-snapshot
  `Stop` hook was simply absent on the recreated tanks, and the shared memory
  it wrote stopped moving for five days and 102 commits before an unrelated
  symptom gave it away. An MCP server that vanishes at least looks like a
  server that is down; a hook that vanishes looks like nothing at all.
  `clikae hooks share <event> <command>` keeps one canonical per-engine list
  under `$CLIKAE_HOME/fleet-hooks/<engine>.json` and merges it into every
  non-solo tank — at `clikae init` (settings.json is clikae's own file, so a
  brand-new tank is covered before its first run, unlike the MCP list, which
  waits for the engine to write `.claude.json`) and at every launch, the same
  four paths `fleet_mcp_prelaunch` is wired into. The merge is additive-only
  and keyed on the command string: a command a tank already runs for that
  event is never appended twice, nothing the tank has is ever removed or
  rewritten, and a tank whose settings are already correct is not rewritten at
  all (no inode churn under a live session). `clikae doctor` grew a `fleet
  config` section that names every non-solo tank missing a shared hook or a
  shared MCP server — day one instead of day five — and stays silent when
  there is nothing to act on. `clikae rename` already carried both, because
  they live inside the directory it moves; it now says so in its output, and a
  test holds that true rather than code re-implementing it.

- **`clikae usage` reports the vendor's per-model weekly quota.** The REPL's
  `/usage` shows two lines — "Current week (all models) 14%" and "Current week
  (Fable) 11%" — and only the first one reached clikae. The second was in the
  response all along: not beside the five-hour/seven-day objects, and not in
  the surface breakdown, but as a `limits[]` entry of kind `weekly_scoped`
  carrying the model under `scope.model.display_name`. A vendor reading now
  carries a `models` array of `{name, pct, resets_at}`, whitelisted field by
  field like everything else that reaches the cache (at most 8 rows, a name of
  at most 40 characters, a percentage in 0–100). The board's fuel dot
  deliberately still reads the all-models number: choosing the relevant
  per-model row needs to know which model a tank runs, and a tank has no such
  property — `--model` is an argument to `burn`/`relay`, never a setting. So
  these numbers are reported, not acted on (#137).

- **A durable trace of what the waiter did.** Every outcome — attached, each
  attempt, `typed`, `skipped: vendor auto-continued`, `gave up`, `session gone`
  — is appended to `$CLIKAE_HOME/state/wake/<engine>-<tank>.log`, and the last
  one per tank is printed by bare `clikae wake` and by `clikae doctor`. Until
  now the waiter's only account of itself was text in a tmux window that dies
  with the session, which is why 23 of those 24 outcomes could not be named by
  anybody. The file records EVENTS, never state: a history cannot go stale, so
  this does not reintroduce the model of who-is-dry that this feature was
  deliberately designed without. Capped (oldest rows dropped, newest kept) so a
  tank that runs dry daily costs a few KB a year, and deleting the directory
  loses nothing but the history.

### Fixed

- **The board's Live section and `clikae doctor`'s tmux-guard check work from a
  shell whose locale is `C`, instead of reporting an empty machine.** tmux
  expands a `-F` format string on the CLIENT, and under a C/POSIX locale it
  rewrites any character it considers unprintable — including a TAB, and
  including `\037` — to `_`. Measured on tmux 3.7b: `LC_ALL=C tmux
  list-sessions -F '#{session_name}<TAB>#{session_attached}'` prints `t _ 0`,
  while the same command under a UTF-8 locale prints the TAB. Both places that
  asked tmux for more than one field asked for them TAB-separated, so for
  anyone arriving with `LC_ALL=C` or `LANG=C` — ssh without locale forwarding,
  cron, CI, a minimal container — `live_session_names` matched no rows at all
  and everything downstream behaved as though no session existed: no Live
  section on the board, and a guard check that said nothing about a live,
  unguarded session running right there. Silent, and invisible to anyone
  sitting at a UTF-8 terminal. Both formats now use a printable `|`, with the
  numeric fields FIRST and only the leading separators consumed, so a `|` in a
  tank name or in a pane's start command can no longer shift a field. The rows
  these functions hand back are unchanged (still TAB-separated — that TAB is
  clikae's own, not tmux's), so no caller moved. `docs/DESIGN-tmux.md` Rule 12
  states the rule: a separator inside a tmux `-F` format must be printable
  ASCII, never a TAB or a control character. Held by a two-armed test — the
  same real session read under `LC_ALL=C` and under `en_US.UTF-8`, which must
  agree — because a single-locale test is green on the broken code (#142).
- **`clikae doctor` verifies the tmux guard on macOS instead of answering
  "unknown, could not verify" for a live session the same user owns.** On
  current macOS, `ps eww` returns an empty environment even for a readable,
  tty-attached process of the same user — measured on the shell's own pid —
  so the pane-PATH probe never had anything to read. The probe now falls back
  to the pane's spawn command as tmux recorded it (`#{pane_start_command}`,
  the literal `env … PATH=… <cmd>` argv `tmux_spawn_session` execs) and says
  which method verified the guard. The "permissions template missing" line
  now names the exact expected path and what ships it, and
  `install-layout.bats` fails on a tree installed without `templates/` — the
  packaging gap that every Homebrew install of 0.30.0 had (#142).
- **`scripts/test.sh` runs one shellcheck process per file.** The whole-tree
  form reached 3.7 GB of resident memory on this tree and, with a second copy
  running in another worktree, pushed a 16 GB machine into 4 GB of swap. The
  findings are identical; the peak is now the largest single file (#142).
- **The tmux status row's fuel reading is refreshed by the session it belongs
  to, so it stops being a number from last week.** The row reads the usage
  cache and can never fetch — that rule is right and unchanged (a status line
  that could call a vendor would call one every five seconds, per attached
  client, from inside tmux's server, where nobody would see it fail). What had
  no owner was WRITING that cache: `clikae usage` and `burn` at run end were
  its only two writers, so on a machine where a person only sits in
  interactive sessions, nothing ever refreshed it. Measured: a nine-day-old
  cache and the "no reading" glyph on the row forever, while a machine burning
  all day showed live numbers — and one `clikae usage <engine> <tank>` took
  0.7s and put percentages back on the row at the next redraw. A live session
  now refreshes its own tank from the `wake` window it already has: one
  reading in the background at launch, then one every `WAKE_USAGE_INTERVAL`
  (300s — below `CLIKAE_USAGE_TTL` a refresh would only re-read the cache).
  It keeps that window's constraints — no daemon, no state file, nothing that
  outlives the session, no model of anyone's quota — and it is bounded by the
  adapter's own fetch timeout rather than a new one; a refresh that fails is
  silent, and the last reading stays on the row with its age next to it.
- **The (engine/tank, `$PWD`) prelaunch lock `clikae burn` takes around
  `soul_prelaunch`/`fleet_mcp_prelaunch` (#0.28.9's fix) is a file nothing ever
  removed.** By design it is never unlinked right after release — deleting a
  lock file a concurrent burn may already have open is the classic lock-file
  race — so every distinct (tank, cwd) left one behind in `~/.clikae/state`
  forever, mixed in with real state files (195 of them on one machine,
  measured, the oldest from 2026-09-06). `clikae clean` had no notion of them
  at all.

  The lock now lives under `state/locks/` instead of `state/` directly, and a
  new GC (`_burn_prelaunch_lock_gc`) reclaims it on age, never on a recorded
  holder: `exec 7>` truncates the file on every acquisition, which bumps its
  mtime, so a held lock is always younger than any real threshold — only a
  file untouched for over a day is provably abandoned. The sweep runs
  opportunistically once per `clikae burn` invocation and from `clikae clean`
  (which reports the count the same way it reports every other reclaimable
  class), and cleans the old `state/`-top-level location too, so an existing
  machine tidies up on its next `burn` or `clean`.
- **The home board's Continue list and `clikae resume` no longer disagree
  about which engines and which directories they cover.** They answered what
  looked like the same question and gave different answers, and neither said
  why. Three things were wrong at once:
  - `clikae resume` enumerated the store with **three hand-written globs**
    whose own comment said a new resumable engine's glob "goes here only".
    grok shipped with every resume hook implemented, reached the home board,
    and stayed invisible to the picker, to prefix resolution (`clikae resume
    a52bdc12`) and to `clikae clean`'s scan. The enumeration now goes through
    the adapters under the same capability gate the board uses, so an engine
    that can be resumed is listed by construction. claude and grok gained
    `adapter_all_transcripts` (the hook codex and antigravity already
    defined); tanks come from the same "what is a tank" answer the board has
    used since #61, so a bare directory under `profiles/<engine>/` that was
    never a tank no longer contributes rows.
  - **A miss could kill `clikae resume` silently.** The store-wide locate
    returned the status of the last tank it looked in, so when the last
    resume-capable engine was one you had a tank for (alphabetically grok),
    a session id that matched nothing exited non-zero with **no output at
    all** — no "No session" line, and no prefix retry either.
  - **The board's Continue list mixed two scopes in one ranked list.**
    claude, codex and grok answered for `$PWD` while agy answered tank-wide
    (#34), so on a real store all ten visible rows were agy and the one
    claude session belonging to the current directory ranked #13 and never
    appeared. agy is scoped to `$PWD` now too, falling back to tank-wide only
    when this directory has nothing — which is what #34 actually needed,
    since `workspace` is a constant on real agy installs. The cwd check is
    bounded by `CLIKAE_AGY_CWD_SCAN_MAX` (default 50) candidates per tank.
- **The board's "N sessions total" footer counted no grok sessions.** Its
  glob list had the same hole `clikae resume`'s did.
- **A Continue row that belongs to the directory you are in can no longer be
  pushed off the board by agy's fallback rows.** The board ranks one list
  across every engine on mtime, and agy's tank-wide fallback (the rows it
  offers when nothing in the tank names this directory) competed on equal
  terms: measured on a reproduction of a real store, fifteen newer agy rows
  filled the board and the single claude session actually recorded in that
  directory came 16th — invisible. A fallback row now says so in the row, and
  ranks below every scoped row whatever its age. The courtesy rows are still
  there; they just fill what is left.
- **Claude Code's subagent transcripts are no longer offered as sessions.**
  claude writes a subagent's log beside its parent session's as
  `agent-<id>.jsonl` (every line `"isSidechain":true`). Nobody reopens one —
  `claude --resume agent-<id>` answers "not a UUID and does not match any
  session title" — and on a working store they outnumber real sessions, each
  titled with whatever brief its parent dispatched ("Effort: high. Expected
  ~60 tool steps…"). They filled the `clikae resume` picker, rode the board's
  cold path, resolved as prefixes, and were counted in both "N sessions total"
  and "N more in this store". Now the claude adapter states the rule once
  (`adapter_transcript_is_resumable`, basename `agent-*`, the same rule the
  board's snapshot has used since #62) and every list and count asks it.
  Deliberately NOT narrowed: `clikae resume agent-<id>` still finds the tank
  and cd's there, and `clikae clean` still sees every one of these files —
  they are often the largest bytes on a store, and reclaiming bytes is that
  command's whole job.

- **`clikae wake` now actually types the nudge when a limit lifts, and leaves a
  record either way.** Measured over 21 days of one tank's transcripts: 24
  usage-limit events, and the waiter's `go` reached a pane once. The gate that
  stopped it was the idle check — the waiter refused to type until the pane
  stopped changing between two captures, on the reasoning that a moving screen
  could be a tool call in flight. On a tank that still reads dry it cannot be:
  the API is refusing turns. What a limited engine leaves on screen is a banner
  with a live countdown in it, and a countdown re-renders every second forever.
  Verified against the mechanism rather than inferred: a pane whose only change
  is one ticking line fails the identical-captures check on every pair, while
  the same banner text held still passes it. So the waiter spent its three
  attempts and gave up within five minutes of every reset. After the reset
  instant the requirement is now only that the session exists, that the pane is
  not dead, and that the tank is still dry; the idle check is a short settle
  delay, and a nudge sent over a moving screen says so in the trace. The
  existence half of the old check was split out (`wake_pane_live`) rather than
  loosened — a dead pane is still refused and still retried.
- **The waiter no longer risks a second `go` after the engine resumed itself.**
  Claude Code now writes its own user-role line when a usage limit lifts
  mid-task — carrying `isMeta`, `promptSource: "system"` and the structural
  marker `"origin":{"kind":"auto-continuation"}` — and carries on, typically
  within a minute. Nothing read that line, so the tank kept reading DRY for as
  long as the assistant turn that followed took to land. It is now a recovery
  marker in the claude transcript scan, exactly like a successful turn, and the
  waiter re-reads the tank immediately before typing: positive evidence of
  recovery means it sends nothing and logs `skipped`. Matched structurally, so
  a transcript merely quoting the marker (where JSONL escapes its quotes) does
  not clear anyone's tank. Relatedly, `limit_profile_dry`'s claude branch now
  returns `2` on positive recovery evidence, symmetric with the codex branch
  that already did — the difference from `1` ("this scan found nothing", which
  is also what an untouched tank outside the 5h window looks like) is what lets
  the waiter skip without also going silent on the case it exists for.
- **A reset that has already passed no longer resolves to tomorrow, and the
  watcher acts on it.** An undated phrase names a time of day, not a date, so
  `resets 8:20pm` read at 21:00 resolved to 8:20pm the NEXT day — measured, a
  phrase 40 minutes past came back 1400 minutes in the future. The waiter was
  then handed an instant nearly a day out and the session sat there, which is
  the same outcome as the idle-gate bug above reached by a different route: the
  watcher polls once a minute and the machine may have been asleep, so meeting
  a limit after its stated reset is ordinary. A wall-clock reset behind the
  reference instant by less than `LIMIT_RESET_PAST_GRACE` (6h) is now read as
  having already happened and returned as the past instant it is. The bound is
  derived rather than chosen: a limit any caller can be holding is at most ~5h
  old by construction (the transcript scan window is 300 minutes and the
  vendor's own session window is 5h), so anything further back is a genuine
  next-day phrase read on the wrong side of midnight, and firing on it at once
  would be worse than the bug. A tie is deliberately excluded — a phrase is
  written at the instant the limit fires, so `resets 3:50am` arriving AT 3:50am
  still means the next occurrence.
  Second half of the same fix: once the stated reset is behind us with no
  successful turn since, `limit_tank_dry` correctly reports the tank NOT DRY
  (`reset passed · unverified` — the fuel is probably back) while the session it
  was limited in is still parked waiting for somebody to type. The watcher
  used to key on dryness alone and would therefore have watched straight past
  it; it now treats that verdict as a hand-over too, with the instant being now.
  The waiter's own auto-continuation check still runs in front of the nudge.

### Changed

- **A 429 is no longer indistinguishable from a dead token.** `adapter_usage`
  collapsed 401/403/timeouts/5xx/429 into one `network` reason, so `clikae
  watch`'s usage poll guessed at a backoff on the one failure the vendor tells
  you how long to wait for. HTTP 429 now has its own reason, `rate-limited`,
  carrying `retry_after` when the vendor's `Retry-After` header was a whole
  number of seconds in 1–86400 (a missing, negative, zero, non-numeric,
  HTTP-date or out-of-range header is dropped, and the caller falls back to
  its own backoff). The poll schedules that tank's next poll at
  `now + retry_after`, clamped to the base interval below and
  `CLIKAE_WATCH_USAGE_MAX_BACKOFF` above; an auth failure (`expired-token` or
  `no-credentials`) goes straight to the maximum interval and is marked
  instead of climbing a doubling ramp toward an answer it already has; and
  everything else doubles exactly as before. #107's two-word auth split is
  kept rather than collapsed into one `reauth`: the two words carry different
  remedies, which is the whole of #117 (#136).

- `clikae burn codex` honours an uncommented `sandbox_mode` in the current
  tank's `config.toml` when `--permission` is omitted, including after rerouting.
  Otherwise the default remains `workspace-write`. Explicit `--permission`
  maps `acceptEdits` to `workspace-write`, `bypassPermissions` to
  `danger-full-access`, and `plan`/`default` to `read-only`. Help and orchestration
  docs explain why worktree commit/push/network lanes need the broader sandbox
  (#129).
- **An expired access token now shows as the word `expired` on the status row
  instead of the no-reading dot.** The cache distinguishes three states (a
  reading, a token that expired, nothing read yet) and the row collapsed the
  last two — the same collapse #107 removed from the board, where an idle
  tank at 99% weekly read exactly like a tank with no login at all. It is the
  one of the three with a remedy (start a session on that tank, or `clikae
  usage --wake <tank>`), so it gets its own word for it — no emoji on any
  delivery surface, so it is measured like any other ASCII fuel string, not
  counted specially. It ages out on the same 24h ceiling as a percentage.
- **The Continue section says what it is showing.** The heading names the
  directory (`Resume — in ~/project`), and when the store holds sessions the
  list is not showing, one dim line says how many and that `clikae resume`
  covers every directory. Both notes travel in the board's own items stream
  rather than on disk, like the truncation note before them, so a killed
  board leaves nothing behind. Nine locales updated
  (`T_CONTINUE_IN`, `T_RESUME_ELSEWHERE`).

## [0.30.0] — 2026-09-17

### Changed

- **`clikae watch github`'s run-directory rotation is anchored to the org, and
  a run directory with no `status.json` is no longer kept forever.** Rotating
  org `foo` selected with a bare `watch-github-foo-*` glob, which also matches
  every run directory of org `foo-bar` — the two orgs shared one 200-directory
  budget and whichever had the older mtimes lost. The `status.json` check that
  was supposed to guard this never could: a sibling org's run directories have
  one too, by construction. Selection now requires
  `watch-github-<org>-<digits>` (optionally plus the `-<N>` same-second
  collision suffix). And a directory with no `status.json` — a poll that died
  before writing any terminal state, which `clikae wait` can never resolve and
  which both sweeps used to skip — is now deleted once it is older than
  `CLIKAE_BURN_LOG_RETENTION_DAYS` (default 7; `0` disables). Two exemptions,
  written down in [docs/EXPECTATIONS.md](docs/EXPECTATIONS.md): a directory
  still holding `events.jsonl`, and one whose name is an org this host watches
  — either could be an org's durable log, which is never swept (#111).
- **`clikae watch github`'s seen-file is compacted by AGE now, with the
  5,000-row tail kept as a floor rather than a cap.** A burst of more than
  5,000 rows in one poll fell off the old unconditional `tail -n 5000` that
  ran in that same poll, and the next tail sweep — whose window still
  covered that ground, and which paginates oldest-first — announced the
  evicted rows a second time, as `opened`. Rows newer than 1800s below the
  lower of (the last completed sweep's start, this poll's cursor) are now
  kept whatever the row count. The 5,000 newest rows are still kept whatever
  their age, deliberately: that is the retention the `opened`-vs-`comment`
  decision depends on, and an age-only cap would have evicted a year-old
  issue's row and then reported the next reply on it as a new issue opened
  by whoever filed it — which, when that is you, is swallowed silently and
  the reply is lost (#111).
- **`clikae watch github`'s timeline parser is now linear on every awk, not
  just gawk and mawk.** It read the page one `substr(<whole page>, i, 1)` at a
  time, and busybox awk and the current BWK awk (the family macOS ships as
  `/usr/bin/awk`) charge by the length of the SOURCE string on every substr
  call — so the scan was O(n²) there while being O(n) on gawk. Measured on a
  5,000-element timeline page: 20.6s on busybox awk 1.36.1, and ~4× per
  doubling on BWK awk 20250116 (6.8s / 25.1s / 98.4s at 200 / 400 / 800
  elements), against 0.17s on gawk. Characters are now read through a bounded
  1024-byte window, and the element text, the `body` value and each key are
  accumulated out of those windows rather than re-cut from the whole page:
  1.04s on busybox and 6.9s on BWK for the same 5,000 elements, with output
  byte-for-byte identical to the old parser on all four awks. No new awk
  builtin was used — `split(s, a, "")` and `FS=""` would both have been
  faster still, and both mis-parse rather than merely run slow on the older
  BWK awk macOS ships. The file header's "O(1) per character in every awk"
  claim was wrong and has been corrected (#111).
- **The cockpit guard now checks `fable` the same way it checks opus and
  sonnet** — `fable`, `claude-fable-*` and every provider spelling of them
  (`us.anthropic.claude-fable-…-v1:0`, `claude-fable-…@…`, `fable[1m]`). The
  guard exists to move build/review lanes off the cockpit tank and onto a
  worker via `clikae burn`, and a fable spawn spends the cockpit's weekly
  budget exactly like an opus one; until now `fable` was completely exempt, so
  a build brief — or a 5,000-character prompt — spawned in-session on fable was
  allowed with no output at all. **haiku stays exempt.** If you were relying on
  fable spawns going through, `--allow-agents <dur>` (or
  `CLIKAE_COCKPIT_ALLOW_AGENTS=1`) is the door (#109).
- The guard's haiku EXEMPTION now matches exact, explicit prefixes only —
  `haiku`, `claude-haiku-…`, `claude-3-5-haiku…`, `claude-3-haiku…`, and an
  explicit list of Bedrock region prefixes. The old normalisation stripped
  everything up to the LAST `anthropic.` in the string and matched
  `claude-*-haiku*`, which exempted strings like `opus.anthropic.haiku` and
  `claude-opus-4-haiku`. Neither is a real model id; both are now checked.
  Every real haiku spelling is unaffected (#109).
- A `\u0000` escape anywhere in the tool-call payload is now refused, fail
  closed. jq decodes `\u0000` by dropping it, so `"hai\u0000ku"` used to reach
  the exemption as a clean `haiku` — a verdict about a string Claude Code never
  sent. A prompt that merely *talks* about NUL escapes (`\\u0000` in JSON) is
  not affected (#109).
- `clikae cockpit agy <tank>` now works, like `clikae burn agy <tank>` always
  has; it was refused with `Tank does not exist: agy/work` while only the
  `antigravity` spelling could mark the tank. The role is still recorded under
  the on-disk name (`antigravity/<tank>`) (#109).
- `clikae doctor` now reports **jq**, and the path it found it at. jq is
  clikae's one runtime dependency and only the cockpit guard needs it — at
  hook execution time, where a jq missing from the tank's PATH refuses every
  Agent spawn on the cockpit with no other symptom. `install.sh` prints one
  warning line when jq is absent (it does not install it), and README no
  longer says "no runtime dependencies" without naming the exception (#109).
- Three known limits of `clikae burn`'s left-behind scan are now written down in
  [docs/EXPECTATIONS.md](docs/EXPECTATIONS.md) instead of living only in the
  source: a filename containing a newline is reported as two paths (one of which
  does not exist); `dirty` is git's own count while `files` is attributed to the
  innermost repository, so a nested repo adds 1 to its parent's `dirty` without
  its files appearing there; and the scan's watchdog closes fds 3 and 4 by name,
  not every descriptor it inherits. None of the three changed behaviour (#112).
- **Breaking:** `clikae burn`'s `--no-reroute` dry stop now exits **2**
  (`CLIKAE_BURN_RC_NO_TANK`), not 1 — the same distinguishable code as
  exhausting the reroute reserve, so a caller checking rc alone can no longer
  confuse "stopped on purpose because you asked it to" with "the task itself
  failed" (rc 1 stays real-task-failure-only). Update any script or
  orchestrator that branches on `clikae burn --no-reroute`'s exit code (#61).
- A directory under a known engine's `profiles/` dir is now a tank only if it
  carries a `.clikae-tank` marker file (the engine name, one line) — not by
  name shape, not by re-checking its content on every read. `clikae tanks`,
  `burn`'s reroute, `to`/`resume`'s `next_tank`, `doctor`, and every other
  reader go through the one enumerator (`list_all_profiles`) that owns this
  decision. **Upgrading**: the very first command run against an existing
  store performs a one-time, INCLUSIVE sweep — every directory under a known
  engine is marked a tank unless it's a file, a dotdir, a lock/sidecar-suffixed
  name, or a symlink alias for a directory already adopted (the real directory
  always wins that dedupe, never whichever sorts first) — then writes a flag
  (`state/tanks-adopted-v1`) so it never runs again: a marker-less directory
  appearing AFTER that point is not a tank, full stop. If the flag can't be
  written (a read-only or shared store), adoption still runs, safely, in
  memory on every command, with exactly one warning line — never a raw shell
  error — and `clikae doctor --adopt` retries the write once the store is
  writable again. `clikae doctor` names any directory left without a marker,
  and `clikae doctor --adopt` prints, per directory, either the exact
  `clikae init <engine> <name> --adopt` command that adopts it or the reason
  no command can (a name with a lock/sidecar suffix, a space, or characters
  a tank name may not contain has to be renamed first). On such a store that one warning line prints once
  per command, from every command including quiet ones like
  `clikae --version`/`help`/`adapters`, and once only — a command that
  launches an engine, or that clikae runs on your behalf, does not repeat it.
- **What counts as a valid marker.** Only the marker's FIRST LINE is read,
  and only its first 64 characters — every marker clikae writes is one short
  line (the engine name), so this is about hand-edited or tool-mangled ones:
  garbage after the first newline is ignored, a trailing `\r` (a sync tool
  turning `\n` into `\r\n`) or trailing whitespace still names the tank, and a
  first line longer than 64 characters is not an engine name and is not a
  tank. Reading a marker costs the same whatever its size: `clikae tanks` on a
  store holding a 200 KB marker is as fast as on any other.

### Added

- **Drag to scroll a pane live on a touch terminal — off by default
  (`@clikae_touch_drag`, #108).** #88 translated a swipe as a press/release
  *pair*. Measured on a real iPhone (a-Shell → ssh → tmux 3.4, 2026-09-16,
  reading tmux's own event stream), that is only what a **tap** sends: a flick
  or a press-and-drag sends `MouseDown1Pane`, one `MouseDrag1Pane` per row
  crossed, and `MouseDragEnd1Pane` — **no `MouseUp1Pane` at all**. #88's
  translation therefore never fired on the device it was written for, and
  tmux's own `MouseDrag1Pane → copy-mode -M` won instead: the gesture ended in
  "copied N chars to tmux buffer" rather than scrolling. With
  `set -g @clikae_touch_drag on` the motion is translated as it arrives, so the
  history follows your finger instead of jumping when you let go, at the same
  `@clikae_touch_scroll_lines` speed; moving down the glass reveals older
  output, and letting go at the newest line returns to the live view.
  **Applications that draw their own screen get the wheel, not copy-mode**: a
  full-screen TUI runs on the alternate screen where tmux keeps no scrollback
  (measured `alternate_on` 1, `history_size` 0), so clikae sends it real
  mouse-wheel events (one notch per two lines) as raw SGR bytes and never
  enters copy-mode there.
  **Off by default, and that default carries more weight than #108's other
  one**: `MouseDrag1Pane` on a pane with no mouse-tracking program is how you
  select text with a mouse or trackpad, and a finger's drag and a trackpad's
  drag are *the same tmux events* — nothing at runtime can tell them apart. So
  the six new bindings go through `if-shell` rather than `run-shell` and hand
  the key back when the option is off: `off` is not an approximation of stock
  tmux, it runs tmux's own command for that key, drag-selection included. Only
  `on`/`1`/`yes`/`true` (any case) enable it, and `@clikae_touch_scroll off`
  disables it along with everything else. Verified against a real tmux 3.4
  server and, for the three questions only tmux's key tables can answer,
  against a real client driven with real SGR mouse bytes; a physical iPhone
  run remains unverified (see `docs/EXPECTATIONS.md`).

### Fixed

- **The cockpit guard no longer lets a refused Agent spawn through on a machine
  with many finished burns.** A refusal lists the idle reserve, and checking
  each tank for a running burn read every burn run directory with several
  processes per directory — once per tank. With 225 finished runs (a week of
  a busy cockpit) a refusal took 5.7 s at 10 tanks and 30.8 s at 50, past the
  hook's 5-second timeout, and Claude Code treats a hook that times out as
  non-blocking: the spawn it was refusing went ahead. The guard now walks the
  burn runs once and only checks the tanks that walk names as running, and a
  finished run costs no process at all: the same refusal takes 52 ms at
  10 tanks and 78 ms at 50, and 128 ms at 50 tanks with 1,000 finished runs
  (#114).
- The "this store's tanks aren't adopted yet and the flag can't be written"
  warning is no longer silenced for good inside sessions started after it was
  shown. A tmux server, burn or engine started from a terminal that had seen it
  kept that store's dedupe in its environment for its whole life, so a store
  that was replaced at the same path (a restored backup) or repaired and then
  read-only again got no warning in any of those panes. The dedupe now also
  records the identity and modification time of where the flag would be
  written: an unchanged read-only store still warns once, and a changed one
  warns again (#114).
- A codex message with **many content parts** no longer takes quadratic time
  to extract. The shape-B branch walked the parts by matching the next part
  key and re-slicing everything still to come (`substr(rest, RLENGTH + 2)`),
  then joined the kept parts left to right — two independent O(n²) costs, one
  per part. On one 2 MB message of 8,800 parts that was **20.1s on gawk, 16.0s
  on busybox awk and 48.8s on BWK 20250116**; it is now 0.44s / 0.37s / 0.39s,
  with byte-identical output, and doubling the part count doubles the time
  instead of quadrupling it. (mawk was always fast here — 0.84s — which is
  exactly why the old timing test, pinned to mawk and skipped without it,
  never saw this.) `split()` replaces the walk; a pairwise binary merge
  replaces the join. Real messages have a few parts, so nobody was waiting on
  this — it is the kind of quadratic that waits for one pathological
  transcript (#110).
  **One output does change**, and only this one: a message with an *empty*
  content part between two non-empty ones used to join with a double space
  (`a  b`); it now joins with one (`a b`). Reassociating a join is only legal
  if the operation is associative, and the old left-to-right form was not —
  the identity form is. Verified byte-for-byte on gawk, mawk, busybox awk and
  BWK, against escaped quotes, a part whose text spells the part key, CJK and
  a trailing escaped backslash: nothing else moved (#110).
- The codex handoff timing tests **never skip**. They ran only when mawk was
  installed, so the macOS half of CI — where `awk` is BWK, the implementation
  that suffers most from the above — timed nothing at all. The single-part
  test now falls back to the host awk with a looser bound, and the new
  many-part test runs under *every* awk on the host (#110).
- The codex handoff extractor's three filters are now **individually
  load-bearing**: mutation-testing found that deleting any one of them — the
  `content_item_kinds` check, the per-part injected-tag prefix filter, or the
  `response_item`-side half of the adjacent dedupe — left the whole suite
  green. One injection fixture carried BOTH injection signals at once (kinds
  naming injected kinds AND every part opening with an injected tag), so
  either filter alone kept it passing; and the dual-shape fixture always wrote
  `response_item` before `event_msg`, so only the `event_msg` rule's copy of
  the dedupe ever fired. The fixture is now three variants (`real`, plus one
  where each filter is the only thing standing), there is a B2 fixture with
  `event_msg` FIRST, and the documented "two consecutive identical turns
  collapse" trade-off is pinned by a test of its own. No behaviour change —
  `scripts/mutate.sh` carries the three rows as a re-runnable receipt (#110).
- `tests/bats/roam.bats` — "a second client attaches to the running tank
  instead of starting it again" no longer reports a **timeout as a wrong
  value**, and no longer races clikae's own launch. Two faults, one red: (1)
  `wait_for`'s return was dropped at every call site, so a bounded wait that ran
  out printed the stale width and the failure read as a broken resize; it now
  says `timed out after 20s waiting for <what>; last observed <state>`. (2) The
  test waited for the session, the engine and the window width — all three of
  which are already true while clikae is still between `new-session -d` and its
  `tmux attach` — and then "detached" a client that had never attached. Measured
  on this host: **12 of 12 runs on `main` reached the detach with no client on
  the session at all**, and three seconds later the window was back to 100
  columns with *two* clients attached, because under `window-size latest` the
  late-arriving first client wins. Whether that read red depended only on which
  side of a 0.25s poll the width landed on — which is why the rate tracked the
  machine's load and was identical on every branch. The test now waits for the
  client, not the session (#101).
- An oversized integer in `state/cockpit-allow` (400 digits, say) no longer
  makes the guard print `integer expression expected` onto the very stderr the
  model reads before refusing. The value is validated for digits and length
  first, and an unusable expiry is treated as no allowance at all — fail
  closed, same as an expired one (#109).
- The six `clikae burn` tests that bound a deliberately-wedged `find`/`stat`/
  `.git/HEAD` no longer skip on a machine without `timeout`/`gtimeout` — which
  is stock macOS, the platform they were written for. They go through
  `bounded_run` (`tests/bats/helpers/bounded.bash`), which keeps
  `timeout`/`gtimeout` as the preferred path and otherwise enforces the same
  ceiling in bash itself (own process group, sleep, kill the group). The
  left-behind scan's "scan budget exhausted" path and the EOF-delay fix also
  gained tests (#112).
- `clikae burn --json` reports `left_behind_kill_mode`: how the left-behind
  scan stopped a bounded git/`find` call that overran — `pgroup` (the call and
  everything it forked, the normal case) or `single-pid` on a platform that
  will not give the bounded child a process group of its own, where a
  grandchild can outlive the bound. That fallback path now has tests, including
  one that asserts the grandchild it leaves behind, so its cost is written down
  rather than assumed (#112).
- `clikae burn` says when its left-behind scan could not run at all instead of
  reporting an empty list. With no `git` on `$PATH` the scan used to return
  `left_behind: []` — the same output as "scanned everything, found nothing" —
  and print nothing. It now prints one line and sets
  `"left_behind_unavailable": "git-not-on-PATH"` in `--json` (the field is
  `null` whenever the scan did run) (#112).
- `clikae burn --json` now reports what the left-behind scan left out **by
  reason**, in `left_behind_truncation`: `repos_over_cap` (the 25-row display
  cap), `roots_budget_skipped`, `markers_budget_skipped`,
  `repos_budget_skipped` and `roots_discovery_timeout`. The single
  `left_behind_truncated` number mixed units — one skipped root might stand for
  forty repositories, one display-cap overflow is exactly one — so a consumer
  reading `4` could not tell what was missing. `left_behind_truncated` is still
  present, as the sum of all five, and is **deprecated**: it is kept for one
  release so existing consumers keep working (#112).
- `clikae burn`'s left-behind scan no longer reports a repository it could not
  read as clean. Each of the per-repo git calls (`symbolic-ref`, `rev-list
  --count`, `status --porcelain`) used to fall back to a default when it hit its
  5s ceiling, and `status`'s default is `dirty=0` — so a repository wedged on a
  dead NFS mount was indistinguishable from one with nothing in it. Such a row
  now carries `"git_timeout": true` and `"dirty": null` in `--json`, reads
  `dirty ? (git timed out)` on screen, and is always listed even when nothing
  else about it qualified (#112).
- The home board no longer leaves a `state/home-recent-truncated.<pid>` file
  behind every time its Resume list is truncated (or a board is killed
  mid-render). The "N sessions hidden as burn runs · list truncated" count now
  travels from the Resume scan to both renderers inside the board process
  itself, so nothing is written to disk for it at all, and two boards open on
  the same tank at once can't read each other's count (#113).
- `clikae burn agy` records its sessions under the same engine key every other
  part of clikae reads, `state/burn-sessions/antigravity/<tank>`, instead of
  `state/burn-sessions/agy/<tank>`. The old spelling meant each reader
  (the board's Resume list, its freshness check, `rename`, `remove`,
  `clikae clean`) had to translate it, and one that didn't silently stopped
  hiding agy burn runs. **Upgrading**: the first command you run moves an
  existing `agy/` directory onto `antigravity/`, renaming each tank's file
  when only the old one exists and merging line by line when both do. It
  keeps checking on every command (one directory test), so a burn that was
  already running under the old version when you upgraded is picked up too
  (#113).
- The codex and grok Resume rows only take a session's id from its
  rollout/session **name** when that name really ends in a uuid: eight, four,
  four, four and twelve hex digits. Before, any 36-character name with dashes
  in those positions counted (e.g. `…-notauuid-zzzz-zzzz-zzzz-zzzzzzzzzzzz`),
  so the board could offer that string as a session id. Anything else now
  falls back to the id recorded inside the file, the same id the board's index
  already used (#113).
- Four optional adapter hooks (`adapter_cwd_from_args`,
  `adapter_ephemeral_flags`, `adapter_mcp_config_file`,
  `adapter_tank_fingerprint`) no longer leak from one adapter to the next
  loaded in the same process — `clikae handoff <a> --to <b>` used to leave
  `a`'s definitions answering for `b`, so a capability gate that asks
  `declare -F` believed `b` supported what only `a` does. A test now compares
  every `adapter_*` definition under `lib/adapters/` against the loader's
  unset list, so the next hook added cannot go missing quietly (#62).
- Deleted antigravity's bulk `sid -> workspace` index and the plain-global
  cache built on it. Its only reader was a cwd filter the board no longer has
  (agy's index scope is a per-tank constant), so it had been a documented
  adapter hook with no caller anywhere in `lib/` or `bin/` (#62).
- The board's Resume index notices when a burn sidecar grows, so a burn no
  longer costs the Continue list a row permanently. The index's per-tank cap
  is widened by that tank's recorded burn count, but staleness was
  fingerprinted from transcripts only — and `clikae burn` records a session's
  id AFTER the engine exits, so the ordering it actually produces (transcript
  written, board rendered, id recorded) built the index at the narrower cap
  and then never disagreed with itself again. Measured: ten sessions plus one
  burn rendered nine rows, on that frame and on every later one, until
  `state/board` was deleted; with many burns indexed before their ids landed,
  the whole Continue block rendered empty with no truncation note. The tank's
  sidecar (both engine-name spellings — agy's lives under `agy`) is part of
  the freshness signal now, and a generation records the cap its rows were cut
  at so a rebuild re-cuts them from its own manifest — no transcript is
  re-read, and only the tank whose sidecar changed is touched (#62).
- The board's Resume index is built at the same per-tank widened cap
  `clikae home` asks with, so a tank full of burn one-shots no longer renders
  an EMPTY Continue list. Burn sessions are excluded AFTER the adapter
  answers, so an index cut to 10 rows handed the filter 10 rows to drop and
  nothing to promote: 195 burns newer than 50 human sessions showed no human
  row at all. The cap is widened by that tank's own sidecar count, under the
  same ceiling as the ask (#62, #93).
- The board's Resume index keys antigravity by TANK, not by the directory a
  session was started in. `workspace` in agy's own history is a constant on a
  real install, so a cwd-keyed index answered "no sessions" from every project
  directory — and because the index answers BEFORE the adapter's disk scan, it
  would have re-hidden the rows #93 had just made visible (#62, #34).
- A tank whose fuel dot said "full" while the account was out of fuel now says
  what is true. The board's rate-limit scan was bounded by a COUNT (the newest
  `CLIKAE_HOME_RECENT_MAX` transcripts per project directory) while the thing
  that count approximates — the rolling limit window — is a TIME, so a limit
  sitting in a session that had gone quiet behind a dozen newer neighbours was
  invisible, and `clikae burn` dispatched into a tank that had none left. Every
  transcript inside the window is scanned now, however many share a directory,
  in one batched read rather than one parser fork per file (#62).
- A project directory whose name is not ASCII no longer answers with a
  neighbouring directory's sessions. Board entries were named by folding every
  byte outside `[A-Za-z0-9._-]` to `_`, so two sibling directories of the same
  byte length — two Chinese characters is six bytes, and so is two others —
  shared one Resume list: one of them listed the other's sessions and the other
  listed none. The name is an injective escape now, and the list is grouped by
  the directory itself, so a name that two directories could still share reads
  as a miss rather than as someone else's sessions (#62).
- A second `clikae` reading the board while the first publishes no longer loses
  its Resume list. Snapshot generations resolve entries through their
  ancestors, and the per-publish GC protected only the chain the CURRENT
  generation walks — so a generation another process was still holding lost its
  oldest ancestors to a single further publish, and most of its sessions
  stopped resolving while it still existed and still read as fresh. The GC
  keeps whole chains now, not whole directories (#62).
- The antigravity workspace index clears what it loaded last and is namespaced
  by tank, so a long-lived board no longer accumulates one entry per session
  id it has ever seen, keeps answering for ids that have left `history.jsonl`,
  or lets one tank's index answer for another tank's identical id.
- A `stat` that fails on an individual transcript is no longer swallowed by
  the tree walk's blanket `2>/dev/null`. The one case that redirect existed
  for — an engine this tank has never used — is answered directly now.
- A transcript that changes PATH while keeping its session id — a codex
  rollout moved, a grok session directory renamed, an antigravity brain
  directory renamed, a claude session moved between project directories — no
  longer disappears from `clikae resume`. The rebuild classified it as both
  removed (old path) and changed (new path) and processed removals LAST, so
  the entry it had just written was deleted again. Removals are applied first
  now (#62).
- The home board's first (cold) render on a large tank is fast again: 5,000
  transcripts went from 35.6 s to well under 1 s, which is what #62's
  acceptance text asks for. The cost was never the tree walk — it was about
  four forks per FILE (two `cksum`s to name an entry, plus a rate-limit parse
  for every file inside the engine's window). The entry name is now computed
  without a process; claude's session id comes from the filename and codex's
  and grok's from ONE batched bounded read instead of one parse per file; and
  the rate-limit scan reads every transcript inside the engine's window in ONE
  batched pass instead of forking a parser per file (#62).
- A render that rebuilds a tank's board snapshot walks and stats that tank
  once, not twice: the freshness check hands its stat rows to the rebuild it
  triggers instead of both collecting their own (26 ms of a 127 ms rebuild at
  5,000 transcripts).
- A session id or project path containing non-ASCII characters (a Chinese or
  accented directory name) no longer drops out of `clikae resume` on macOS.
  The board snapshot's entry name was computed by two different engines whose
  idea of "one character" differs by platform and by locale, so the name
  written and the name looked up could disagree — a silent miss, with the
  transcript still on disk. One implementation now, run byte-wise on both
  sides.
- A tank with no transcripts at all — every freshly `clikae init`'d tank, and
  the first screen a new user sees — is no longer permanently stale. The
  publisher and the freshness check computed the snapshot fingerprint from two
  different byte streams that could only agree when the tank held at least one
  file, so an empty tank rebuilt and published a new generation on every
  frame, forever, 2.2x slower than doing nothing. There is one fingerprint
  function now and both sides call it (#62).
- The home board's per-tank snapshot generations no longer share inodes. A
  rebuild used to `cp -al` the previous generation's `sids/`/`recent/` entries
  and then write through those hard links, rewriting a generation the board
  was still reading from, and costing one `link()` per transcript PRESENT
  (5,001 at 5,000 files) on every rebuild. A generation now holds only the
  entries that changed in it plus a `parent` pointer; readers resolve an entry
  by walking that chain, which is bounded (it materialises a real copy before
  it can grow past 8) and which `clikae clean`'s sweep and the per-publish GC
  both now protect from keep-N (#62).
- `clikae init <engine> <name>` where that name is already taken by
  something that is not a directory — most often a **broken symlink**, whose
  target has been deleted — used to print `[ DONE ] Created tank` and then
  fail, leaving no tank and two contradictory lines. It now names what is in
  the way (and what the symlink points at) and fails once, before creating
  anything. `clikae init … --adopt` on a broken symlink says the same thing,
  instead of "No such directory" followed by a suggestion that could not
  work.
- Codex burn now detects a usage-limit line prefixed with codex's own
  `ERROR:` transport tag (captured stderr already reached the classifier
  merged with stdout before this fix — the anchor regex was the gap), and
  preserves the reset phrase in JSON and the dry marker, reporting dry with
  `--no-reroute` instead of a missing-artifact failure (#81, also #68).

  Round-3 review found the CR strip added to close round-2's P3-2 (a CRLF
  capture) turned the classifier's per-line loop O(n²) on a long unbroken
  line — an 8 MB capture went from 3s to 2107s on this host and 2266s on
  CI's own dedicated ubuntu runner, CPU-bound the whole time (an earlier
  "host contention" explanation for the same failing test was wrong; three
  independent measurements on unrelated hosts converge on the same
  quadratic curve). The classifier now strips every `\r` from the whole
  buffer with one `tr -d '\r'` and reads the matched line back out with
  `sed -n`, never a bash array or a per-line loop.

  Also restored: leading whitespace/tab tolerance ahead of the three named
  transport prefixes (`origin/main` allowed this; round-2's anchor rewrite
  dropped it, a coverage regression for an indented or tab-prefixed vendor
  line — the exact class of transport noise #81 was filed against,
  recurring in a new shape).

  A fresh artifact whose engine exited non-zero with no limit line in its
  reply now leaves an existing dry marker alone — the same treatment the
  limit-line arm already gets, and the same tank-with-fuel case dry_store's
  own header promises never to write a fresh marker for. This shipped in
  round-2 but was never written down here until now.

  Also: `_burn_redact_full`'s own redaction tool (`perl`) can fail to
  RUN at all on a needle list too large for its exec to accept (the #99
  shape, a >128 KiB `--prompt-file`) — this used to be silently read as
  "redacted to nothing" and reported as `"reason":"engine exited rc=N,
  output redacted"`, which implies redaction happened and found nothing
  worth keeping. It now says `output could not be redacted` instead,
  since nothing was redacted — the tool crashed. #99 itself (the
  underlying `Argument list too long`) is still open, tracked separately.

- `list_all_profiles` (the one enumerator `clikae tanks`, `burn`'s reroute, and
  `to`/`resume`'s `next_tank` all read) now requires a candidate's engine to be
  one an adapter or target actually recognises, and rejects dotdirs and
  lock/sidecar-suffixed names for a directory that predates the one-time
  adoption sweep above — a stray `hello.lock` sitting beside real tanks could
  be rerouted onto and burned a few minutes failing to log in, reported as an
  indistinguishable generic task failure. `burn`'s own agy reroute walker
  (`_agy_tank_names`) now routes through the same enumerator instead of
  globbing its slots directory a second time. Reroute exhaustion (every
  reachable tank dry or skipped) is now its own `reason: no-tank-available`
  with a distinct exit code (2, see Changed above) and `reset` set to the
  earliest parseable reset across the whole walk, both in prose and in
  `--json` (#61).
- `clikae settings apply <engine> <tank>` with an explicitly named directory
  that is not yet a tank now refuses (`Not a tank: …`) instead of writing
  `settings.json` into it — naming a bare directory used to be enough to seed
  it into existence as a permanent tank on the next walk (#61 round 2).
- The profile-store walk no longer dies with `links[@]: unbound variable` on
  bash 3.2 (every stock macOS) when a caller runs under `set -u` — which is
  what the `clikae cockpit` guard hook does — and an engine's directory holds
  only real tanks or only symlinked ones. bash 3.2 treats an empty array as
  unset, so one of the two lists the walk builds was always "unset" on a
  typical store (#61 round 6).
- A `.clikae-tank` marker that exists but cannot be READ (permissions, a
  changed owner, an ACL) no longer truncates the tank list. It used to print a
  raw `profile_store.sh: line …: Permission denied` and, in a caller running
  under `set -u` — which is what `clikae cockpit`'s PreToolUse hook is — abort
  the walk at that directory and return everything BEFORE it with exit code 0:
  a silently short list, and a refusal message claiming there was no idle tank
  while idle tanks sat in the store. Such a directory is now simply not a tank,
  said once in one warning line and never as a raw shell error (#61 round 6).
- The refusal `clikae cockpit`'s guard prints now names the reserve even when
  no cockpit is recorded at all; it used to print neither the reserve nor the
  "No idle tank in the reserve right now." line in that case (#61 round 6).
- The one-line "this store's tanks aren't adopted yet and the flag can't be
  written" warning is now deduplicated PER STORE. It was one boolean for the
  whole process tree, so a terminal warned about one read-only store then
  stayed silent about a second, unrelated one — a mounted or shared store
  whose answers were memory-only too, with nothing said about it (#61 round 6).
- `CLIKAE_ADOPT_READONLY` in the environment no longer stops clikae adopting a
  store. It was never a supported knob — it has one setter (the cockpit guard
  hook) and one reader — but it read like one, and any value at all, `0`
  included, made every command re-sweep the whole store while writing no
  marker and no flag and saying nothing, leaving the one-time adoption window
  open for good. It is now the internal `_CLIKAE_ADOPT_READONLY`, and only the
  exact value `1` turns it on (#61 round 6).
- `clikae cockpit --off` now removes the guard from a cockpit tank that is no
  longer enumerable — one whose `.clikae-tank` marker went missing or became
  unreadable (a restored backup, a sync tool). It used to sweep the same
  "what is a tank" list everything else reads, so such a tank was invisible to
  it: `--off` printed `cockpit: off`, exited 0, and cleared `state/cockpit`
  with the PreToolUse hook still installed and nothing left on disk naming it,
  so that tank went on refusing every in-session Agent spawn with no way to
  find out why. `--off` now unguards the tank the state file names directly,
  and sweeps every `settings.json` under the profile store that actually
  carries clikae's guard marker. When the recorded cockpit's directory is gone
  altogether it says so instead of clearing the record silently (#61 round 6).
- `doctor`, `board`, and `status` no longer re-walk the whole profile store
  once per adapter (`doctor` was ~20 full walks on one store via `scan_clis`'
  15-adapter fan-out); each now warms one per-process cache before rendering.
- `clikae resume <agy-sid>` now actually hands agy `--conversation <sid>`.
  `adapter_resume_args` built its argv with
  `printf '--conversation\n%s\n' "$sid"` — bash's `printf` builtin parses a
  leading `--conversation` as an unknown option (rc=2, no stdout), so the
  resume silently launched agy with no `--conversation` at all, opening a new
  conversation instead of the one asked for (#34).
- The home board's "Resume" rows for agy are no longer permanently empty in
  every real project directory. They used to filter by the session's recorded
  `workspace` matching `$PWD`, but every real agy install records the same
  `workspace` (`$HOME`) for every conversation regardless of where it actually
  ran, so that filter could never match outside `$HOME`. agy's Resume rows are
  now tank-scoped instead of directory-scoped: every session in every agy tank,
  newest first, capped board-wide by `CLIKAE_HOME_RECENT_MAX` like every other
  engine (#34).
- The home board's "Resume" rows no longer vanish when a tank holds more
  `clikae burn` sessions than the list is long. Burn sessions have been hidden
  from that list since #74, but each engine was asked for exactly
  `CLIKAE_HOME_RECENT_MAX` rows and cut to that *before* the filter ran — so
  ten-or-more burn one-shots newer than your real sessions left the filter
  nothing to show and the whole block disappeared. Every engine is now asked
  for `CLIKAE_HOME_RECENT_MAX` + *that tank's own* recorded burn sessions, so
  hidden rows give up their slots to real sessions instead of taking the list
  down with them. The guarantee has one bound, and the board states it rather
  than hiding it: the ask is capped at `CLIKAE_HOME_RECENT_SCAN_MAX`, which
  defaults to the burn sidecar's own cap (`CLIKAE_BURN_SIDECAR_CAP`, 2000), and
  if a tank cannot fill the list within that cap the Resume block says "N
  sessions hidden as burn runs · list truncated" and points at `clikae resume
  --all`. Affects claude, codex and agy alike; most visible on agy, whose rows
  became tank-scoped in the same release (#34).
- `clikae`'s codex and grok board rows read a session's id from the
  rollout/session **filename** instead of re-opening the file once per row —
  the same fact `clikae resume <id>` already used to go the other way. Only a
  name that does not carry a uuid falls back to the old read. Nothing visible
  changes; it is what makes the wider Resume ask above cost nothing (measured
  on a 1,000-session tank, ask 10 → 200: codex was +225…+373 ms and grok
  +917…+1056 ms before, both inside run-to-run noise after) (#34).
- Antigravity board rows and the resume picker prefer the conversation title
  from the CLI's summaries database (`conversation_summaries.db`), read via
  the optional `sqlite3` CLI, with opening-prompt fallback when the title or
  `sqlite3` is unavailable (#73).
- Expired reset evidence now shows yellow “reset passed · unverified” on the
  home board and a matching fuel note in `clikae status`. Burn can retry these
  tanks; a successful turn clears the caution, and retained evidence is never
  kept longer than 7 days regardless. A reset phrase's own timezone (including
  codex's) is always honored over the observer's; unknown reset wording keeps
  the existing dry behavior (#75).
- `clikae status`'s fuel-note lookup no longer re-scans every tank's
  transcripts once per rendered row (was O(n²) on tank count; #75 round 1).
- `clikae cockpit` round 1 (#63): `json_field_str` tolerates whitespace
  around a `:` (pretty-printed JSON silently went unmatched before); the
  guard now distinguishes "field absent" from "payload looks truncated or
  malformed" and fails open with a stderr note on the latter instead of
  refusing with a misleading reason; `--off` sweeps every tank and never
  aborts partway through a broken one, clearing the guard, state, and any
  live `--allow-agents` allowance regardless, and reports which tanks (if
  any) it couldn't clean up; `_settings_write_file` refuses to write empty
  content (a jq failure mid-pipeline used to silently blank a live
  settings.json) and caps backups at the newest 5 per tank; the prompt
  heuristic is widened (bare `commit`/`push`/`review`/`grade`/"run
  tests"/"make CI", plus a 1,500-character length tripwire) and documented
  as a tripwire, not a classifier; a large prompt was capped to its first 8
  KiB before the heuristic ran (superseded in round 2 below — that cap
  itself turned out to be unsafe); installing from a git checkout now warns
  that the guard's path isn't stable; `clikae cockpit` names a stale
  recorded tank instead of showing it as if nothing were wrong. Installing
  or removing the guard round-trips the tank's settings.json through jq
  (same mechanism as `clikae settings apply`): key order gets normalized
  and CRLF becomes LF, but content — a hand-written hooks block, any other
  key in the file — survives intact (also documented in `docs/usage.md` and
  `clikae cockpit --help`).
- `clikae cockpit` round 2 (#63, `REVIEW-cockpit63-r2.md`): round 1's fixed
  8 KiB window — `head -c`/`tail -c` slicing the RAW PAYLOAD before ever
  reading `tool_input.model`/`.prompt` — could land mid multi-byte UTF-8
  character (routine on a Chinese-language prompt) or mid JSON-escape, which
  silently blinded BOTH the prompt heuristic AND the 1,500-character length
  tripwire at once (`exit 0`, zero stderr), and separately could miss
  `model` entirely — wrongly refusing every model, haiku included — on a
  payload shape where `model` precedes a large `prompt` in `tool_input`.
  Fixed: `tool_name`/`model`/`prompt` are all read from the full payload
  (cost scales with payload size — no longer flat, see the hook's own
  docstring for measured numbers); only a copy of the prompt truncated to
  its first 8,192 CHARACTERS (sliced after JSON-decoding, under a locale
  pinned to `C.UTF-8`/`en_US.UTF-8`/`C` so the cut can't land mid-character)
  feeds the keyword heuristic, while the length tripwire reads the
  UNTRUNCATED decoded length. Also: the model check widened from an exact
  `opus`/`sonnet` match (silently missed every real API model id, e.g.
  `claude-sonnet-4-5-20250929`) to a family-prefix match; `clikae cockpit
  <tank>` (moving the role, not just `--off`) now sweeps past a broken OLD
  tank's settings.json instead of aborting the whole move.
  **Correction (round-4 review):** the 8,192-character truncated copy this
  entry describes is gone — round 3 (below) deleted it. The keyword
  heuristic now reads the full, untruncated `$prompt`, exactly like the
  length tripwire already did.

- `clikae cockpit` round 3 (#63, `REVIEW-cockpit63-r3.md`): the 8,192-
  character truncated copy round 2 introduced (above) turned out to be
  dead code — the search loop and its own length check already bounded
  what the heuristic could match, so the slice changed nothing about any
  classification (709 synthetic specimens, byte-for-byte identical verdicts
  with and without it) while still costing a full JSON-decode-and-slice on
  every call. Deleted; the heuristic now runs on the full decoded `$prompt`
  directly. Separately, `prompt` extraction (the expensive field — ~92% of
  a 1 MB payload's parse time) moved from unconditional to INSIDE the
  `opus|sonnet…)` model-match arm, so haiku/fable/every other model this
  guard is documented to leave untouched now pays close to nothing instead
  of the same cost as the model it actually inspects (measured ~3–4x faster
  on 200 kB–1 MB payloads; the protected opus/sonnet path is unchanged).
  Also: `gen_specimen.py`'s straddle generator now actually lands the CJK
  multi-byte boundary it claims to (was 50/100 before this round, 100/100
  after — see `REVIEW-cockpit63-r3.md` P3-3 for the count and round 4 below
  for what was still wrong with how it checked itself).

- `clikae cockpit` round 4 (#63, `REVIEW-cockpit63-r4.md`): moving the role
  used to write state (`_cockpit_state_write`) AFTER both guard writes
  (install the new tank, remove the old one). A state-write failure at that
  point — state file mode 444, or symlinked to an unwritable path, both
  reproduced — landed after the swap had already happened, leaving state
  pointing at the OLD tank while the OLD tank's guard was already gone and
  the NEW tank's guard was live and unrecorded; neither `clikae cockpit`
  (which only checks the named tank exists, never that it's armed) nor
  `clikae doctor` (no cockpit awareness at all) said anything. State is now
  written immediately after the new tank's guard is installed and BEFORE
  the old tank is touched, so a state-write failure can only ever leave the
  OLD cockpit exactly as it was; the new failure mode this introduces (the
  new tank's guard installed but unrecorded) is rolled back in the same
  step instead of being left as an unlisted stray. `clikae doctor` gained a
  cockpit line: it reads the recorded cockpit and reports, loudly, when the
  named tank doesn't actually carry the guard, or when some OTHER tank
  carries one. `gen_specimen.py`'s straddle self-check used to restate the
  same predicate its own search loop already used, so it could never fire —
  moving the boundary constant to 8193 made the corpus silently miss its
  target while the check stayed green; the check is now an independent
  computation of the same byte offset. `clikae burn`'s automatic reroute
  (picking another idle same-engine tank when the current one runs dry) had
  no cockpit awareness at all and could route dispatched work onto the
  cockpit tank itself if it happened to be idle with no interactive session
  attached; it now excludes the cockpit explicitly rather than relying on
  the live-session check to happen to cover it.

- `clikae cockpit` round 5 (#63, codex security review):
  - `clikae burn` refuses to launch on the recorded cockpit — the tank you
    name, a `--to` hop, agy's walk, or a symlink alias of the cockpit's
    directory — with the guard's own sentence, before any lock, `--fresh`
    deletion or engine start. Round 4 only covered automatic reroute; an
    explicit `clikae burn claude <cockpit>` ran to completion. This extends
    #63's in-session tripwire to the launch path. `--force-cockpit` is the
    operator override, and it says what it is doing on stderr.
  - Moving the role compares physical tank identity, not names: a
    destination whose directory is a symlink alias of the current cockpit
    (or whose settings.json is the same file) is refused as the same tank.
    Before, the move returned 0, recorded the alias, and removed the only
    guard from the shared settings.json.
  - The cockpit record is written atomically: a fresh file in the state
    directory, checked for every byte, renamed into place. A symlinked
    state file or state directory is refused before any guard is written.
    The new tank's guard is rolled back only when the record, re-read from
    disk, still names the old cockpit; otherwise it stays (over-guarded is
    the safe direction). Three reproductions (a real RLIMIT_FSIZE short
    write, SIGKILL after the old in-place truncation, a state path
    symlinked at the new tank's settings.json) each ended with an
    unguarded recorded cockpit or an empty record before. `clikae doctor`
    now scans for guards even when no cockpit is recorded, and names an
    unsafe or malformed state file.
  - A role transition (move, repair, `--off`) holds one `mkdir` lock in the
    state directory from reading the record to disarming the old tank;
    `clikae settings apply` holds the same lock while it writes. A second
    transition waits (`CLIKAE_SETTINGS_LOCK_WAIT_S`, default 20 s), then
    refuses. Before, two interleaved moves both returned 0 and left neither
    tank guarded. A lock whose holder died is named with its removal
    command, never broken silently; `clikae doctor` reports it.
  - The guard hook fails closed. A 65 KiB-and-up pretty-printed Agent call
    used to be allowed as "payload has no tool_input field": the presence
    test was `printf | grep -q`, and grep's early exit killed printf with
    SIGPIPE under pipefail. The test is a pattern match on the payload
    variable now, and every path that is not a decision about a readable
    call refuses (empty payload, no tool_name, no tool_input, malformed
    JSON, a missing library, an internal error). The escape hatches are
    read before the payload, so a refusal can always be lifted.
  - The guard hook parses the call with jq instead of a regex scan that
    decoded five escapes. Equivalent valid encodings of a refused call —
    `"\u0073onnet"`, `"\u0041gent"`, `"\u0072eview"`, an escaped letter in
    the `tool_input` key, trailing space/tab/CRLF — were allowed; each now
    refuses with the plain form's exact message. Surrogate pairs count as
    one character for the length tripwire, `tool_input.model` is read by
    path (a `model` key elsewhere no longer stands in for it), and anything
    that is not exactly one JSON object is refused. `json_field_str`, whose
    only caller was the hook, is removed.
  - Model ids: Bedrock, Vertex and `[1m]` spellings are placed in their
    family, and an id the guard does not recognise is checked like
    opus/sonnet instead of allowed with no output. A refusal names the id
    as unrecognised; a pass prints one line saying so.
  - The hook command in settings.json is stored shell-quoted. An install
    under a path with a space split there when Claude Code ran it (exit
    127, non-blocking: every spawn allowed). An older unquoted entry is
    repaired on the next `clikae cockpit <tank>`.
  - settings.json writers (the cockpit guard, `clikae settings apply`)
    resolve the tank directory once and read the file once, through a
    no-follow snapshot; the JSON parse and the `.clikae.bak.*` backup both
    come from that snapshot. Swapping settings.json for a symlink between
    the read and the backup used to copy the link's target into the backup.
    A directory swapped in at the destination is refused instead of
    receiving the file. Read-only callers (doctor, `--check`, `--dry-run`)
    make no snapshot.
- `clikae handoff` reads each engine's own transcript shape via a new optional
  `adapter_handoff_extract` adapter hook (claude, codex, grok implement it;
  an adapter without one falls back to the previous claude-shaped grep, so
  third-party adapters keep working). codex's rollout records a turn as
  either an `event_msg` (payload.type `user_message`/`agent_message`) or a
  "response item" with an array `content`, and grok's `chat_history.jsonl`
  has no `role` key at all — none of those matched under the old
  claude-only extraction, so a dry codex/grok tank's brief carried metadata
  only. Also fixes a `set -eo pipefail` bug where a raw brief's metadata line
  (`sessionId`, `gitBranch`, …) silently killed the whole command on any
  transcript missing a claude-only field — which was every codex/grok
  transcript, so `clikae handoff codex`/`grok` produced no output at all
  before this fix, not just a thin one (#33).

### Added

- **Tap the top or bottom of a pane to page its history — off by default
  (`@clikae_touch_pages`, #108).** #88 gave a touch terminal the swipe; this
  gives it the page. With `set -g @clikae_touch_pages on`, a tap in the top
  three rows of a pane pages the history back one screen (entering copy-mode
  if needed) and a tap in the bottom three rows pages forward, returning to
  the live view once there is nothing newer to page into — the same ending a
  tap in copy-mode already had. A tap between the bands is still an ordinary
  click, and so is a bottom-band tap on a live pane. `@clikae_touch_pages_rows`
  (default 3) sets the band height; on a short pane the bands are narrowed so
  a middle row always survives, because a touch device has no second button
  and nowhere to click is unrecoverable. Both options take `set -g` and
  `set -p` like #88's, and only `on`/`1`/`yes`/`true` (any case) enable the
  feature: it re-purposes a click that currently reaches the program, so an
  unreadable value leaves today's behaviour alone. The decision lives in the
  **same** `MouseUp1Pane` handler as the swipe (displacement first, then zone,
  then leave it alone) — two bindings on one key is not a design, tmux keeps
  the last one and the loser fails silently. `@clikae_touch_scroll off` does
  not disable paging; the two gate independently. Measured against a real tmux
  3.4 server on tmux's own `#{scroll_position}`; a physical iPhone run, and
  a-Shell's own selection/OSC 52 copy path, remain unverified (see
  `docs/EXPECTATIONS.md`).
- `clikae watch github [--org <org>] [--interval <dur>] [--once] [--since <ts>]`
  — a second source under `watch` (alongside the existing dry-tank watcher):
  polls GitHub's search API for every issue/PR update in an org — including
  replies on issues YOU opened — and turns each new one into
  a wake line (`github <org>/<repo>#<n> opened|comment|review|activity|mention
  by <login>: <title>`; `mention` when a fetched comment/review's own text
  @-mentions you, checked locally from the timeline lookup already made for
  actor resolution — no separate `mentions:<self>` search query), printed
  live and appended as flat JSON to
  `$CLIKAE_HOME/logs/watch-github-<org>/events.jsonl` for a durable trail. The
  actual wake a cron job or Stop hook calling `--once` consumes: every poll
  finding ≥1 new event writes a burn-status-shaped `status.json` to
  `$HOME/.clikae/logs/watch-github-<org>-<epoch>/` — burn's own directory
  layout, so `clikae wait watch-github-<org>-<epoch>` (the run_id printed
  inside the file) or `clikae wait --latest watch-github-<org>` (no epoch
  needed — see below) resolves and blocks on it exactly like a burn.
  Self-exclusion is per EVENT ACTOR, checked against `issues/<n>/timeline`
  for any issue/PR already seen before (bounded to 50 such lookups/poll,
  oldest-unseen-first, stopped early under GitHub's own rate limit; a
  candidate past that bound is still reported, as `by unknown`, never
  dropped) — never against who opened the issue, so a collaborator's reply
  on your own issue reaches you. Each query paginates ASCENDING (oldest
  unseen first) — a cursor + capped seen-file de-dupe by (repo, issue
  number, updated timestamp); a poll cut short by the 5-page/query cap pins
  the cursor to the EXACT last row it actually read (no lag — an earlier
  version of this entry claimed the cursor lagged 300s behind the newest
  row seen, to absorb GitHub search's own indexing delay; that lag was
  itself a permanent-stall bug — any 300-second window holding ≥500 rows
  pinned the cursor back inside the very page a poll had just re-read,
  forever, on a busy-enough org, fixed 2026-09-14 fix-round-4 review), and
  the NEXT poll continues exactly there, so a backlog drains in bounded
  polls ("truncated: continuing next poll" — and it does), unless ≥500
  updates share one exact `updated_at` second, which the 5-page cap can
  never read past (see docs/usage.md, Known limits). The 300s indexing-lag margin is instead bought
  by a separate, bounded "tail sweep": once every 5 polls, or right after a
  truncated one, one or more requests, oldest-first, re-read a window below
  the cursor and deliver anything the main query may have missed while
  still indexing, without ever touching the cursor itself — a window still
  not fully covered within the same 5-page/100-per-page budget the main
  query uses is reported "lag window truncated" and dropped rather than
  read further, so this too can never stall. (An earlier version
  of this entry had the sweep use a FIXED 300s window regardless of
  spacing — that only ever covered the gap between sweeps when
  `--interval <= 60s`; the 10m default never met it, so 45 of every 50
  minutes had no re-read of the indexing-lag margin at all, and a `--once`
  poll from cron never knew `--interval` to begin with. Fixed 2026-09-14
  fix-round-5 review: the schedule (every 5 polls / after truncation) is
  unchanged, but the window became the real wall-clock gap between the two
  most recent polls times how many polls elapsed since the last sweep —
  measured every poll and persisted beside the cursor, so cron's `--once`
  is covered without needing to be told an interval, and a live loop's own
  back-off widens the next estimate for free. An every-poll schedule was
  tried first and reverted: it collided with the canned-response-by-
  call-number `gh` test stub, which cannot tell a sweep's own search call
  from the next poll's main query. That multiplication assumed every one
  of those polls was as evenly spaced as the single most recent one —
  false the instant a live loop's own back-off recovers, which resets its
  interval in one step, not a gradual climb-down, so the short
  post-recovery gap got multiplied into a window narrower than the real
  elapsed span, silently losing a row with rc=0 and no warning. Fixed
  2026-09-14 fix-round-6 review: the window is now `now - <the epoch the
  last sweep actually completed at>`, persisted beside the cursor and read
  back directly — measured, not inferred from any poll's own gap. A `0`
  (the sentinel a `date` failure's own fallback writes) or a future value
  in either that epoch or `.lastrun`'s own now reads as "missing", never
  as a real span to subtract `now` from. The same round also fixed the
  sweep's own read direction — it re-read the window NEWEST-first, so a
  busy org's own already-seen recent activity filled the one page before
  ever reaching the window's older rows, where the most overdue
  late-indexed ones sit (late rows are spread across the whole window, so
  a truncated sweep can still miss newer ones); it now reads oldest-first, paginating within the
  main query's own 5-page budget, and reports "lag window truncated" only
  when that budget is actually exhausted. `review_requested` — added to the
  set of event types allowed to supply the `mention`-detecting body text in
  fix-round-5, reasoned to "possibly carry a body" — never carries one;
  left in that list, a review-request event with an earlier commented
  event on the same page still picked up the COMMENT's body and
  misattributed its @-mention to whoever requested the review, reopening
  the exact fix-round-5 bug one whitelist entry at a time. Removed
  (2026-09-14 fix-round-6 review, P2-3). That measured window still had no
  overlap with the previous sweep: a row updated just before a sweep but
  indexed just after it sat behind an active org's cursor AND just below
  the next sweep's lower bound, lost for good (11 of 40 rows at
  `--interval 60` with a 4-minute index lag). Fixed 2026-09-14 fix-round-7
  review, P2-1: the window is now `now - <the epoch the last sweep
  STARTED at> + 300s`, so consecutive sweeps overlap by a fixed 300s.
  The same round stopped the day-based log retention in `clikae burn`/
  `clikae clean`, and the 200-run count cap, from deleting an org's
  durable `watch-github-<org>/events.jsonl` directory: only directories
  holding a run's `status.json` are swept, and each poll touches the
  durable directory.)
  On a genuine rate limit (429, a 403
  the response attributes to it, or a 5xx) the interval backs off ×2 up to
  1h from a 60s floor; any OTHER 403 (missing scope, SAML) or a 404 is
  permanent — retried once, then reported, never backed off. No daemon, no
  tmux window of its own — a foreground loop (Ctrl-C to stop) or a one-shot
  poll (#46).
- `clikae wait` gains `--latest <prefix>`: resolves to the newest (by mtime)
  run directory under `$HOME/.clikae/logs` whose name starts with `<prefix>`
  and already has a `status.json` — for a caller (like `watch github` above)
  that knows a run's prefix but not the epoch suffix a not-yet-finished poll
  will pick. Composes with plain targets and `--any`/`--all`/`--timeout`
  normally (#46).
- `clikae cockpit <tank>` marks the tank that STEERS — the coordinating
  session that dispatches build/review lanes to worker tanks with `clikae
  burn` instead of spawning them in its own context (which spends the
  cockpit's own weekly budget on work meant for a worker; broke for real
  2026-09-10). Installs a PreToolUse hook (`lib/hooks/cockpit-guard.sh`) on
  that one tank's settings.json that refuses an in-session `Agent` spawn
  whose model is missing, or opus/sonnet with a prompt that reads as a
  build/review lane (worktree, a git commit/push, REVIEWER/adversarial
  review, a test run) — naming the current idle reserve and the exact `burn`
  shape to use instead. Moving the role removes the hook from the old tank
  and installs it on the new one (`--off` removes it everywhere); a human's
  own hooks on that tank are identified by marker and never touched. Escape
  hatch for "burn the cockpit tank tonight": `CLIKAE_COCKPIT_ALLOW_AGENTS=1`,
  or a timed `clikae cockpit --allow-agents <dur>`. The settings.json edit
  rides #76/#85's write mechanism (union merge, backup, atomic rename) rather
  than a one-off jq edit (#63).
- The tmux status row now answers the three questions the old one did not: how
  to get back here, how much fuel is left, whether anything is red. It reads
  `clikae resume <8 chars> | 5h 42% . 7d 65% | !2` with the clock at the right
  edge, and the window list, the truncated pane title and the date are gone
  (#77). The reconnect command is a real command: `clikae resume` now resolves
  a unique session-id prefix (case-insensitively, and an ambiguous match's
  candidate list caps at 10 with a count for the rest) and refuses an
  ambiguous one with the candidates listed. Fuel comes from #72's usage cache
  only -- the row never calls a vendor, and falls back to the board's
  dry/no-reading glyph when there is no cached reading; a reading between 1h
  and 24h old now carries a `. Nh ago` suffix instead of rendering identically
  to a fresh one, and percentages clamp to 0-100 so a corrupt cache cannot
  blow the row's width. `!N` counts tanks the live catchers marked dry and
  burn lanes whose writer died before reaching a terminal state; it is not
  drawn at all when N is 0. A `running` lane whose pid cannot be read at all
  (a torn write) counts too: the writer always records one, so an unreadable
  pid is itself evidence of a lane that stopped without finishing. A lane whose pid is dead is red however long it
  ran (its `updated_at` is the attempt's start, not a heartbeat) -- dead
  meaning gone from the process table, not merely un-signalable, since
  `kill -0` fails identically for a pid that belongs to another user -- and leaves
  the count once that stamp is older than the burn log retention (7 days, the
  same knob that removes the file), so it can neither hide nor pin red
  forever on a host that never runs `clikae burn` again. A dry marker whose
  timestamp cannot be read is expired, not fresh forever -- on the board, on
  the row, and in burn's own "is this tank dry" verdict. Readable is a SHAPE
  test and nothing else: all digits, 9 or 10 of them. A truncated or doubled
  write is usually still a NUMBER (one extra digit dates to the year 5138), and
  length is what catches it. The reader's own clock deliberately takes no part
  in that judgement, because expiring is what DELETES the file: a reader whose
  clock sits behind the writer's (an RTC fast at boot and corrected backwards,
  a VM snapshot restore, suspend/resume) would otherwise destroy a marker
  written seconds ago, sending burn back into a rate-limited tank and taking
  the vendor's reset phrase with it. A stamp in the future is therefore read as
  a clock that moved, aged as if recorded now, and KEPT; and when `date` cannot
  answer at all the verdict is `unknown` -- still dry, still counted on the
  row, still on disk. Width is a yield
  ladder with a fixed order, because three parts of the row are
  variable-width, not one: the `ssh <host> -t ` prefix goes first (dropped
  whole, never cut -- half a hostname is not a command), then the fuel age
  suffix, then the tank name elided from the middle (`aver...name`, floor 8
  columns, `validate_name` caps a tank name's character set and not its
  length), then the engine word, and last the fuel segment entirely. The alert
  count and the clock are never cut: at 80 columns what is guaranteed is the
  whole `!N`, the whole clock, and at least 8 columns of the tank name, and
  below 80 the arithmetic floor is `26 + the alert count's digits` (27 / 28 /
  29 for one / two / three digits). Columns that a later rung frees go back to
  the tank name, so a name is never elided while it would fit. Cost is a
  function of how many run directories are on the host, not of load: about
  0.10-0.13 ms per run directory on top of a fixed ~13 ms (an earlier draft of
  this entry said "14 ms per redraw idle, up to 24 ms under load", which
  measures the machine's noise rather than this row's input).

  Round-1 fix review (2026-09-14) found the "fork-free" JSON field reader
  (`burn_status_fieldv`) was O(n^2), not O(n): a bash parameter-expansion
  prefix-strip that retries its glob at every byte offset -- measured 1,910 ms
  at 64 KB, didn't finish in 90s at 1 MB. A single `[[ =~ ]]` regex match
  replaces it, still fork-free and linear: 2-3 ms at 64 KB, 32-34 ms at 1 MB.
  (The round-2 review corrected why it mattered: burn never writes objects
  that size. `reason` is capped at 200 bytes and real status files are ~366
  bytes, so the change removes an unpredictable cost, not a live one.) Also fixed
  that round: `dry_store_peekv` forked once per dry marker (now flat
  regardless of marker count); the PR description's claim that `!N` counted
  "CI-red seen by the Stop hook" was false and has been corrected (that
  source remains an intentionally documented gap, not a shipped one).
- Versioned Claude permissions template and `clikae settings apply` with union
  merges, backups, `--check`, and `--dry-run`. New Claude tanks receive the
  template unless `--no-template` or `CLIKAE_NO_PERMISSIONS_TEMPLATE=1` is
  set; doctor reports missing rules per tank. A missing template or missing
  `jq` degrades instead of failing `init` (#76).
- Touch scrolling for click-pair swipes in tmux (a-Shell over ssh): swipe up
  to read history, swipe down toward live output, and tap to leave copy-mode.
  `@clikae_touch_scroll` disables it; `@clikae_touch_scroll_lines` sets speed
  (default 2). Desktop wheel and drag bindings are unchanged.
- Failed `clikae burn` runs report Git work left behind in cwd/`--add-dir`
  repositories, recent files, and a push hint; `--json` includes `left_behind`
  without pushing or changing repository state (#84). Round-2 review of #87:
  every git call in the scan (not just its file-list `find`) is now bounded,
  plus a 10s global scan budget; the 25-repo cap ranks unpushed commits
  ahead of file mtime and its push hint prints even past the cap; nested
  repos at any depth are discovered and files attribute to the innermost
  repo; `--json` gains `left_behind_truncated`. Round-3 review of #87: the
  per-call 5s bound now actually catches a hung git call on real bash 3.2
  (`command git` defeated it there — `$!` was a subshell, not git); the
  global scan budget now covers repo discovery too, not just the per-repo
  loop, and a repo whose discovery hangs is counted rather than dropped
  silently; a failed `--json` burn's stdout no longer waits an extra ~5s
  for an orphaned watchdog to release its held-open fd. Round-4 review of
  #87: round-3's own discovery-timeout fix had a regression — a bounded
  discovery `find` that is merely slow-but-finite (not hung) forced the
  whole scan budget to read as exhausted, making the burn's own cwd/`--add-dir`
  repo (the one #84 exists to report on) vanish from the list; a timed-out
  discovery `find` now counts as one honest "more" instead. `BURN_LB_GIT`
  is resolved with `type -P`, not `command -v`, which returned a shadowing
  shell function's bare name instead of a path when the caller had
  `export -f`'d one named `git`. Round-5 review of #87: the per-call bound
  now kills the bounded command's whole PROCESS GROUP — `find`'s own
  `-exec` forks, so killing `find` alone left a `stat` running that held
  the scan's output open and could hang `burn` indefinitely with no rows
  and no JSON at all; "did this time out" is decided by the watchdog
  instead of by an integer `$SECONDS` comparison that reported phantom
  timeouts for commands that finished in time; a discovery `find` that
  hits its own ceiling now says "discovery timed out", not "scan budget
  exhausted"; and `$PWD`/`--add-dir` are resolved before any `find` runs,
  so a repo already discovered at the budget boundary is reported instead
  of dropped. Round-6 review of #87: the kill that aims at a process group
  now verifies the VALUE it is handed, not just the platform's capability
  (`kill -- -0` is the caller's own group — burn plus the shell that
  launched it); Ctrl-C reaches the scan again (`set -m` had put the child
  in a group the terminal's SIGINT never visits, so a cancelled scan kept
  reading the disk for the rest of its bound); the TERM->KILL escalation
  reaches the whole group instead of dying with the direct child, so a
  grandchild that ignores TERM is no longer left running; each repo's
  file-list scan gets its own temp file, so a writer that outlived one
  repo's bound can no longer land its rows — and its mtime, and with it
  the ranking — in the NEXT repo's report; the 137/143 fallback is narrowed
  to the case its own comment described (no mark could be written) and uses
  a millisecond clock where one exists, instead of reporting an
  externally-killed command as a timeout; and the watchdog's kill mark
  comes from `mktemp` rather than a predictable /tmp path. Everything those
  rounds deliberately left unfixed is now tracked in #112 rather than in
  review notes.
- An idle Claude tank whose access token has lapsed now reads
  `source:"expired"` with `reason:"expired-token"` instead of a flat
  `"unknown"` — the vendor's 401/403 is observed (curl still runs `--fail`;
  only the HTTP status is captured), and "expired" needs a refresh token in
  the credentials, so a tank that genuinely needs a login still reads
  `unknown`/`no-credentials`. `reason` gains `unparseable` (a 200 that is not
  one usable reading); `network` now means only transport and server
  failures. An expired reading is cached for at most 60 seconds, not the
  TTL. `clikae usage` text says `⏳ token expired — run a session or
  'clikae usage --wake <tank>'` (the board: `⏳ expired · usage --wake
  <tank>`, sized to its gutter), and `clikae usage --wake <tank>`
  runs one trivial prompt through `clikae burn` (cockpit gate,
  running-burn lock and 60s bound unchanged; `--force-cockpit` for the
  cockpit) and re-reads with no cache (#107).
- `clikae usage [engine] [tank] [--json] [--fresh]` reports Claude's OAuth
  usage windows and Codex's own `rate_limits` evidence (read from its
  rollout transcripts — no `codex` process runs for this), cached for 120
  seconds (`CLIKAE_USAGE_TTL`); `source` is `"vendor"`, `"transcript"`, or
  `"unknown"`. The board shows cached percentages; the tank a burn is told
  to launch is always the one that runs, never silently substituted —
  headroom preference only orders which tank a *dry* burn reroutes to next.
  The board never calls the vendor itself; burn does, but only off its own
  hot path — once for the tank it just ran, at run end, and, on a dry tank,
  up to `_BURN_REROUTE_REFRESH_CAP` (3) calls spent on the reroute
  candidates a first ranking off the on-disk cache says could actually win
  (never once per candidate: a 20-tank fleet costs 3 calls, not 20, and
  fewer if a refresh verifies a 0% window and stops the loop), never
  before launching. Unavailable readings retain transcript fallbacks (#72;
  round-1 review: named-tank launch, honest codex `source`, board redraw
  fork removed; round-2 review: the two burn-time refreshes above (nothing
  had ever refreshed the cache before), the board shows a stale-but-recent
  reading with its age instead of hiding it, a reset instant already past
  reads as 0% used rather than a stale percentage, and intra-tier ordering
  is window_pct first, weekly_pct only the tie-break; round-3 review: the
  Keychain read's own timeout warning is no longer swallowed, the reroute's
  live vendor calls are capped so a growing fleet has a bounded wall-clock
  cost, and a real bash 3.2 interpreter (not just a grep for known
  constructs) gates every shipped file in CI; round-4 review: that round-3
  cap spent its live-verify budget on candidates by listing order, before
  ranking existed — so the calls could land on tanks that could never win
  while the tank that DID win was the one candidate left unverified with a
  stale, flattering on-disk reading. Candidates are now ranked FIRST on
  whatever's already known, and the live budget is spent only on the
  candidates that ranking says could win; a stale-but-recent on-disk
  reading still counts (up to a new 15-minute age ceiling — past it it's
  "unknown", never a flattering stale percentage), and a same-account
  sibling can no longer burn a second refresh slot on the same real quota).
- `clikae burn` guards every headless claude run against sub-agent delegation:
  `--disallowedTools Agent,Task` is appended to print-mode argv that carries no
  tools flag of its own (both the composed recipe and the raw `--` form, and
  again after a cross-engine reroute), and `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0`
  is exported unless already set. A lane that delegated to a background agent
  used to be terminated after 600 s with nothing on disk.
- `clikae resume`'s picker and the home board's Continue list now hide headless one-shot sessions (`clikae burn`) by default, so neither is cluttered with "ghost" transcripts. Use `clikae resume --all` or press `a` in the interactive picker to reveal them (labelled as `[burn]`). Burn's sidecar (which session belongs to which run) is attributed only when proven — never a guess — and is now pruned by `clikae clean` and carried/removed by `clikae rename`/`clikae remove` like the rest of a tank's state. (#74)
- `clikae burn agy --json`'s `run_id` field is now the run's id (a string) instead of always `null`, matching every other engine's `--json` output. It is informational only — not a wait handle; `status.json` still keys on `burn_id` for that. (#74 round-1 P3-4)
- `clikae burn --permission <acceptEdits|auto>` selects Claude's headless
  permission mode while preserving the default argv. codex and agy have no
  equivalent flag and keep their existing flags, reporting the degradation for
  either value now (not just `auto`). grok ships its own `--permission-mode`
  but clikae does not map `--permission` onto it, so a grok burn always runs
  under grok's fixed mode — round-1 review caught `--permission acceptEdits`
  running silently on grok under a different mode (`bypassPermissions`); it
  now says so (#60).
- tmux guard shim: `lib/shims/tmux` refuses a bare `kill-server` (no `-S`/`-L`)
  or `kill-session` (no `-t`) while `$TMUX` is inherited — the shape that took
  down a live server twice (2026-09-10, 2026-09-13) — rc 86, naming the socket
  and the legal form; never refuses anything when `$TMUX` is unset. clikae
  wraps the pane's own start command with `env PATH=<shim dir>:...` in the
  one place a session is created (`tmux_spawn_session`, `lib/core/tmux.sh`) —
  that reaches the pane's real process regardless of what tmux does with its
  session environment tables, so every session clikae launches (and
  everything that session forks) inherits it for free — no copy, no
  settings.json. `clikae doctor` reads that pane process's own environment
  and reports a live session whose `PATH` does not start with the shim
  directory (#97).

  Review round 2 hardened it further: the shim's own cycle counter no
  longer leaks into a spawned pane's environment through an intermediate
  wrapper script; the refusal scan now reads `-S`/`-L`/`-t`/`-a` per
  `\;`-separated segment instead of once over the whole argv (closing three
  more disposable-server-killing bypasses); the hop ceiling that stops two
  guards leapfrogging forever no longer depends on `head` being resolvable
  through the PATH it is validating; and `doctor`'s macOS pane-path probe
  reads the last `PATH=` token instead of the first and no longer aborts
  the whole report under `set -eo pipefail` on an ordinary race.

  Review round 3: an empty `-t` no longer counts as naming a session —
  `kill-session -t ''` (what `-t "$SESS"` becomes with `$SESS` unset) let
  tmux pick a session itself and killed the other one, or the whole server
  when only one existed; it is now refused like a bare `kill-session`. The
  shim's hop counter is now bound to the process that set it (`<pid>:<n>`),
  so a copy frozen into a tmux server no longer makes every `new-window`,
  split or wake pane on it skip the next tmux wrapper — host guard
  included — on its first call.
  `clikae doctor` no longer reports a session it could not read (pane
  already gone, `list-panes` failing, environment unreadable) as "not
  first on PATH" with advice to restart the tank; it prints "unknown,
  could not verify" for those instead.

### Changed

- Home board transcript discovery and usage census now run at session boundaries,
  with atomic per-file reading caches and bounded recent-session snapshots, and
  self-heal inline at render time when a tank's snapshot is missing or stale
  (a launch that never passed through a session boundary — `clikae alias`,
  `clikae env`, a `.app` bundle — no longer leaves Resume permanently empty or
  fuel readings frozen). `CLIKAE_HOME_TIMING=1` reports section timings on
  stderr. `clikae clean` now also sweeps old board snapshot generations and
  orphaned reading-cache entries.

## [0.29.0] — 2026-09-11

### Added

- **codex tanks now get a real fuel light — not just a dry marker.** codex's
  `/status` reports "5h limit: … N% left (resets …)" and "Weekly limit: … N%
  left (resets …)" proactively, whether or not anything is exhausted, but
  `clikae burn codex … --json` always printed `"reset": null` on a healthy
  run and the board showed codex the same `·`/○ no-reading dot claude and agy
  never see. Wired to codex's OWN `rate_limits` object, which every codex
  session — headless `codex exec` included — persists into a `token_count`
  event in its rollout transcript, already resolved by the server to a
  percentage and an absolute reset epoch (cheaper and more reliable than
  parsing the rendered progress bar). `limit_codex_status`
  (lib/core/limit.sh) reads it, `clikae burn --json`'s `"reset"` field now
  carries the tighter of the 5h/weekly windows' own reset text — clikae's own
  rendered text, not the vendor's verbatim words, since codex's rate_limits
  hands over a number and an epoch, not a sentence — and `clikae tanks`/`home`
  shows a real red/yellow/green dot with both windows in the note. A window
  whose own `resets_at` has already passed is treated as refilled (100% left,
  no reset shown), never as its last stale percentage, so a tank read hours
  after its own reset shows green again instead of a red light that quietly
  expired. No data is ever read as "primary=5h/secondary=weekly" by
  position — each window is labelled by its own length, since a real
  free-tier account reported a 30-day window in `primary` with `secondary`
  always null. The board's redraw path reads a small per-tank cache instead
  of re-scanning the rollout store on every keypress. Documented in
  docs/DESIGN-board-fuel-dots.md. claude's own reset path is untouched.
- **Every `burn` now writes one machine-readable status file, updated at every
  transition.** A cockpit judging a burn's outcome used to grep the burn log
  for "ran dry" / "[ FAIL ]" and got false alarms from a task's own PROMPT
  containing either phrase. `~/.clikae/logs/burn-<pid>/status.json` carries
  the same fields as `--json`'s result object plus `state`
  (running/waiting-reset/done/dry/fail/infra), `started_at`/`updated_at`,
  `pid`, and `log` —
  written whether or not `--json` was passed, and readable from a different
  process. Documented as a contract in docs/orchestration.md (#41). An
  EXIT/INT/TERM/HUP trap, installed right after the first `running` write,
  guarantees the file never gets stuck saying `running` after the burn is
  actually gone — every early argument-validation failure and an unclean
  kill alike now leave it in a terminal `fail`, never live-forever `running`
  (2026-09-09 round-1 review, P1-1).
- `memory share --adopt <dir>` imports existing Claude markdown memory by copy,
  preserving topic collisions and merging source indexes. First-share discovery
  offers imports interactively or prints actionable warnings unattended (#49).

- **`clikae wait <run_id|status-file>... [--any|--all] [--timeout <s>]`** —
  blocks until one (`--any`, the default) or every (`--all`) named burn
  reaches a terminal state, reading #41's status files instead of a
  hand-rolled `until [ -e DONE ]; do sleep 60; done` plus a log grep. Prints
  each finished burn's status object as one JSON line, in the order it
  finishes (#37). A `running` (or `--wait-for-reset`'s `waiting-reset`)
  status whose recorded pid is no longer alive is treated as a terminal,
  `fail`-equivalent outcome (shown as the synthetic state `stale`, never
  written to disk) instead of hanging until `--timeout` — a dead burn can
  otherwise leave nothing to ever change its file (2026-09-09 round-1
  review, P1-1). Exit code is `0` only when the REQUESTED condition is
  actually met — `--any`: at least one target `done`; `--all`: every target
  `done`; `2` when none are `done` and every one that finished is `dry`
  (under `--all`, only when EVERY target is `dry`); `1` otherwise, including
  a `done`+`dry`/`fail` mix under `--all` and a `--timeout` expiring (always
  `1`, in both modes, even if some other target was already `done` —
  2026-09-09 round-1 review, P1-3/P2-3, fixing a doc/code contradiction
  where `--all` returned `0` on ANY done target regardless of the others).
  `--timeout` now accepts the same duration grammar `--wait-for-reset` does
  (`20m`, `30m`, `90s`, or a bare integer of seconds — both documented
  examples use a duration directly and previously failed on first try),
  resolving a target waits up to `$CLIKAE_WAIT_RESOLVE_TIMEOUT_S` seconds
  (default `10`) for its status file to appear instead of refusing
  instantly (the documented `clikae burn … --json & clikae wait "burn-$!"`
  composition otherwise loses that startup race every time), and `--json`'s
  own per-attempt `run_id` (e.g. `codex-T1-burn-28186`) is now itself a valid
  `wait` target, resolved to the top-level status file it was derived from
  (2026-09-09 round-1 review, P1-4a/P1-4b/P2-5). `stale` — the synthetic
  terminal state a dead-pid `running`/`waiting-reset` row is read as — is
  now listed in `clikae wait --help` too, not just docs/orchestration.md
  (2026-09-09 round-2 review, P3-3).

- **`burn` refuses to start on a tank that already has a burn running on it,
  and the reroute walk skips a busy tank instead of colliding with it.**
  Starting a second burn on the same tank used to duplicate the Live row's
  tmux session name. Detection reads #41's status files (a `running` state
  whose pid is still alive), never tmux session names. `--allow-active` —
  which already meant "let this burn use a tank in active use" — opts out of
  both the refusal and the reroute skip (#40). Liveness now also cross-checks
  the marker's `started_at` against the recorded pid's own process-start time
  (falling back to its command line actually being a `clikae` invocation
  where that can't be read/parsed) — a crashed/`SIGKILL`ed burn's pid can be
  recycled onto an unrelated process within the retention window, which used
  to refuse that tank FOREVER for a reason nobody could see (2026-09-09
  round-1 review, P2-1). The busy-check-then-`running`-write is now wrapped
  in a per-tank lock, closing the window where two `clikae burn` processes
  started together could both pass the check before either had written
  `running` (P2-4). agy's own separate reroute walk (`_agy_burn`,
  sequential-hop only — one global Keychain account) now calls the same busy
  check too; it never had, which was the worst engine to miss it on since agy
  structurally cannot run two tanks at once (2026-09-09 round-1 review,
  P2-2). The lock's dead-holder reclaim went through two more broken shapes
  before landing: reading "the holder is dead" and then deleting a lock
  directory in two unsynchronized statements let two contenders interleave
  (round 1); `mv`-ing the stale directory aside "atomically" instead
  measurably made it WORSE, since a same-directory `mv` VACATES the
  rendezvous path — exactly what another contender's plain `mkdir` is
  waiting for (round 2). Round 3 replaces the whole shape: the lock is now a
  **symlink** (`ln -s "<pid>:<started_at>" <path>`, one atomic syscall that
  carries the holder's identity from the instant it exists — no pid-less
  window to have a grace period for), and every REMOVAL of it — a stale
  reclaim, or an owner's own release — happens only under a second,
  short-lived mutex, re-verifying the current link before acting on it
  rather than trusting an earlier, unsynchronized read (2026-09-09 round-3
  review, R3-P1-1/R3-P1-2/R3-P2-1). Round 3's own mutex was itself a
  `mkdir`-ed directory with its pid written in a separate statement right
  after — the same claim-then-identify race one function up, which left a
  process killed mid-claim's mutex permanently unreapable (disabling the
  tank it guarded) and let a stale reaper destroy a live holder's mutex on
  a check-then-act. Round 4 makes the mutex a symlink too, reaped only by
  renaming it to a private, unique name first and verifying what was
  actually caught before ever deleting it — restoring a mistakenly evicted
  live holder by RE-CREATING its entry with `ln -s`, not by moving the
  graveyard copy back (`mv -n` onto an existing symlink destination
  silently clobbers it on this system's `/bin/mv` (BSD); `ln -s` fails
  EEXIST on conflict identically on every vendor, with no `-n`-style switch
  to get inconsistently implemented — against another SYMLINK; round 8
  found the other half of this: against a DIRECTORY it does not fail at
  all, it nests INSIDE it, and round 9 stopped trusting its exit code as
  proof either claim or restore landed, verifying both by `readlink`
  instead) (2026-09-10 round-4 review,
  R4-P1-1/R4-P1-2/R4-P1-3). Round 5 also hardens the mutex's own liveness
  test, which used a bare `kill -0` where the lock proper
  already used the pid+`started_at` marker check — a pid recycled onto a
  dead mutex holder's number wedged it, and the tank it guards, for the
  recycler's entire lifetime; it now reuses `_burn_pid_matches_marker`
  itself, with a negative age (a `started_at` ahead of `now`, from a clock
  step in either direction) clamped instead of read as "not due yet"
  (2026-09-10 round-5 review, R5-P1-1/R5-P2-1/R5-P2-2). A signal landing
  while a burn already held the reclaim mutex (inside its own reclaim path)
  used to make its own release trap try to re-acquire a mutex it already
  held — the mutex's liveness check correctly sees its own live pid and
  refuses to evict it, so the release spun its full retry budget, then did
  so AGAIN when the signal handler's own `exit` triggered the EXIT trap
  (measured: 18-19s to exit, the mutex leaked for that long). One variable
  now records which mutex this process currently holds, so a trap firing
  inside that window acts directly instead of trying to reacquire it
  (R5-P2-3); separately, the loop's "mutex is busy" retry had no backoff at
  all — only the neighboring "holder is live" branch slept — so every burn
  blocked on a tank recovering from a signal spun at ~79% of a core for the
  whole timeout, the other half of round 4's P2-2 (R5-P2-4). **The residual
  is not zero, and is written down rather than implied away** (numbers
  corrected by round 9, see below): the mutex is
  not mathematically exclusive — a reaper that loses the race between its
  own read and its `mv` can evict a live holder and fail to restore it (the
  path having been reclaimed a third time in the interim), leaving two
  processes inside the removal critical section at once. **This originally
  claimed "0 violations in 300 real trials … a rhythm no real caller
  produces" — round 9 found both halves false**, but for a different
  reason than this mutex's own race: `clikae clean` (an ordinary real
  caller, not a hammer) racing three real `clikae burn`s found 6
  violations in 130 real trials, traced to a SEPARATE bug one level up —
  the tank LOCK's own reap (`_burn_tank_lock_acquire`/
  `_clean_tank_lock_gc`) was still a bare readlink-decide-then-`rm -f`,
  never given this mutex's own mv-then-classify discipline. Fixed in round
  9 by a shared helper, `_burn_tank_lock_reap_verified`, applying the
  identical discipline to the lock (R9-P1-1, see below); the mutex's own
  bounded residual described in this paragraph was not independently
  re-measured after that fix. **Round 10 re-ran the same arm on the fixed
  build (`da975fc`): 0 violations in 100 trials (300 real `clikae burn`,
  500 real `clikae clean`, 142 engines)**, with the witness validated on
  the same fixture at 12 violations / 10 trials when
  `_burn_tank_lock_acquire` is neutralised. A pre-round-9 build, run as a
  paired control at the same load, also produced 0/50 — at this machine's
  load (2.6–6.9 on 8 cores, against round 9's own 7–58) the wild arm alone
  is not sensitive enough to separate the two builds; what separates them
  is the deterministic rendezvous at each of the two `mv`-then-classify
  call sites: 0/5 destroyed on HEAD vs 5/5 on the control. The cost, on the rare miss, is bounded and self-healing:
  one extra live holder for the duration of one critical section, caught by
  the tank lock's own owner-only release; worst case is two burns briefly
  on one tank (#40), never data loss (2026-09-10 round-5 review, R5-P1-3).
  **`clikae clean`'s GC called every
  successful reap "its reclaim mutex is busy right now" and needed two
  passes to converge** — `_burn_reclaim_mutex_try` returns `1` both when it
  refuses a live holder and when it just reaped a dead one, and the GC read
  both as "busy"; it now re-tests the path after a `1`, so a reap in this
  pass claims the now-vacant lock instead of waiting for the next `clean`
  (2026-09-10 round-7 review, R7-P2-1). **A foreign symlink-to-directory left at the `.lock.reclaim`
  path was permanently un-reapable** — `[ -d "$reclaim_link" ]` dereferences
  before any `-L` check, so a symlink resolving to a real directory ran the
  legacy-directory branch (below) against the TARGET's own `pid` file
  forever; guarded with the same `! -L` check the lock itself has had since
  round 4, plus a second guard evicting the foreign symlink outright before
  a claim attempt could nest INSIDE the foreign directory instead of
  failing EEXIST (measured rc=0 on both GNU coreutils' `ln` and BSD
  `/bin/ln` — `ln`'s documented destination-is-a-directory handling, not a
  vendor quirk) (2026-09-10 round-7 review, R7-P2-2). **Round 8 found both
  of that legacy-directory branch's own removal sites unverified in turn**
  — the fixed sibling arm's `[ -L "$grave" ]` restore trusted `ln -s`'s
  exit code as proof a live holder's caught claim landed back at the mutex
  path, when the same commit's own new guard had just proven `ln -s`
  returns `rc=0` without doing anything whenever the destination
  dereferences to a directory: `restored it` printed 10/10 while the claim
  was created as junk inside a foreign directory and the only copy was
  deleted (R8-P1-1); and the *second* guard added for R7-P2-2 removed the
  mutex path with a bare `rm -f`, no re-test, no mutex, and no output at
  all — a live claim landing in its two-statement window was deleted in
  total silence, 5/5 (R8-P1-2). **Both are closed by deleting the
  legacy-directory reclaim branch and its mtime-fallback helper entirely,
  not patching either removal site a fifth time (moot with it: R8-P2-2,
  an empty-identity guard the branch grew this round that mislabeled its
  own ordinary pid-less reap as "a different legacy identity" and leaked
  a graveyard on every one, 50/50)**: this PR never shipped,
  so no released clikae ever created a directory-shaped reclaim mutex, and
  the branch's population — the mixed-version scenario it existed to
  humor — was always empty. What replaces it, the sibling non-directory
  branch, and both of R7-P2-2's guards is ONE rule: a mutex path that is
  not a symlink whose target is plain data (a directory, a symlink to one,
  or a plain file) is never touched by any reap or claim attempt — `try`
  refuses loudly, names the path, and — because the condition never
  self-heals — refuses TERMINALLY rather than backing off (see Round 9
  below), counted under its own `foreign-mutex` reason; `clikae clean`
  reports the same reason on the same shapes and never removes them either
  (no `--force` path in this PR). Nothing is ever restored and nothing
  non-symlink is ever removed, closing R8-P1-1 and R8-P1-2 by construction.
  The one remaining restore site (a live holder's fresh symlink claim
  caught racing the age-based eviction of a stale mutex symlink) now
  verifies the same way: `readlink` the path after `ln -s`, not its exit
  code, and keep the graveyard copy on a mismatch instead of discarding the
  only surviving copy of a live claim (2026-09-11, KITT ruling on the round-8
  review, R8-P1-1/R8-P1-2). **The
  structural pin asserting no bare, unguarded remover exists had a
  mutation check that only proved its pinned line-number list changes
  when the file gets one line longer** — a pure comment satisfied it, and
  a real, unguarded `rm -rf "$reclaim_dir"` inside the lock's own acquire
  loop left the pinned set byte-identical; rewritten to parse actual
  command lines with comments stripped, assert each remover's enclosing
  function is in an allow-list that holds the mutex or names a graveyard,
  and to prove itself on both mutations — the comment (still green) and
  the real bare `rm -rf` (now red) (2026-09-10 round-7 review, R7-P2-4).
  **Round 8 found that rewrite immune to a real remover too: pinning the
  SET of allow-listed function names, not the multiset of removal sites
  inside them, left a SECOND bare `rm -f "$lock"` inside an
  already-allow-listed function byte-identical to baseline, and the
  pattern still lacked the `reclaim_link` spelling — a fifth removal
  variable this round's own foreign-mutex work touched** — both of the
  review's committed mutations left the allow-list green (R8-P2-1). Pinned
  by occurrence count per function
  (a second remover in an already-covered function now changes the
  multiset) and widened to the fifth spelling; a pure comment is still
  immune (2026-09-11, KITT ruling on the round-8 review, R8-P2-1).
  **Round 9 found four things the round-8 rewrite still had wrong, and
  closes them (2026-09-11 round-9 review, R9-P1-1/R9-P1-2/R9-P2-1/R9-P2-2).**
  A reclaim mutex path occupied by anything clikae did not write there
  itself — a directory, a symlink resolving to one, a regular file, a
  fifo, a socket — is now refused rather than reaped. Every reclaim mutex
  clikae creates is a symlink whose target is data (`<pid>:<started_at>`)
  and therefore never resolves to anything, so "the path resolves to
  something" is a complete and sufficient test for a foreign object
  (`_burn_reclaim_mutex_is_foreign` is now exactly `[ -e "$1" ]` — the
  shipped three-condition version let a symlink resolving to an existing
  **non-directory** through, and it was deleted rather than refused,
  measured on a regular file, a symlink chain to one, and `/dev/null`:
  R9-P2-1). The reaper applies it before any removal is considered: it
  names the path, reports the refusal under its own `foreign-mutex` reason
  in the burn's status file and in `clikae clean`'s GC output, and removes
  nothing. Because the condition never self-heals, the refusal is now
  TERMINAL, not a backing-off retry: the old shape looped with no sleep at
  two of its three call sites once the refusal became permanent, measured
  at 9.79s of CPU (≈89% of a core) and 49,151 duplicate refusal lines in
  one 10s burn; `_burn_tank_lock_acquire` now returns a distinct code and
  exits the acquisition loop immediately, once, and `cmd_burn` writes
  `foreign-mutex: <path>` into the status file's reason instead of the
  generic busy-timeout text (R9-P1-2/R9-P2-3). Recovery is still to remove
  the object by hand and retry; there is no `--force` path in this PR.
  Both places that CLAIM a path with `ln -s` (the reclaim mutex's own, and
  the tank lock's own) now verify the claim landed by `readlink`, the same
  way the restore already does — `ln -s`'s own exit code is `rc=0` without
  creating anything at the destination when it resolves to a directory
  that arrived in the check-then-act window (R9-P2-2). Separately, every
  removal of the per-tank lock itself now uses the same rename-then-
  classify discipline as the mutex that guards it, through a new shared
  helper (`_burn_tank_lock_reap_verified`): the reclaim mutex serialises
  removers of the lock but cannot serialise claimants, so a reaper that
  decided a lock was stale and then removed the *path* — rather than the
  *entry it verified* — could delete a live burn's fresh claim landing in
  the fork-sized window `_burn_pid_matches_marker`'s own `ps`/`date` calls
  open up; measured as 6 genuine engine overlaps in 130 real trials with
  `clikae clean` racing `clikae burn` (R9-P1-1, see the residual note
  above for the numbers this replaces).

  **Round 10 found the PR's own documented recovery path was dead exactly
  when it was needed, a second graveyard family with no sweeper, and two
  stale documentation sentences (2026-09-12 round-10 review, R10-P1-1/
  R10-P2-1/R10-P2-2).** `clikae clean`'s tmux-lock GC (`_clean_tmux_gc`)
  probed each ephemeral lock with a bare `flock -n …; rc=$?` /
  `lockf -k -t 0 …; rc=$?` under `bin/clikae`'s `set -eo pipefail` — the
  same shape R9-P1-1 fixed at `cmd_burn`'s own acquire call, just never
  grepped for elsewhere. A genuinely-held ephemeral lock (any `clikae
  burn`'s tmux wrapper holds one for its whole run) made the probe exit
  non-zero, which errexit read as `_clean_tmux_gc` failing outright:
  `clikae clean` died there with rc=75 (lockf) or rc=1 (flock) and ZERO
  output, and `_clean_scrollback_gc`/`_clean_tank_lock_gc` — this PR's own
  stated recovery path for everything above — never ran, precisely while a
  burn in flight is the moment most likely to have left something to
  clean. Both probes now use `rc=0; cmd || rc=$?`, and a busy lock prints
  one line naming it instead of failing silently (R10-P1-1). Separately,
  the lock family's own restore-failure grave (`tank-busy-*.lock.stale.*`,
  `_burn_tank_lock_reap_verified`'s "could NOT restore" branch — the only
  surviving copy of a live claim) had no sweeper anywhere: `clean.sh`'s
  graveyard loop matched only the mutex family's `*.lock.reclaim.stale.*`
  glob, while its own comment claimed to cover "every graveyard." Both
  globs are now swept the same way, and the comment says so (R10-P2-1).
  And two sentences — one in this file, one in docs/orchestration.md —
  still claimed in the present tense that a foreign-mutex refusal "backs
  off exactly like an ordinary busy mutex," the exact behavior R9-P1-2
  reversed into a terminal refusal a few dozen lines earlier in the same
  file; both now say so (R10-P2-2). Clause (a) itself re-verified clean on
  the fixed build: 0 violations in 100 trials (see the residual note
  above), and the deterministic rendezvous at both `mv`-then-classify
  sites held 0/5 destroyed vs 5/5 on a paired pre-R9 control. Also fixed
  in the same round: the lock's own reap call was safe only because its
  one caller happened to shield it under `|| rc=$?`, now guarded directly
  (R10-P3-1); a claim that loses the race into an arriving foreign
  directory left a stray symlink inside it uncleaned, now removed by name
  (R10-P3-2); the CLAIM's readlink-verify had only a text-grepping
  structural test guarding it, now joined by a behavioral test that drives
  the actual race through a PATH-level `ln` substitution (R10-P3-3); both
  reapers' restore/no-restore messages could print an
  empty pid or overclaim "live" for an identity they never re-verified,
  now reporting the raw caught identity instead (R10-P3-4); both graves'
  names gained a wall-clock timestamp alongside `$$.$RANDOM`, shrinking
  the collision window between a deliberately-kept grave and a later
  pid-recycled process (R10-P3-5); the residual paragraph above now
  carries these Round 10 numbers inline instead of leaving only the
  pre-fix 6/130 for a reader to mistake for the current state (R10-P3-6);
  and a 50-trial campaign that kept
  state found residual litter in 27/50 trials — almost entirely ordinary
  mutex-family graves, at a rate a pre-round-9 control build also showed
  (28/50), fully removed by one subsequent `clikae clean` run — self-
  healing that R10-P1-1 now makes reachable in practice (R10-P3-7).

  **A `SIGKILL`ed burn denies its own tank for up to
  ~30 seconds before self-healing** — `SIGKILL` cannot be trapped, so the
  lock and its mutex are left exactly as they were, and every burn tried
  against that tank is refused until the mutex's own 30s stale rule
  reaches it (measured ~30s total, consistent across rounds 5 and 6).
  Mutual exclusion is never broken, but the refusal used to claim
  *"another clikae burn is mid-check on it right now"* even here, where
  there is no other burn — it now names both the ordinary busy case and
  this self-healing one, since the timeout alone can't tell them apart
  (2026-09-10 round-6 review, R6-P2-4). **Separately, and not fixed by
  this or any lock change: a `SIGKILL`ed burn also orphans its engine
  subprocess**, which keeps running on the tank after `burn_tank_busy`
  (keyed on the burn's own, now-dead pid) lets the next burn straight in
  — reproduced directly, and confirmed as the entire explanation for the
  one seeded-wreckage arm that shows any #40 violation at all in the real
  `clikae burn` trial suite (0/50 with the orphan drained before the next
  wave, 50/50 with it left running). Documented, not addressed here: the
  lock's job is serializing who gets to start a burn, not supervising a
  process it does not own the lifetime of (2026-09-10 round-6 review,
  R6-P2-5).
  A trap scoped to the
  check-and-write releases the lock — and, if a signal lands before the
  section's own write, now also records a terminal `fail` — on every exit
  out of that section including a signal (2026-09-09 round-2/round-3
  reviews, P2-1/R3-P3-1). A refusal here (the lock timing out, or losing the
  busy check) now writes a terminal `fail` (reason starting `busy:`) before
  returning, so the documented `clikae burn … & clikae wait "burn-$!"`
  composition reads an immediate `fail` instead of stalling the resolve
  window on a status file that was never coming (2026-09-09 round-2 review,
  P3-1).

- **`clikae burn ... --wait-for-reset <dur>`** (`30m`, `2h`, `90s`, or a bare
  integer of seconds) — when a tank runs dry and the vendor's own reset
  phrase resolves to an instant within `<dur>`, sleep to it and re-fire the
  SAME tank instead of rerouting or Stopping under `--no-reroute`. A reset
  further out than `<dur>`, or one that doesn't parse, falls through to the
  existing reroute-or-stop behaviour unchanged (#38). While sleeping, the
  status file says the non-terminal `waiting-reset` (with the target epoch in
  the new `reset_at` field), not a terminal `dry` — so `wait` and
  `burn_tank_busy` (#40/#41) both read this tank as still working, not
  abandoned, for the whole window; on wake the reset is re-checked (not
  blindly trusted) before re-firing, bounded to the original window
  (2026-09-09 round-1 review, P1-2).

- **`clikae clean` now also sweeps dead-holder tank locks.** Nothing ever
  swept `~/.clikae/state/tank-busy-*` — a tank nobody `burn`s again keeps a
  dead holder's lock (and, before round 4's reclaim-mutex fix, could keep a
  wedged reclaim mutex) on disk forever, since `_burn_tank_lock_acquire`
  only reclaims when something calls it again for that exact tank. Same
  test as the existing tmux/scrollback GCs: the recorded pid's liveness,
  never the file's age (2026-09-10 round-4 review, R4-P3-2 / R3-P3-3
  before it). **Round 5 review found this GC removed the lock with NO
  mutex at all** — the one invariant this whole design rests on
  ("the link can only disappear while the reclaim mutex is held") had a
  second, unguarded remover the moment this GC shipped: measured 5/5
  deterministic violations of a real `_burn_tank_lock_acquire`, already
  past its own under-mutex re-verify and about to remove a lock it
  correctly judged stale, racing this GC — a fresh contender's legitimate
  claim lands on the path GC vacated, then the original holder's now-stale
  `rm` deletes that fresh claim too, leaving two burns on one tank (#40).
  The GC now takes the reclaim mutex first, re-verifies under it, and
  SKIPS the tank — never waits — when the mutex is busy (a real acquire or
  release is genuinely mid check-and-act on it right now); its own removal
  of the reclaim mutex itself is now `_burn_reclaim_mutex_try`'s
  reap-with-verify, not a bare `kill -0` + `rm -f` (a third, weaker
  liveness rule for the same object). `clikae clean` also now skips any
  tank whose own status file (#41) says a burn is `running` or
  `waiting-reset`, independent of what the lock symlink itself reads as
  (2026-09-10 round-5 review, R5-P1-2).

### Changed

- **`wait` joined `burn`/`init`/etc. in `__clikae_is_reserved`.** A tank can
  still be created and named `wait` (`clikae init codex wait` still
  succeeds), but it is then unreachable by its bare name — `clikae wait`
  always dispatches to the `wait` subcommand — the same tradeoff `burn`'s
  own reservation already made, for the same reason: it names a top-level
  `clikae` subcommand (2026-09-09 round-3 review, R3-P3-5 / 2026-09-10
  round-4 review, R4-P3-1).

### Fixed

- **Codex burns reject a non-git cwd before creating state (#66).** Put the
  repository first in `--add-dir`, or opt in with `--codex-skip-git-check`.
  The check now also re-fires when a dry tank's reroute lands on codex from a
  different engine — it used to run only against the engine named on the
  command line, so a reroute INTO codex skipped it entirely and let codex
  itself reject the cwd a tank later (round-1 review, P1-1). A cwd that
  doesn't exist at all now says so, instead of the git message (P3-2), and
  `--codex-skip-git-check` on a non-codex engine or a raw-argv command now
  warns that it has no effect there rather than staying silent (P3-1).
  Fast engine failures with stderr now report its trimmed first line (up to
  200 bytes, UTF-8 safe) as the JSON reason — sanitized so ANSI color codes
  and other control bytes can't produce invalid JSON, and truncated on a
  whole UTF-8 character boundary regardless of the caller's locale (round-1
  review, P2-1/P2-2). The sanitizer only replaces control bytes and strips
  ANSI escapes now; it no longer collapses legitimate runs of spaces in an
  otherwise-clean stderr line (round-2 review, P3-3).

- **The Live section named the wrong session when two ran on one tank.** Two
  live sessions on the same tank (a bare one and a resumed one, say) each
  showed the tank's most recently active transcript's title — identical on
  both rows, because the title was resolved per TANK, never per WINDOW.
  `clikae resume`, the board's own "resume" row, and a hand-typed `clikae
  claude x -- --resume <sid>` / `-r <sid>` now all stamp the tmux session they
  start with the exact id they're resuming (`@clikae_session_id`, and a
  mirrored `~/.clikae/state/<session>.session_id`), read straight out of the
  engine's own argv rather than an environment variable. For claude, a bare
  "start fresh" launch is stamped too: claude accepts a caller-chosen session
  id up front (`--session-id <uuid>`), so clikae mints one and hands it to the
  engine before it ever runs — but only when the launch's argv carries no
  resume/continue signal of its own (a bare `-r`/`--resume` — the picker —
  `-c`/`--continue`, `--fork-session`, or a hand-typed `--session-id`);
  claude rejects `--session-id` alongside `--continue`/`--resume` unless
  `--fork-session` is also given, so appending it unconditionally would make
  every one of those real launch shapes refuse to start. codex and
  antigravity expose no equivalent flag, so a window running either still
  falls back to a guess when it has no recorded identity.

  A tank's guess now excludes every sid ANY other live window on that tank has
  already claimed — a real stamp, or another window's own guess, reserved in
  session order before any row is drawn — so a stamped row and a bare
  neighbour resolve to two DIFFERENT titles even once both have real
  transcripts on disk, not just when the stamped one happens to still look
  newest. A tank with a single live session renders byte-identical to before
  whenever its title resolves the same way it always did — no recorded
  identity, or a stamp pointing at the same transcript the old tank-newest
  guess would have chosen. When the stamp points somewhere else — the
  routine case after `clikae resume`, or when a `clikae burn` has written
  into the same tank+directory since — the row now shows its own session's
  title instead of the tank's newest; that difference IS the fix, so it is
  not byte-identical there and is not meant to be. A
  lone session can also gain a `?` when its own stamp is independently
  stale (see below), and a tank with no transcript at all on disk now
  renders the tank's own name where an earlier version rendered a literal
  empty title — an incidental fix to a pre-existing gap (R4-P3-1), not new
  behaviour this round set out to add. Two fully bare sessions on the same
  tank — genuinely nothing recorded to tell them apart — still fall back to
  a marked guess (`?`), honestly, rather than one being presented as fact. A
  guess whose entire exclusion-aware candidate pool has already been
  claimed by other rows on the tank now falls back to the tank's own newest
  transcript with no exclusion (an honest, possibly-duplicate guess) — the
  same tank-name fallback applies when there is nothing on disk at all yet,
  rather than rendering a blank title.

  A stamp that has gone stale is now detected only by evidence about that
  EXACT session — never by what anything else on the tank is doing: its own
  transcript file is gone (deleted, moved, or a session id minted at launch
  whose engine never got the chance to write it), or its own engine process
  has stopped running while the tmux session outlives it (a `wake` watcher
  window can keep a session on the board after its engine's own window has
  already closed on its own). An earlier version of this check instead
  treated "a newer transcript in the stamped session's own directory that
  nothing else on the board claims" as proof the session had moved on (meant
  to catch `/clear`) — but that signature is identical to a `clikae burn`, an
  `--ephemeral` run, or an already-ended neighbour writing into the same tank
  and directory, none of which appear on the live board and so none of which
  are ever "claimed" there either. One `clikae burn` running alongside a
  resumed, exactly-identified session was enough to swap that session's own
  title for the burn's. That check has been removed rather than narrowed:
  there was no signal in it that was actually about the stamped sid. One
  consequence is honestly documented, not hidden: `/clear` (or a fork) makes
  the engine start writing a brand-new transcript under a brand-new id while
  the OLD stamp just sits there, and today clikae has no reliable way to tell
  that case apart from a busy neighbour's own transcript — the row keeps
  showing the pre-`/clear` title until the transcript is actually gone or the
  engine process actually stops. The `?` marker itself is applied AFTER the
  title is truncated to fit the row, not before, so a long guessed title can
  no longer silently swallow it. It also no longer doubles up on a title that
  already ends in a literal `?` — one trailing `?` is the marker in that
  case, not two. `CLIKAE_LAUNCH_SID`, the exported environment
  variable an earlier round of this fix threaded the resumed id through, is
  gone entirely — it was never unset, so a tmux server born under it handed
  the variable to every session that server spawned afterwards, occasionally
  stamping an unrelated bare launch with a foreign session id. `clikae clean`
  now also sweeps `~/.clikae/state/<session>.session_id` files whose tmux
  session is gone, matching what it already did for orphaned `.scrollback`
  files.

  Whether a session's own engine is still running is now decided by window
  NAME and pane state, never by numeric window position: "is there a window
  that is not the `wake` watcher and whose pane isn't dead" — the same test
  `tmux_sess_has_engine` (`lib/core/tmux.sh`) already uses correctly
  elsewhere in this codebase. Tmux window index `0` used to stand in for
  "the engine's window", but that index is the tmux USER's own `base-index`
  setting (a session option read from their `~/.tmux.conf` at server
  start), never clikae's to assume — on a `base-index 1` machine, every
  exactly-identified row's engine window sat at index 1, so the old check
  found no window 0 on a perfectly healthy session and marked it stale. The
  pane-state half is new too: a user who has turned on tmux's
  `remain-on-exit` gets a window that lingers after its process exits, and
  that window's `#{pane_dead}` — not its existence — is now what's checked.
  (A live window of the user's own, opened by hand inside the same session,
  is still read as "something's there" either way — an honest miss, never a
  false alarm on a session that is actually fine.)
- `clikae app` restores the target terminal icon on every build, including
  `--force`, and re-seals the bundle (#50). Missing icons fall back gracefully.
- **`clikae init` and `clikae solo --off` no longer hang on a real terminal.**
  Both self-invoke `memory share`, which since --adopt (#49) could reach an
  adoption prompt that read from the same terminal while its own output had
  been redirected away — a black screen, forever. That prompt (and the
  cross-account confirmation) now checks that stdout is a terminal too, not
  just stdin (#49).
- `memory share` no longer aborts entirely when one file in the tank's own
  memory can't be read while seeding — it's skipped and reported, and the rest
  still copies (#49).
- A failed `--adopt` no longer leaves a half-copied store that looks seeded to
  the next `share`. The whole copy is staged first and moved into place only
  once it fully succeeds (#49).
- `--adopt` now copies the files a source's index links to — subdirectories,
  non-markdown attachments — not just top-level markdown, and reports any
  index entry that still doesn't resolve afterward (#49).
- The `MEMORY.md` merged in by an adopt is now forced to `0600`, matching the
  topic files it merges alongside (#49).
- `--adopt` now validates that the source's index is actually readable and its
  directory listable *before* creating anything inside the store. Previously,
  an unreadable source `MEMORY.md` could still leave topic files copied and an
  orphan `## Adopted from <source>` heading with nothing under it — which
  permanently blocked ever merging that source's real index, since the
  heading alone reads as "already adopted" (#49).
- A symlinked memory file is now followed (its target's content copied in)
  instead of being silently skipped by both `memory share` seeding and
  `--adopt` — `find -type f` never matched it and never said so. A dangling
  symlink is still skipped, but now reported by name (#49).
- `--adopt <dir>` now resolves the adopt directory itself before listing it,
  not just the files under it. `find` never descends into an operand that is
  ITSELF a symlink, so a memory directory reached through a symlink (memory
  kept in iCloud, a bare symlink pointing at it) copied zero files, merged
  the source index anyway, and printed a green `[ DONE ]`. Adoption now also
  refuses outright — rather than reporting success — if it ends up copying
  zero files from a non-empty source (#49).
- That zero-copy refusal had its own bug: it counted a genuinely dangling
  symlink (target doesn't exist) the same as a symlinked subdirectory `find`
  can't descend into (target exists, but isn't reachable), so a single stale
  link anywhere in an otherwise-inline source was enough to fail the whole
  `--adopt` and leave the tank isolated — contradicting the "dangling is
  skipped and reported, never fatal" rule two entries up. A dangling link no
  longer counts toward that refusal; it is still skipped and named (#49).
- A signal that killed `--adopt` mid-copy (Ctrl-C, a closed terminal, a killed
  session) used to leave its staging directory behind forever: it staged
  *inside* the store with no `trap`, and `ls -A` can't tell that leftover
  dotdir apart from real content — the next `share` on the same group read
  "store non-empty" and silently skipped seeding the joiner's own memory in,
  printing a clean `[ DONE ]` over a Soul that held nothing at all. Staging
  now lives next to the store instead of inside it, a `trap` frees it on a
  signal too, and the seed gate itself ignores dotfiles/dot-directories (so
  residue from an older build can't fool it either) and sweeps any stale
  `.adopt.*` it finds — in both the current and an older build's staging
  location — naming what it swept (#49).
- That signal trap cleaned up but never ended the process: bash resumes the
  interrupted copy loop right after a trap handler returns, so a signal
  mid-`--adopt` deleted the staging directory the loop was still using, let
  the copy silently continue into a freshly recreated one, and could still
  reach a green `[ DONE ]` over a Soul missing an unknown number of files —
  or misreport the resulting move failure as a same-name collision that
  never happened. `--adopt` now exits with the conventional 128+signal status
  (130/143/129) on INT/TERM/HUP, matching every other trap in this codebase,
  instead of resuming (#49).
- `--adopt`'s move-into-place step now tells a genuine same-name collision
  apart from any other reason `ln` could fail (most notably `EXDEV`, when the
  store is a symlink onto a different filesystem): the latter used to be
  misreported as "keeping existing" for every file and still end in
  `[ DONE ]` with zero files actually adopted. It now fails loudly instead,
  naming both the staging and store paths, and cleans up before returning (#49).
- The previous fix only covered a signal landing during the COPY-into-staging
  phase. The separate MOVE-into-store phase right after it — where `ln` links
  each staged file into the real store — had no rollback at all: a signal
  there (or a hard `ln` failure partway through) left every file already
  linked permanently in the store, real markdown rather than a dotfile, so
  the seed gate's dotfile-skipping fix (`_memory_store_has_content`) couldn't
  see it either — the next ordinary `share` read "store has content" and
  silently skipped seeding, ending in a green `[ DONE ]` over an unindexed,
  un-seeded Soul. The move loop now records every destination it actually
  links in a manifest kept outside the staging directory, and both the
  signal traps and a hard move failure unlink exactly those before removing
  staging — never anything that was already in the store. A hard move
  failure also no longer claims "Nothing was adopted" once some files had
  already landed; it reports how many were rolled back (#49).
- Re-sharing an already-shared tank now also sweeps stale `.adopt.*` staging
  first, not just a tank's first share — that path used to return early
  before ever reaching the sweep (#49).
- The move loop's rollback manifest above only recorded a destination
  *after* `ln` had already created it — `ln` is an external command, and
  bash defers a pending signal's trap until it exits, so a signal landing
  while `ln` itself was running could still strand exactly the one file it
  was working on: created, but never recorded, so the rollback that
  "unlinks exactly those" had no record of it to unlink. The destination is
  now recorded *before* `ln` runs, and only once it's confirmed nothing is
  there yet, so a signal anywhere around `ln` — including mid-syscall — is
  always covered, and the manifest still can never list a pre-existing
  file.
- The move_failed error also no longer blames "different filesystems" for
  every kind of `ln` failure — only a genuine `EXDEV` is reported that way
  now; anything else quotes `ln`'s own message instead of guessing a cause
  that wasn't what happened.
- The move loop's manifest file is now created `0600` instead of at process
  umask — under `umask 000` it was `0666` inside the world-writable
  `souls/<group>` directory, readable and appendable by anyone else on a
  shared machine while an adopt was in flight.
- **The move loop's `mkdir -p "$(dirname "$dest")"` created a directory the
  rollback never knew about.** It ran unconditionally at the top of every
  iteration, before the manifest above was even touched, so any source with
  a subdirectory (`archive/`, `notes/`, …) left an empty directory behind
  after a signal or a hard move failure — the manifest's file-by-file
  rollback had nothing to unlink there, because nothing under it had landed
  yet. And the seed gate (`_memory_store_has_content`) couldn't tell that
  apart from real content either: it treated any directory entry the same
  as a file, so the empty directory alone satisfied it, and the very next
  ordinary `share` silently skipped seeding — the same symptom the manifest
  fix above closed for files, now showing up one layer up, as a directory.
  Every directory the move loop actually creates is now recorded (never one
  that already existed) in a manifest of its own, and the rollback removes
  them with `rmdir` — deepest first, and only once every file above has
  already been unlinked, so a non-empty directory (something this rollback
  didn't account for) is simply left alone rather than destroyed. The seed
  gate itself is now hardened the same way, independently: a directory only
  counts as content if a real file or symlink turns up somewhere inside it,
  recursively — an empty directory, or an empty tree of them, no longer
  does.
- `--adopt`'s per-`ln`-call stderr capture file is now also created `0600`
  up front, the same fix and the same reasoning as the move-manifest file
  above (and the same file it's a sibling of) — under `umask 000` it was
  otherwise created at `0666` the first time the move loop's `2>` redirect
  touched it.
  `.adopt.*` it finds, naming what it swept (#49).
- **`_burn_redact_one`'s NUL record separator silently fused lines on macOS's
  own awk, and per-match redaction cost was quadratic in the hit count.**
  `RS="\x00"` cannot be held by macOS's `/usr/bin/awk` at all — it silently
  collapses to `RS=""`, awk's PARAGRAPH mode, gluing the capture back
  together at every blank line (routine engine output formatting) with NO
  separator: a real limit line's `^` anchor stopped matching, and two
  unrelated sentences fused at the blank line could fabricate a false infra
  match. Separately, a capture with the redacted needle repeated many times
  (a long build-log-style task echoing its own path back on every line) cost
  26.5s of pure awk time on a 4 MB capture — the `substr` copy inside the
  loop is taken once PER MATCH, not once total, and doubling the capture
  quadrupled the time. Both are fixed the same way: gather every qualifying
  needle first and substitute all of them in exactly ONE `perl -0777` pass
  when `perl` is on PATH (its regex engine is linear in matches and has no
  trouble holding a NUL byte) — already an accepted dependency here
  (`_burn_timeout_bin` falls back to it for `--timeout`) — falling back to a
  SOH-delimited (`\001`, not NUL) per-needle awk loop, correct but still
  quadratic under a dense needle, only when it is not (#44).

- **The "12 bytes of leading non-alphabetic noise" allowance let markdown
  syntax stand in for transport noise.** A blockquote marker (`>`) or a
  numbered-list digit + `.` are non-alphabetic too, so a real task failure
  whose reply quoted or listed the phrase ("The runbook I was drafting
  says: > You have reached your weekly limit.") walked the entire reserve —
  a regression `main` never had (it never matched "reached your weekly
  limit" at all). Narrowed the noise class, on both the codex and claude
  branches, to the transport whitespace and stray symbols a caller's OWN
  wrapper might actually prepend — never `>`, `#`, a quote character, a
  digit, `.`, or `-` (#45).

- **A genuine codex limit event phrased with either of codex's OTHER reset
  grammars ("resets …" / "reset at …") was read as not-dry.** `limit_codex_reset`
  only ever recognized "try again at …", so the repo's own 175-row real
  reset-phrase corpus (`tests/fixtures/limit-reset-phrases.tsv`) — entirely
  "resets …" / "reset at …" grammar — yielded no reset for a single one of
  those 175 rows once prefixed with codex's own confirmed sentence.
  `limit_codex_output_dry`'s second gate then discarded the whole event as
  not-dry, silently closing reroute AND the board's only red dot for codex
  (`dry_store` is codex-only) — and, on the fresh-artifact path, let a
  genuine EXISTING marker be cleared, since "not dry" there means "safe to
  clear". Recognizes the same three grammars claude's branch already does
  (#45).

- **A SUCCESSFUL codex burn could silently mark a healthy tank dry.**
  `limit_codex_output_dry` — unlike claude's branch — was never anchored on
  a direct vendor report, so it matches "hit your (usage|session) limit"
  bare, anywhere in the reply; a codex task that merely TALKS ABOUT the
  limit while it succeeds ("Done. The runbook now explains what to do once
  you hit your usage limit.") matched it too. The success branch called
  `dry_store_mark` on that signal, and codex is the only engine that signal
  is even used for — so a finished task wrote a dry marker on a tank that
  had just proven it has fuel, with `--json` saying nothing (`ok:true`,
  `reset:null`). `dry_store.sh`'s own header promises "a successful run
  clears it explicitly"; a fresh artifact now never writes a new marker —
  at most it leaves an existing one untouched when the same reply also
  carries a live signal, never clears a tank that may still be dry (#45).

- **The raw `-- <argv>` redaction had no minimum length or word/line
  boundary, so an everyday `-C .` could flip the classification.** argv is
  full of short tokens (`exec` `-C` `.` `-s` `workspace-write`), and each one
  was blindly stripped out of the engine's ENTIRE reply. Deleting every `.`
  merged two sentences into one and let the tool-host bounded-gap pattern
  jump across what used to be a sentence break — a real task failure
  misread as an infrastructure outage, spending extra engine calls and the
  wrong `reason`. The reverse also held: a short task string could shred a
  genuine "…hit your usage limit…" line into unrecognizable pieces. Below a
  minimum length an argv item is skipped entirely; at or above it, only
  BOUNDARY-safe occurrences are replaced (#44).

- **Pre-classification redaction cost tens of seconds to minutes of pure bash
  string time AFTER the engine had already exited.** `_burn_redact`'s
  `${text//needle/repl}` is super-linear in the haystack's size and ran over
  the WHOLE captured output; measured 129x main's time on an 8 MB raw-argv
  capture (240s vs 1.9s) — invisible to `--timeout` (it bounds the engine,
  not this) and with no progress output, so from outside it looked like burn
  had hung. burn's own purpose (long, unattended tasks) produces exactly the
  large captures this was slowest on (#44). **Correction (round-5 review):**
  the claim that closed this entry — "the classifiers only need the FINAL
  message anyway, so the haystack is now bounded to its own tail" — was
  itself reversed one entry later in this same file (round-4's P2-1: bounding
  *classification*, not just substitution, made a signal past the last 64
  KiB invisible to both detectors, which is exactly the large-capture case
  this entry describes). Classification reads the full capture; only
  substitution's cost stays bounded, now by an O(n) single-pass redaction
  instead of the truncation this entry originally described (#44).

- **The "you've "/"you have " prefix that #45 required was never anchored to
  the start of a line, so it still matched its own documented
  counterexample.** CHANGELOG's own illustration of a fixed false positive —
  "the runbook covers what happens when you have reached your weekly
  limit…" — still classified dry when it appears mid-sentence in a real
  reply ("I could not write the file. The runbook covers…"), walking the
  entire reserve on a genuine task failure (round-3 review PROBE O). A real
  vendor sentence IS its line (or leads it); prose that merely quotes the
  reader's own words never does. Anchored to the start of a line, same
  reasoning as the `^weekly[ -]limit` alternative beside it (#45).

- **A curly apostrophe or a one-word adverb between the direct vendor report
  and its verb made a genuinely dry tank invisible.** #45's "you've "/"you
  have " prefix (round-2 review) required it sit IMMEDIATELY before "hit"/
  "reached" — narrower than main, which never required the prefix at all —
  so "You’ve hit your usage limit" (curly quote) and "You have already hit
  your usage limit" (adverb) stopped matching entirely: a real dry tank
  read as a hard task failure (no reroute, no dry marker, no reset), the
  exact misread `burn --help` warns about. Tolerates the ASCII/curly
  apostrophe and up to two words between the prefix and its verb (#45).

- **The tool-host infrastructure whitelist missed real-shaped failure
  phrasings.** Unlike `limit.sh`'s 175-line real corpus, `_burn_output_infra`
  was hand-written; five plausible real tool-host sentences all failed to
  match, one by a single word ("waiting" vs "negotiating"). Widened to cover
  more phrasings of the same four shapes (timeout / connect-failure /
  closed-connection / disconnect, always naming the host) without loosening
  the "must name the tool host" discipline (#44).

- **Prompt-copy run directories under `~/.clikae/logs` were never swept.**
  #43 traded a transient exposure (the full task text in a progress line) for
  a permanent one (a private but never-cleaned copy on disk) — `clikae clean`
  has no notion of that directory at all. `burn` now sweeps `burn-*`
  directories past `$CLIKAE_BURN_LOG_RETENTION_DAYS` days (default 7; `0`
  disables it) at the start of each run (#43).

- **Two real declaration shapes for Claude's weekly limit were missed.**
  "Your limit will reset at 5am …" (singular "reset at") extracted no reset
  phrase (`reset:null`) even though the vendor's words were right there, and
  "You've reached your weekly limit" (reached before "your", not after) was
  not detected as dry at all — a real limit misread as a hard task failure,
  worse than a missing reset string. Both are now recognized (#45).

- **Ordinary prose merely discussing a weekly limit fired a dry-tank
  reroute.** `weekly[ -]limit (reached|exceeded)` was the only alternative in
  the claude branch with no verb anchoring it to the human ("hit your …"), so
  a sentence like "the weekly limit reached its cap in July" matched. It now
  requires the phrase to lead its own line, matching how a genuine vendor
  message actually appears (#45).

- **A write landing just after the engine's own exit stopped counting as
  success.** #42's snapshot is taken the instant the engine's process tree
  exits; main's older behavior re-stat'd the artifact after the parent
  finished polling for completion, which caught a background child's write
  landing shortly afterward. `burn` now takes a second look at the mtime
  right before classifying if the first snapshot wasn't fresh, restoring that
  window without weakening the snapshot's own guarantee (#42).

- **A task that merely TALKED ABOUT a tool-host error was classified as one.**
  `_burn_output_infra` and `limit_output_dry` read the raw captured output,
  which can carry the engine's own echo of the task text (codex echoes user
  instructions verbatim). A code review whose prompt described a tool-host
  failure burned two extra full engine calls and 15s of sleep before
  mislabelling a real task failure as infra. The task's own prompt is now
  stripped from the output before either classifier runs (#44).

- **A `burn` that FINISHED could be discarded and re-fired on a second
  account** because the dry-phrase check ran before the artifact-freshness
  check: a task whose own reply happened to contain a limit phrase (e.g. a
  runbook about usage limits) was misread as dry even with a fresh artifact
  on disk. Artifact evidence now outranks phrase-matching (#42).

- `burn` stores its prompt under a private run directory and logs the path plus
  a 120-character preview, avoiding repeated full prompts in progress and
  diagnostic tails (#43).

- `burn` recognizes tool-host connection failures as infrastructure failures,
  retries the same tank with bounded exponential backoff, and reports JSON
  `reason: "infra"` when retries are exhausted (#44).

- Claude weekly-limit output now classifies as dry in `burn`, preserving the
  vendor's reset phrase and normal reserve routing (#45).

- `burn` snapshots artifact freshness and size at engine exit, so a cockpit
  consuming DONE before the parent polls cannot turn success into failure (#42).

- **The widened tool-host infrastructure whitelist turned into a prose
  catcher.** The "host `<gap>` failure verb" alternatives had no upper bound
  on the gap, so any sentence merely mentioning the tool host somewhere
  ahead of an unrelated failure verb in the same sentence matched — a
  genuine task failure whose reply happened to explain a runbook section
  named after the tool host was misread as an infrastructure failure and
  burned extra engine calls. The gap is now bounded to the width every real
  phrasing in the corpus actually needs (#44).

- **The task-echo redaction only covered `--prompt`/`--prompt-file`.** The
  raw `-- <engine argv...>` dispatch form — documented in `AGENTS.md` as the
  "power-user way" — never sets `$prompt`, so an engine echoing its own argv
  back on stdout sailed through unredacted on that path: a task whose own
  argv merely described a limit or tool-host outage burned extra engine
  calls before being classified. Redaction now covers both forms — the
  argv-supplied text is stripped argv-item by argv-item on the raw path,
  same as the prompt string is on the other (#44).

- **A second bare "reached your … limit" alternative reopened the hole its
  sibling fix had just closed.** Unlike "hit your …", "reached your …" reads
  naturally in third-person documentation prose that still addresses the
  reader as "you" ("the runbook covers what happens when you have reached
  your weekly limit…"), and a line anchor alone doesn't defend it — prose
  can land the phrase at a fresh line by plain word-wrap. Both "hit"/"reached"
  now require the direct vendor report ("You've "/"You have ") leading
  straight into the verb (#45). **Correction (round-3 review):** the claim
  that closed this entry — "which every genuine phrase in the corpus has and
  none of the false positives do" — was not backed by any corpus row (the
  fixture at `tests/fixtures/limit-reset-phrases.tsv` holds reset phrases,
  not full sentences) and was disproved by this very example: run through
  the unanchored prefix check above, "the runbook covers what happens when
  you have reached your weekly limit…" still matched, because the prefix
  requirement was never anchored to the start of a line. Anchored below (#45).

- **A fresh artifact silently erased a limit event happening in the SAME
  reply.** The artifact-wins-outcome fix (#42) unconditionally cleared the
  dry marker in its success branch, so a run that finished with a partial
  artifact while its own reply also showed a vendor limit line turned the
  board's red dot green and dropped the reset phrase from JSON — even though
  the account was still genuinely out of fuel. The artifact still wins the
  OUTCOME (`ok: true`, `reason: "artifact produced"`, unchanged), and a
  concurrent limit is still recorded rather than dropped: `reset` carries the
  vendor's phrase instead of coming back null. **Correction (round-4
  review):** this entry originally said the tank "stays marked dry" — false.
  A fresh artifact never *writes* a new dry marker on this path, only leaves
  an EXISTING one (for engines whose dry state persists to disk, i.e. codex)
  alone rather than clearing it — a task that merely mentions the limit
  while succeeding still cannot mark a healthy tank dry (#42, #45).

## [0.28.9] — 2026-09-05

### Fixed

- **`cmd_burn`'s prelaunch ran two mutations of the same state with no lock
  between two burns racing each other.** `soul_prelaunch` and
  `fleet_mcp_prelaunch` both mutate state keyed on (engine/tank, `$PWD`) — the
  memory symlink and the tank's `.claude.json` — and neither took a lock. Two
  burns on the same tank and the same `$PWD` raced the `rm`/`mv`/`ln` and the
  read-merge-write: the same bug class `switch.sh`'s `--ephemeral` path had
  already fixed for itself after the 2026-07-19 incident. Root cause identified
  in `reef-lanes/CLIKAE-SIGTERM-2026-09-06.md` §5.

  It now takes a cksum-named slot lock under `~/.clikae/state`, held only
  across the two prelaunch calls — never the engine run itself — and released
  before the run starts. Unlike `--ephemeral`'s non-blocking "one run per slot"
  refusal, this one blocks: a second burn queues behind the first's
  symlink/`.claude.json` settling instead of being turned away. macOS has no
  `flock(1)`; it falls back to `lockf(1)` on the bare fd, matching
  `switch.sh`'s own fallback, and degrades to a logged warning if neither
  exists.

- **The same tank open in two tmux sessions drew two byte-identical Live
  rows,** reported from a screenshot of the board — same dot, same name, same
  engine, same title, nothing to tell them apart. Every live row past the
  first for a given (cli, profile) now carries a "#2", "#3" … badge, in board
  order, on both the static board and the interactive picker; a tank with a
  single live session is unaffected.

  While in there: the static board's Live row had been quoting a bare,
  never-set `$_ttl` instead of the row's actual title — every static "Live"
  preview printed `""` regardless of what was really running. It now uses
  `$label`, same as the interactive picker and the Resume rows.

- **An agy (antigravity) Live row showed a bare `""` preview instead of
  "(no preview)" like every other engine.** `antigravity.sh` had no
  `adapter_recent_sids`, so the board's `declare -F adapter_recent_sids` gate
  failed outright and `adapter_session_title` was never even called. It has one
  now — cwd-matched via `history.jsonl`'s `workspace` field, mirroring
  `claude.sh` and `codex.sh`'s own `$PWD`-scoped versions — plus a
  "(no preview)" fallback in `adapter_title_for_file` to match every other
  adapter's convention.

## [0.28.8] — 2026-08-23

### Added

- **The one-suite-at-a-time lock now covers the runs that skip the front door.**
  `scripts/test.sh` has always locked, so two runs cannot race each other over
  what no test can isolate — the real process table, tmux servers, ports,
  `~/.Trash`. But the lock lived in the script, and `bats tests/bats/foo.bats`
  walked straight past it. The maintainer spent an afternoon running single
  files while a pre-push gate ran the whole suite, then read the gate's red as
  interference. It was not: a real bug was underneath, and explaining the red
  away would have shipped it. A preventable collision costs more than one bad
  run — it teaches you a reason to disbelieve red ones.

  The door is in `tests/helpers.bash` now, where every bats file comes in. Once
  per FILE rather than per test, because a safety device on the hot path has to
  be free. `CLIKAE_ALLOW_CONCURRENT_SUITE=1` is the deliberate override, and the
  refusal says so.

### Fixed

- **The stable SSH socket symlink pointed at itself, and stayed that way.**
  DESIGN-tmux Rule 4 hands a session a fixed path instead of the agent's own so
  the session survives a reconnect — which means that inside a clikae session
  `$SSH_AUTH_SOCK` *is* that fixed path. Spawning from in there ran

      ln -sf <link> <link>

  and `-f` turns that into a symlink pointing at itself. After that the block's
  own `[ -S ]` test failed, so it was skipped: it never repaired itself, and it
  stopped forwarding anything at all. The feature that existed to make the path
  stable is what broke it, permanently and in silence.

  Found on the maintainer's machine, not by reading: `ssh-add -l` answering
  *"Error connecting to agent: Too many levels of symbolic links"* — a sentence
  that names the mechanism exactly and helps nobody who has not already guessed
  it. Rule 4 is defensive there (33 of 35 repos use HTTPS), so nothing had
  noticed.

  The guard is now a POST-CONDITION — "is the thing I just made a socket" —
  rather than a comparison of path strings, which only covers the loop you
  thought of. A link already pointing at itself is removed instead of passed on,
  so the next spawn from a terminal that still has a real agent rebuilds it.

  🔴 The first cut of the fix broke every spawn on a machine with no agent. Under
  `set -eo pipefail` a bare assignment takes the exit status of its command
  substitution, and the new helper returns 1 for "nothing to forward" — which is
  correct, and which killed `tmux_spawn_session` outright. Six unit tests stayed
  green through it: they call the helper directly, where that 1 is harmless. The
  suite went red one function further out. Both paths through that return are
  pinned now, executed through a real spawn under `set -e`.

- **The memory diagnosis was written in the launch warning's column and printed
  in doctor's.** Both said all the right words; doctor's continuation lines
  landed two spaces out of true. Every assertion was a substring match, and a
  substring match cannot see a column — it took running the thing on a real
  machine. The gutter is a parameter now, and a test measures where the labels
  actually sit (proven by putting the old width back and watching it name
  "column 17, rows at 19").

  While fixing it, the two callers stopped answering the same question twice:
  doctor had its own `[ -r ]` branch and its own wording for "the bits allow it
  and the read still failed", which is exactly how one copy goes stale. One
  function now, at whatever indent the caller writes in.

## [0.28.7] — 2026-08-23

### Fixed

- **"This tank cannot read its own memory" named one cause and was sure about
  it.** The warning was written for the 2026-08-15 incident, where a tmux server
  created without file access could never gain it afterwards, and it told you to
  run `tmux kill-server`. On 2026-08-23 the same symptom came from somewhere
  else: Claude Code had auto-updated, and macOS identifies a bare command-line
  executable **by its path** —

      ~/.local/share/claude/versions/2.1.241     <- 2.1.240 was a different "app"

  Measured that day, the two versions' code signatures are identical down to the
  designated requirement. Nothing about the program changed; only where it sat,
  and that alone revoked the grant — silently, with no prompt at all in a
  background session. Against that cause, killing the tmux server fixes nothing
  and costs every session on it.

  It now lists the causes whose **precondition holds** and never one whose does
  not: the tmux server only when you are actually inside one, the update only
  when the engine's path really does carry a version. Where it can, it names the
  entry to switch on in System Settings — the meaningless-looking `2.1.241` in
  that list — because a warning that says "permissions" and stops leaves you
  hunting a column of identical rows. It follows the store's symlink to where it
  really lands, and names the gated area it lands in.

- **The bash-3.2 compatibility scans fired on their own documentation.** They
  grep the source for constructs to avoid, and a comment is source: the
  paragraph written to explain *"we deliberately do not use `readlink -f` here"*
  satisfied the assertion that no such call exists. The guard went red at the one
  place obeying it — a check that punishes documentation teaches people to stop
  writing it. Whole-line comments are skipped now, with a control pinning that a
  real call is still caught.

- **`tap-lag` was reading a cached copy of the tap, and falsely refused pushes.**
  `raw.githubusercontent.com` is served from a CDN that kept answering the old
  version for minutes after the tap had been pushed; a cache-busting query string
  and `Cache-Control: no-cache` both made no difference, while the API returned
  the new content at once. It reads the API now.

  🔴 Stale here does not fail safe. Everywhere else this hook errs toward letting
  a push through; a stale read makes it refuse a push whose release is already
  finished, which is the one thing it must never do. Found within minutes of the
  hook shipping, by it blocking the release it had just been written for.

### Added

- **`clikae doctor` reads each Soul store, and says so when it cannot.** The
  launch-time warning fires at the moment you can least act on it — already on
  your way into a session — and on a background session nobody sees it at all.
  (2026-08-22: three memory files written while the index was unwritable, no
  error anywhere.) doctor is the same question asked when you came looking for
  the answer. It performs the real read rather than `[ -r ]`, which consults the
  permission bits and so answers "yes" to exactly the failure worth catching, and
  it stays silent when every store reads.


## [0.28.6] — 2026-08-22

### Added

- **A push is refused while a released tag has not reached the tap.** `brew` does
  not install from this repository — it reads
  `CVERInc/homebrew-clikae/Formula/clikae.rb`, a different one. Updating the copy
  here feels like releasing and is not, and that step was skipped for 0.28.0,
  0.28.1 and 0.28.2: three tagged, changelogged versions that reached nobody,
  found only when the maintainer noticed his own clikae was five releases behind
  while running code that fixed bugs he had reported. A comment in the formula
  did not stop it; `hooks/tap-lag` does, by making every push after a release
  refuse until the tap catches up.

  🔴 It asks the REMOTE which tags exist, not this clone. The first version
  asked the clone, and refused the push OF THE TAG — the tap cannot be updated
  before the tag is on GitHub, because the formula's url points at its tarball,
  so the check deadlocked the release it existed to complete. Found by cutting a
  release with it, not by reading it. A tag nobody has pushed is not a release.

  🔴 It fails OPEN on any network trouble — unreachable, timed out, or a response
  it cannot parse — and says so. It is the only check here that touches the
  internet, and a missed reminder costs one more push while an unpushable repo
  costs an afternoon. Both directions are pinned by tests, because "blocks
  correctly" and "does not block wrongly" are different claims.

### Fixed

- **The resume picker never gave the terminal back.** It sets `stty -echo` on the
  way in ("permanent no-echo for TUI") and nothing put it back, so anything that
  asked a question after a row was chosen was answered blind — you type and see
  nothing — and the Enter that CHOSE the row was still in the buffer, ready to be
  read as an empty answer and take the default. That is why the live-conversation
  guard added in 0.28.4 warned and then declined on the user's behalf, looking
  like "resume did nothing".

- **The wake watcher took up to a minute to notice it was alone.** It asked two
  questions on one clock: "has this tank hit a limit?" (expensive — scans a
  transcript; 60s is right) and "am I the only window left?" (one
  `tmux list-windows`). The second now has its own tick inside the long sleep.
  Measured: the watcher leaves 1s after the engine's window closes, not 60s —
  and that minute was exactly how long a human could sit looking at a countdown
  in a session whose engine had already gone.


## [0.28.5] — 2026-08-22

### Fixed

- **A tank whose engine had exited dropped you into a countdown.** The wake
  waiter lives in a window of the tank's OWN tmux session, so when the engine
  ends — you quit it, or it crashed — the session survives with only the waiter
  in it. `wake_watch` notices and leaves, but it polls every 60 seconds, and in
  that minute `clikae <tank>` found `has-session` true, started no engine, and
  attached you to "watching for a limit" with nothing to type into. Reported as
  "I had to press left-arrow to find you again".

  `switch` was only ever asking whether the session EXISTED. It now asks whether
  it still holds a window that is not the waiter, and rebuilds it if not —
  nothing is lost, the waiter is all that was in there and it re-attaches on
  launch. Making the poll faster would only have shrunk the hole.

  🔴 Three cases the check has to get right, each pinned: the waiter renames its
  own window as it counts (`wake 9m`), so an exact match on `wake` stops working
  seconds in; a window merely starting with `wake` (`wakeup`) is somebody else's
  and must not make clikae kill the session; and the target is exact, so a
  digest-suffixed neighbour is never consulted.


## [0.28.4] — 2026-08-22

### Fixed

- **`clikae resume` could start a second engine on a conversation you were
  already in.** Resuming keys the tmux session on the argv it hands the engine
  (`--resume <sid>`), which is what makes resuming a *different* conversation
  open its own screen. But a session started plainly — `clikae claude x` — holds
  a conversation that is invisible to that key, so resuming it opened a second
  engine writing the same transcript.

  🔴 It cannot simply ask. Measured on a real live session: the process inside
  the pane is plain `claude`, with no `--resume` and no sid — which conversation
  it holds is the engine's own state. So the check is EVIDENCE, not proof: only
  the engine writes the transcript, so a file modified after a live session on
  that tank started is a file something in that session has been writing. It is
  asymmetric on purpose — it can say "probably open there", never "not open" —
  and it asks rather than refuses.

  It only asks when there is a terminal to ask on: `confirm` reads stdin, and a
  failed read returns 1, which would have made `resume` silently do nothing in a
  script.

- **`stat` portability now has one implementation, not four.** `file_mtime` joins
  `sessions_by_mtime` on the memoised GNU/BSD detection. 🔴 The rule that keeps
  being relearned: ask `stat --version`, never "try `-f` and fall back" — GNU's
  `-f` means `--file-system`, so it prints block counts and EXITS 0, and the
  fallback never fires. Four times now, the latest three functions away from the
  file that had already solved it.


## [0.28.3] — 2026-08-22

### Changed

- **The old prefix is gone from every read path.** `live.sh`, `wake_sessions_for`
  and the ephemeral GC each read one prefix now. What makes that safe is a
  one-time machine-wide sweep (state schema v1 → v2): the first run of this
  version renames EVERY `ck-*` session on the machine, not just the tank you
  happen to launch.

  🔴 Rename-on-encounter alone would not have been enough, and the gap is quiet:
  `tmux_sessv` only fires for a tank something launches into, so a session for a
  tank you are not using today would keep the old name — alive, but absent from
  the board, with `clikae <tank>` starting a second one beside it. Per-id
  renaming cannot reach it; a per-machine sweep can, and it runs once.

  ⚠️ One residual, stated rather than hidden: a session created by an OLDER
  clikae after the sweep (this machine still has 0.27.0 installed by brew) that
  hits a usage limit before anything launches into it gets no waiter. Launching
  into it once renames it and restores one.

  The legacy name now survives in exactly three places, each with a job: the
  constant and the rename in `tmux.sh`, the sweep in `state_version.sh`, and the
  reading in `doctor` that says when those can go.

- **Sessions still under the old name are RENAMED on sight.** `tmux_sessv` no
  longer just answers to `ck-…`; when it finds one it renames it to the new name,
  so the old prefix stops existing instead of becoming something everything has
  to keep knowing about. Renaming on encounter rather than in a one-shot
  migration is deliberate: an older clikae installed alongside (0.27.0 via brew,
  on the maintainer's own machine) keeps creating old names after any migration
  would have run, and a once-only sweep leaves those behind forever.

  The `wake` waiter inside such a session has the old name baked into its
  command and exits cleanly when that name stops resolving — so `switch` now
  re-attaches a watcher outside the "did we just spawn it" guard on both paths.
  `wake_attach_watcher` was already idempotent, so this costs nothing and heals a
  session that lost its waiter. It is the 3:50am nudge; it does not get to go
  missing quietly.

- **`clikae clean` collects orphaned scrollback files. Nothing ever did.**
  `tmux_attach` deletes the scrollback it created on both of its exits — if it
  reaches one. A clikae killed mid-attach leaves the file behind, and the
  ephemeral GC could not see it: that loop is driven by `*-ephem-*.lock` files,
  and an ordinary `clikae <engine> <tank>` writes no lock. Measured on a real
  machine: 14 orphans, the oldest a week old, and zero locks — so nothing would
  ever have looked at them. Older than the prefix rename and unrelated to it;
  they were simply all wearing the old name, which is how they were noticed.

  🔴 The test is the WRITER'S PID, not the file's age. The name ends in the pid
  of the clikae that wrote it, and age is the wrong question — a session you stay
  attached to for three days has a three-day-old scrollback that is very much
  alive. A recycled pid makes the sweep SKIP a dead file, which leaves litter;
  there is no direction in which it deletes a live one.

- **`clikae doctor` reports what is still carrying the old name**, and only when
  there is something. Silence is the reading: it is the zero that says the
  compatibility paths can be deleted.

- **tmux sessions are now `clikae-<engine>-<tank>`, not `ck-…`.** `ck` was an
  abbreviation nobody chose: it appears in no README, no formula, no alias and no
  document — it existed only in the one place a user actually reads it, `tmux ls`.

  🔴 This is a MIGRATION, not a string edit. At the moment of upgrade there are
  sessions running under the old name and state files written with it, so the old
  prefix is still read everywhere: `tmux_sessv` finds a session under either name
  (preferring the new one) rather than spawning a duplicate beside the tank you
  are already sitting in, `live.sh` lists both, and `clean.sh`'s GC scans both
  lock patterns — missing the old name there is permanent, because a lock the
  loop never visits is never released and never deleted.

  The prefix now has exactly one definition (`CLIKAE_SESS_PREFIX` in
  `lib/core/tmux.sh`); it was a literal in 64 places, which is the shape that
  file's own header warns about. An unset prefix refuses loudly in both
  directions, because the two silent failures point opposite ways: the GC would
  glob nothing and report success, while `live.sh` would build `^(|)` and claim
  every tmux session on the machine, including the ones the human started.

### Fixed

- **Every tmux target could name the wrong session.** `tmux -t` is not an exact
  match: given only `ck-claude-x-1492` on the server, `tmux has-session -t
  ck-claude-x` answers YES, because tmux falls back to prefix matching. Session
  names here carry a digest suffix so a resumed conversation gets its own
  session — which is precisely what makes one clikae name a prefix of another,
  and the maintainer has five such sessions in his state directory.

  So `clikae claude x`, with a resumed session open, found `ck-claude-x` (it had
  matched the digest one), skipped the spawn, and attached you to that
  conversation instead of your tank. Silently. The same mismatch reached
  `kill-session` in `clean.sh` — a destroyed session rather than a wrong window —
  and `send-keys` in `wake.sh`, which types into whatever it landed on.

  All 44 targets now use tmux's own exact syntax (`=name` for a session,
  `=name:` for a window or pane), and a lint keeps them that way — a convention
  nothing enforces drifts back, and this one is invisible until the day two
  names share a prefix. `$TMUX_PANE` stays bare: a pane ID is already exact.

  🔴 The first sweep broke `wake`, and it is worth why: `wake_send` and
  `wake_pane_idle` take a session OR a `session:window` target — stated in a
  comment, nowhere in the code — so rewriting on the variable's NAME produced
  `=sess:2:`. The two readings now go through one resolver instead of a
  paragraph of prose.


## [0.28.2] — 2026-08-21

### Fixed

- **A dying tmux server pushed live sessions permanently OUT of tmux.** When the
  server went away under three of the maintainer's sessions, each `tmux attach`
  returned 1 — the same code tmux uses for "this terminal is one I cannot draw
  on" — so `switch` did what it does for that case and relaunched the engine
  outside tmux. The conversations survived (`exec` keeps the pid) but the
  sessions were gone from `tmux ls`: unreachable by attach, absent from the
  board, invisible from his phone. He found out by looking for them.

  `tmux_attach` now returns 2 for a lost server, and `switch` re-enters the tmux
  path once instead of dropping out of it (`CLIKAE_TMUX_REHOSTED` bounds the
  retry). The two failures are told apart by asking whether tmux is still there
  afterwards — not by how long the attach lasted, which is a clock rather than a
  cause. A session that merely ENDED is neither case: measured rc=0, with and
  without other sessions on the server, so a human quitting an engine can never
  be mistaken for a lost host and have it relaunched under them.

  The fallback itself is deliberately untouched: PineNote's ssh sessions arrive
  as `TERM=dumb`, and running the engine directly is the only way they ever
  start one. A test asserts it is still there.

- **`scripts/test.sh` could kill every tmux session on the machine it ran on.**
  Twice in one afternoon the maintainer's four live tanks died mid-work while
  the gate was running. The suite's isolation was not missing — every
  `kill-server` in it ran with `$TMUX_TMPDIR` correctly set, and reading the
  sources said so. What was missing was the *directory*: tmux answers a
  `$TMUX_TMPDIR` that no longer exists by silently using `/tmp` — the developer's
  own socket — with no error, no warning and no exit code. (Measured: the same
  fallback puts `new-session` on his server too, so a test could both destroy his
  work and litter it.)

  The race was one flag. `mode_size` in the pty harness waited for its child with
  `os.waitpid(pid, os.WNOHANG)` — "look, don't wait" — so the parent deleted the
  sandbox the moment it had read its answer, while the child had not yet reached
  its own `tmux kill-server`. Under load the child lags further behind, which is
  why it looked intermittent and why it only ever happened during the gate.

  Fixed at the source (the parent now waits, and kills after 10s), and backstopped
  for the harness it came from: `tests/stubs/tmux-guard` installs as `tmux` on
  the pty sandbox's PATH and refuses any call whose `$TMUX_TMPDIR` is unset or
  gone, naming the command it stopped. It sits on PATH rather than in the test
  bodies because clikae resolves tmux through PATH too — the engine's own
  internal calls are the half that auditing the test sources cannot see.
  Verified by running the whole gate with three decoy sessions on the default
  socket: all three survive.

  It is deliberately NOT on the bats PATH, and that is not a tuning problem: a
  NULL shim — zero checks, just `exec <real tmux> "$@"` — costs the suite's
  timing-sensitive `scrollback` test just as much. On a quiet machine, with the
  baseline taken before and after to prove it did not drift: 10/10 green with
  nothing installed, 2/5 with the guard, 3/5 with the null shim. The price is
  the bash PROCESS, one fork per tmux call, not what the guard does with it —
  the first version went from ~21.5ms to ~4ms and the pass rate did not come
  back. bats gets a check costing one stat per test instead: its isolation
  directory must still exist when the test ends, which is exactly the mechanism
  that cost the tanks.

  🔴 `scrollback` is load-sensitive, and that matters more than it sounds: on a
  machine accidentally saturated to load 82 during this work, EVERY arm
  collapsed — including the empty one — and an earlier draft of this entry read
  that as "deterministic, 0 out of 8". It was not; the experiment simply had no
  resolution. The effect is real and the decision stands, but take the baseline
  in the same sitting as the arms, and fix the machine first if it is not
  near-perfect.

- **`pty-smoke.py`'s board-height checks could pass by seeing nothing.** They
  waited a fixed 2.5s; on a cold machine the first board returns 0 bytes in that
  window and a complete frame in 8. Both `newlines <= rows-1` and "no window
  indicator" are satisfied by an empty capture, so a timeout did not merely lose
  two checks — it turned three others green for having looked at nothing. The
  wait is now a cap rather than a duration, it settles on *visible* output (the
  board emits escape codes, then computes silently for ~2.2s, then paints), and
  every frame is asserted non-empty before anything is concluded from it.

- **agy sessions never entered tmux, so they were invisible to the board and
  unreachable from anywhere else** (#34). tmux is spawned in switch.sh's ENGINE
  path; agy is a launch-only TARGET and never got it, so `_agy_switch` ended in a
  bare `exec agy` and the session lived and died inside whichever terminal tab
  started it. Measured on a real machine: four tabs open, only the two launched
  through clikae were in tmux — the agy one could not be listed, attached to, or
  reached from another device, and closing the tab killed it.

  `clikae agy <tank>` now spawns `ck-antigravity-<tank>` and runs
  `clikae run antigravity <tank>` inside it, exactly as engines do, so the
  Keychain carry and the ~/.gemini repoint still happen once, in the pane,
  immediately before the exec. Without a tty or without tmux it falls through to
  the direct path unchanged.

  🔴 This does not police concurrency. agy has ONE global login and several
  sessions may share it; that limit is the vendor's, not clikae's, and the switch
  already refuses the one destructive case (moving ~/.gemini out from under a live
  session on a different tank).


### Fixed

- **The pre-push gate's skip now says why it declined.** A refusal costs 520
  seconds, and the first time it ran the suite on a tree whose stamp appeared to
  match, there was nothing in the output to reconstruct the decision from — the
  same "silent state, no answer on screen" the board's filter indicator exists
  for. Each of the six refusal paths now prints its own sentence (dirty tree,
  different tree, past the TTL, dated in the future, unreadable stamp, forced),
  and the test asserts the six are DISTINCT — otherwise the line is decoration
  rather than diagnosis.


## [0.28.1] — 2026-08-20

Two board defects and two pieces of push hygiene.

The board had never been made to fit the terminal's HEIGHT — 0.28.0 did widths —
so on a short window the top scrolled away and the selection could sit off-screen.
And the keybar advertised keys the selected row cannot use, which is the same
thing as an unbound key with a legend insisting otherwise.

The other two are about the gate rather than the product. One refuses a push that
changes `lib/` or `bin/` without touching this file, because at 0.28.0 nineteen
commits shipped and exactly one had. The other stops the 520-second gate
re-running for a tree it already passed — that release took SEVEN full runs of one
unchanged tree, and a gate that expensive is the reason `--no-verify` starts to
look reasonable.


### Fixed

- **The board did not fit the terminal's HEIGHT.** 0.28.0 made every row fit its
  WIDTH; nothing ever made the frame fit the screen it is drawn on. Measured on a
  real store, the board emitted the same 21 lines at every terminal height from 12
  to 40 — so on anything shorter the top simply scrolled away: the wordmark, the
  keybar that teaches the keys, and the first rows, with the selection cursor able
  to sit off-screen entirely, moving a highlight nobody could see.

  The frame is now measured and, only if it overflows, redrawn through a window
  centred on the selection — the same viewport the resume picker has always had,
  rather than a second mechanism. Measure-then-trim instead of predicting how many
  rows fit, because rows are not a fixed height (a tank row is one line, a resume
  row with a recap is three, each section header another) and the chrome itself
  grows from three lines to five as the keybar wraps. A board that already fits is
  emitted unchanged and pays nothing for this.

  The hidden count is drawn as its own line rather than left implicit: a board
  silently showing a subset is the defect the filter indicator already exists for.
  It reuses the keybar's own wording, so it costs no new translations.

- **The keybar advertised keys that could not fire.** `K` is gated on the selected
  row being LIVE and `[ ]` on it being a TANK, but both were printed on every row
  — so on a tank row (the common case) `K` did nothing, on a live row `[ ]` did
  nothing, and on a resume row neither worked. Pressing an advertised key and
  getting silence is byte-identical to pressing an unbound one, with a legend
  insisting otherwise; the same defect as the resume picker's dead `?`.

  The bar now carries one contextual slot in a fixed position, so it does not
  reflow as the selection moves — only what sits in that slot changes. The `?`
  overlay still lists every key the board has; the bar is what applies right now.
  No new strings, so no new translations.

### Added

- **The pre-push gate no longer re-runs itself for a tree it already passed.**
  It is 520 seconds, 84% of that bats, and pushing three commits on 2026-08-20 ran
  it SEVEN times against ONE unchanged tree — DNS failed, HTTP/2 framing failed,
  two attempts hit tool timeouts, and a workaround for those broke two tmux tests.
  Every retry paid full price for an answer already known. A green run now stamps
  the tree it verified, and a push of that same tree skips re-verification, saying
  so out loud.

  It skips RE-verification, never verification: a dirty working tree, a new
  commit, a stamp older than two hours, a stamp dated in the future, or a corrupt
  one all fall through to the full suite, and `CLIKAE_FORCE_GATE=1` always does.
  The dirty-tree case matters most — the suite would have run against content that
  is not what git is about to send.

  Measured first, and the measurement changed the plan: the obvious cut was to
  move the slow, environment-sensitive pty layer to CI, but that is only 79 s of
  520 s and would give up the one layer bats cannot reach.

- **A pre-push guard refuses a push that changes `lib/` or `bin/` without
  touching `CHANGELOG.md`.** At 0.28.0, nineteen commits shipped and exactly one
  had updated the changelog; the release notes were reconstructed afterwards from
  commit messages, which worked only because someone sat down and did it. Narrow
  on purpose — `tests/`, `docs/`, `hooks/` and `scripts/` do not trip it, and the
  granularity is the push rather than the commit, so writing the notes just before
  pushing is fine. `CLIKAE_SKIP_CHANGELOG=1 git push` is the escape for a genuinely
  invisible change, and it says so out loud rather than passing silently.

## [0.28.0] — 2026-08-20

The board got roughly three times faster to open and five times faster to move
around in, and stopped telling four different lies while it did. Measured on the
maintainer's real store (9 tanks, 5.2 GB, 1,384 transcripts), 0.27.1 and this
release run back to back on the same machine, median of nine interleaved runs:

    board opens          1329 ms  ->  403 ms   (-70%)
    redraw per keypress   256 ms  ->   51 ms   (-80%)

Minor, not patch: the burn order changed meaning (solo tanks no longer hold a
position in it), the fuel dots changed shape, and an agy tank's ACCOUNT column
can now report a different — correct — account than it did before.

Every fix below ships with a regression test proven to go red on the pre-fix
code. The two rewrites with the widest blast radius were checked by differential
instead: the title extractor against all 1,384 transcripts in the store (titles
byte-identical), and the whole board against four terminal widths (output
byte-identical). The three background scans added here were checked for races by
rendering 60 times and requiring every run to be byte-identical.

### Fixed

- **A resumed session could open onto a dead tank: the countdown window with no
  engine to type into.** Reported as "`clikae resume` → pick a session → switch
  tank → sometimes it just hangs."

  The cause is a guard that has never once fired. `wake_watch` (and `wake_sit`)
  ask "am I the last window left — did the engine exit?", and both wrote the test
  with the inside-single-quotes escape idiom at the TOP level of the line:

  ```
  -F '"'"'#{window_name}'"'"'       →  tmux received   "'#{window_name}'"
  grep -qvE '"'"'^wake( |$)'"'"'    →  grep received   "'^wake( |$)'"
  ```

  So tmux emitted `'wake'` with the quotes included, and grep was handed a
  pattern whose `^` sits mid-string and therefore matches nothing — making
  `grep -qv` succeed on every input. The condition was constant-true, so the
  watcher kept looping after the engine window closed, **the tmux session it
  lives in never died**, and the next launch onto that same session name found
  `tmux has-session` true, started no engine, and dropped you into the `wake`
  window showing "watching for a limit" with nothing to type into.

  That is precisely the failure this guard was added for on 2026-08-15 ("the user
  was stranded on 'watching for a limit' with no way out but closing the
  terminal") — the fix shipped mis-quoted and was never exercised, because the
  only test covering the watcher's exit killed the whole *session*, which trips a
  different branch. Verified against real tmux; the new regression test is
  time-bounded on purpose (a naive one passes on the broken code too, since the
  session eventually dies on its own and the other exit covers for it).

- **The bare switch could start an engine and say nothing.** Inside tmux with no
  client on the current pane's session (a detached pane — a burn wrapper, an
  agent run), `switch-client` was skipped and the function simply returned: the
  engine was already running in `ck-<id>`, spending the account's quota, while
  the command looked like it had done nothing. It now names the session and how
  to reach it.


- **`clikae solo --off` could leave a tank with no brain.** It decided which
  memory group to rejoin by reading the machine default, which is written only by
  the first `memory share` ever run and is empty on plenty of installs — the
  maintainer's included. With it empty the rejoin did nothing: the marker came
  off, the board showed the tank back in the fleet, and its memory slot stayed an
  empty directory. `solo` now writes the group name down at the only moment the
  answer is knowable, and `--off` reads it back.

- **Pasting into the board ran commands.** The pickers entered the alt screen
  without bracketed paste and the decoder reads a byte at a time, so every pasted
  character was a keystroke. Reproduced on a real pty: one paste of `dy⏎` deleted
  a tank and answered its own confirmation. The paste mode and the alt screen now
  travel together, across all 14 entry and 8 exit sites — a partial conversion is
  not a partial fix but no fix, because any un-converted exit turns the mode off.

- **The help overlay could mutate state.** It dismissed on a one-byte read, so an
  arrow key's tail was read back as real keystrokes: `[` moved a tank in the burn
  order and materialised the order file, `A` cycled autonomy. Two persistent
  changes, no prompt, from the one screen whose whole job is to teach the keymap.

- **The board's footer printed a bash error and a wrong number.** A single-engine
  store leaves two globs unmatched, `ls` exits non-zero, pipefail promotes it, and
  a trailing `|| echo 0` appended a second line — so the count printf was handed
  `4\n0`, died in frame, and rendered "0 sessions total" under four listed
  sessions.

- **A filter that matched nothing killed the board.** `grep -c .` exits 1 on zero
  matches under `set -eo pipefail`: blank screen, no message. The "no matches"
  notice three lines below had therefore never rendered once, in any of the nine
  locales.

- **Rows ran off the terminal, and the gate that swore they did not had never
  measured one.** Its fixture held two short ASCII tank names and zero sessions,
  and resume rows — the widest thing the board draws — were never in it. Given a
  real specimen the gate fails at 30/36/40/48/56/64/72/80 columns, up to 83
  columns on an 80-column terminal. All three causes fixed.

- **The board could simply stop, with no error, on ordinary content.** The claude
  title extractor ran a nested-star regex through bash's backtracking matcher; on
  a real 229 KB transcript line one match attempt did not finish in 30 seconds,
  and trimming the input did not rescue it. The board asks for a title on every
  recent session. Across the store: 526 s with 25 files over a 10-second timeout,
  down to 123 s with none.

- **`clikae resume`'s `?` was dead**, one keystroke after the board teaches it,
  and the picker also implements g/G, 1-9 and PgUp/PgDn while advertising none.
  It now has an overlay listing what it really has. **`clikae resume > file` began
  with raw alt-screen escape bytes**, and **"no sessions found" exited non-zero**,
  so an empty store looked like a crash.

- **An agy tank showed the wrong account after signing in as someone else.** The
  scrape's own description said "most recent", but it took whichever file the
  filesystem happened to hand back last — which agrees with recency only because
  the names sort chronologically and the directory happens to come back sorted,
  neither of which is promised. Newest by mtime now wins.

- **An agy tank's account column went blank when its log contained a NUL byte.**
  `grep` without `-a` calls such a file binary and prints nothing at all, so a
  signed-in tank read as signed-out. This column had no tests at all; it has nine
  now.

### Changed

- **The burn order is the fleet.** A tank marked solo — explicitly out of the
  fleet — used to hold a slot in the carry order. Nothing ever carried onto one,
  but the file said they were there while the board drew them in a separate
  section, so the rows on screen were never the order on disk, and pressing `[`
  or `]` wrote the interleaved file order back. Measured on a real store: 4 of 9
  order entries were solo. `order_list` is now the fleet and `solo_list` its exact
  complement.

- **Each fuel state has its own shape**: ready `●`, dry `○`, weekly `◐`, no
  reading `·`. Dry, weekly-warning and ready all printed the same `●` and differed
  by colour alone — invisible to anyone with a colour-vision deficiency, under
  `NO_COLOR`, and in a piped or screenshotted board. The overlay's own legend read
  four labels against two glyphs.

- **Autonomy is an explicit choice, not a cycle.** `A` opens a picker instead of
  stepping ask → safe → full, and the board says so on every frame when it is
  raised above `ask` — that being exactly when clikae may carry a live session to
  another account on its own.

### Performance

- **The board no longer asks the terminal how wide it is once per row**, reads the
  shell rc once per frame instead of once per tank, and answers "which tank is
  active" once per engine instead of once per row.

- **"Is this tank out of fuel?" no longer forks `awk`.** Every tank row asked it
  twice — once for its dot, once for the over-quota footer — to look up one key in
  a string that is empty on a healthy fleet: 2.28 ms a call, 8.5 ms a row, on
  every keypress. It is 0.11 ms now, and the whole render dropped from 106 ms to
  34 ms.

- **An agy tank's account no longer costs a scan of every log it ever wrote.** agy
  writes one per launch and never prunes; on the maintainer's machine that had
  reached 362 files and 17 MB, re-read on every frame — so the board got slower
  the more agy was used. Newest log, bounded read, first hit wins: 200 ms to 15 ms.

- **The board stops re-counting the whole store on every keypress.** Listing every
  session file to draw one footer line cost 15 ms per arrow key; it now rides with
  the fuel scan and is exactly as fresh as everything else on the page.

- **Scans that share nothing now run at the same time** rather than adding up:
  the fuel scan against the item build, the resume list against the tank list, and
  the tanks' transcripts against the vendors' limit logs.

- **The claude title extractor reads each transcript once**, matching both title
  keys in a single pass instead of pushing a 512 KiB slice back through a pipe per
  key. Across the store: 113 s to 84 s, titles byte-identical.

- `order_list`, `solo_list` and `tank_is_solo` stopped forking per tank —
  82.9 ms to 6.2 ms for the first, which the board pays on every frame because the
  burn order is the row order.

### Fixed (tests)

- **Three functions the board depends on had no tests at all** and have them now:
  the agy account column, `_home_dry_set` (which decides whether a tank is drawn
  as out of fuel — and whose output is EMPTY on a healthy fleet, so a silent break
  shows up as a green dot on an exhausted tank and nothing else), and
  `autonomy_get` (which decides whether clikae may carry a live session onto
  another account without asking). Each new test file keeps the implementation it
  replaced, verbatim, as the reference to compare against.

## [0.27.1] — 2026-08-18

A strict correctness/security audit pass. Every fix ships with a regression test
proven to go red on the pre-fix code (except the two paths the suite tests
manually — the `watch` tail loop and `--ephemeral` stash race — verified by a
standalone harness instead).

### Security

- **Ephemeral/burn lock files moved out of world-writable `/tmp` into the private
  `$HOME/.clikae/state` (0700).** Their names are predictable
  (`ck-ephem-<run_id>` / `ck-ephem-slot-<cksum>`), so in `/tmp` another local user
  could plant one as a symlink (our `exec 8>`/`9>` would truncate the target) or
  as a plain file that `clikae clean`'s GC reads as a *dead* lock — killing your
  tmux session `ck-<name>` and `rm -f`-ing your `$HOME/.clikae/state/<name>.*`. A
  private dir removes the ability to plant, and sidesteps macOS's `/tmp` purge.
  The GC now scans only the private dir and skips any malformed session id.
  (DESIGN-tmux Rule 6 updated.)

- **The tmux launch command no longer double-expands engine passthrough args.**
  The pane command was built as `bash -c "$target_cmd"`, and since tmux runs it
  via `sh -c`, the outer quotes let the shell re-expand a passthrough arg carrying
  `$`, a backtick, or a quote — and a backtick / `$(…)` was *executed*. It is now
  single-quoted through a helper, so `clikae claude x -- --foo '$(cmd)'` reaches
  the engine verbatim.

### Fixed

- **Auto-carry after a mid-session limit created a session literally named
  `ck-`.** `_switch_supervise`'s same-engine relay used `$tank_id`, which was
  local to a different function (run in a subshell) and thus empty — so the
  carried session, its scrollback file, and `CLIKAE_TANK_NAME` were all wrong.

- **`clikae burn`'s reported exit code was always 0.** The tmux wrapper's EXIT
  trap read `$?` off a `… | tee` pipeline with no `pipefail`, so the `rc=…` in the
  "real task failure" line reported tee's status, not the engine's.

- **`fleet_mcp_prelaunch` rewrote a tank's `.claude.json` on every single
  launch.** Its no-op check byte-compared jq's reformatted output against the
  on-disk file (jq reindents and drops the trailing newline), so it never matched
  and the file's inode was replaced each time — racing any live session on the
  same tank. The no-op is now decided semantically in jq.

- **`clikae rename` orphaned a tank's burn-order entry and dry marker.** Both key
  the tank by name from *outside* its directory, so a rename silently dropped the
  tank to the bottom of the board order and stranded its red-badge record. Now
  carried across (both the env-adapter and agy rename paths).

- **`clikae rename` / `migrate` / `memory` no longer detach a symlinked dotfile.**
  Rewrites used `mv "$tmp" "$file"`, replacing a `~/.zshrc` (or `AGENTS.md`)
  symlinked into a dotfiles repo with a detached 0600 regular file. They now write
  *through* the file, preserving its inode, mode, and symlink.

- **The home board's solo toggle now matches `clikae solo`.** The `s` key only
  flipped the marker file, leaving a shared tank in the "solo BUT STILL SHARING"
  state `clikae memory status` calls impossible; the `m` → *isolate* menu item
  still called the **retired** `memory isolate` (a hard error). Both now delegate
  to the real `clikae solo` verb, which also leaves/rejoins the Soul group.

- **`clikae to` / `relay` refuse a solo tank as an explicit target.** grammar
  §127 says a solo tank is never a `to`/relay target; auto-carry and `memory
  share` already honored it, but a named target slipped through. Solo tanks are
  also dropped from relay's target picker.

- **`memory share` no longer `rm -rf`s a prior own-memory stash.** The `$PWD`-slot
  path destroyed an existing `.clikae-soul-stash` before stashing, against the
  "reversible, never lost" contract; it now uses a unique suffix like its siblings.

- **The auto-resume nudge reaches the engine window, not the waiter's own pane.**
  `wake_sit` typed "go" into `-t <session>` (the *current* window) — which is the
  `wake` countdown window whenever the user was watching it, so the engine never
  resumed. It now targets the first non-`wake` window explicitly.

- **`clikae watch`'s prompts no longer read their answer off the transcript.** The
  dry-detection loop piped `tail -f` into the loop's stdin, so every `confirm()`
  inside it (the wake opt-in, the "switch now?" / auto-consent) read the next
  transcript line instead of the keyboard, and the `exec clikae handoff` handed
  the tail pipe to the started engine. The tail now reads on fd 3.

- **The update-check tag from GitHub is sanitized** to version characters before
  it is printed or cached, so a tampered release name can't smuggle an escape
  sequence to the terminal or a control byte into the cache.

## [0.27.0] — 2026-08-16

### Added

- **`clikae burn --json`** and **`clikae conduct --json`** — the two dispatch
  shapes an agent actually uses now say what happened in a form nothing has to
  parse by eye. One object on stdout, every word of progress on stderr.

  AGENTS.md's first non-negotiable rule is *judge by the artifact/output, never
  the exit code* — and clikae made an agent read that judgement out of
  sentences. `burn` is the worst case: with rerouting, **the tank that did the
  work is often not the one you named**, and the only record of which was a line
  of prose.

  ```
  burn:    {ok, engine, tank, artifact, artifact_bytes, reason, reset,
            rerouted_from[], elapsed_s, run_id}
  conduct: {out_dir, captured, dry, other,
            legs:[{engine, tank, status, detail, output, output_bytes}]}
  ```

  `artifact_bytes` is the artifact's own measurement, so the evidence rule 1
  asks for travels with the verdict instead of being a second call the caller
  has to remember. `reason` separates the two failures that read alike in prose
  and are not the same thing: `every reachable tank is dry` (wait, or add fuel)
  from `no fresh artifact and no limit` (the task itself failed). conduct's
  `status` separates `EMPTY` from `DRY` for the same reason — clikae never
  judges, so the caller is the one who has to rank the legs.

  Audited the whole surface for this: 33 commands, 5 had `--json` (`info`,
  `list`, `watch`, `memory`, `status`). These two were the gap on the axis
  AGENTS.md cares about.

### Fixed

- **The test suite was not safe to run beside a copy of itself — and the hooks
  guarantee that it is.** `clean`'s live guard runs `ps -axo command=` so it can
  never offer a session a process still has open. Correct for the command; fatal
  for concurrency. Suite A's `clikae` processes appear in suite B's snapshot, the
  fixtures use fixed session ids, and B decides those sessions are live and skips
  the rows it is asserting on. pre-commit runs the suite and so does pre-push, so
  `git commit && git push` overlaps them by construction.

  Reproduced by starting a second run 25 s into the first — three of four rounds
  turned red, every failure `[ "$status" -eq 0 ]` on a `clikae clean`. This is
  the explanation for a pre-push red that ~218 isolated runs could not
  reproduce: 10 full suites, 5 sequential and 3 concurrent copies of the file,
  and 200 runs of the exact file at the exact commit in a worktree, all green.
  The condition they were all missing was another suite running beside them.

  `scripts/test.sh` now takes `$TMPDIR/clikae-test-suite.lock` and **waits**,
  saying what it is waiting for. A suite that is red for a reason outside the
  code teaches you to ignore red, which is the one thing a gate cannot afford.

## [0.26.2] — 2026-08-16

### Fixed

- **`pty-smoke size` failed instead of skipping where tmux is not installed.**
  GitHub's `macos-latest` runner has no tmux, so the check added in 0.26.1
  turned CI red for a missing tool rather than a defect — and a red that means
  "a tool is absent" is how a red that means "something is broken" stops being
  read. v0.26.1 was tagged while the board was already this colour.

  Three states, not two: a check a run could not perform is `skip`, never a pass
  and never a failure. `verify-tmux-birth.sh` and `verify-agy-shapes.sh` both
  carry that rule in their own headers; this file was the one that did not have
  it, and it is the one that broke. Proven both ways — with tmux on `PATH` the
  two size checks run, with `PATH=/usr/bin:/bin` they skip and the suite exits 0.

  No product code changed between 0.26.1 and 0.26.2. This exists so the released
  tag is one whose own suite passes on a clean machine.

## [0.26.1] — 2026-08-16

### Fixed

- **The board did not fit a narrow terminal.** Reported from a PineNote over
  ssh; measured on the repo, it overflowed at **every width below 72 columns**.
  There is a fluid layer (`_home_cols`, `_home_row_budget`,
  `_home_wrap_prefixed`, `_home_trunc`) and there were rows that bypassed it:

  | | |
  |---|---|
  | 69 cols | `more   clikae status · clikae doctor · clikae demo · clikae help` |
  | 45 cols | the tank rows — `4 lead + dot + 3 spaces + 7 + 8 + 22`, all literals |
  | 38 cols | the interactive frame's autonomy legend |
  | 34 cols | the wordmark + summary header |

  The `more` row is the one you saw first: a bare `printf` of a hardcoded
  string, not even a call to `_home_cols`, and the last line of the board.

  The tank row's widths were written out at **both** tank-row sites — the static
  board and the interactive one — and neither asked the terminal's width. They
  now share one `_home_tank_fields`: the account column is what is left after
  the fixed chrome (capped at the old 22, so a wide terminal is unchanged), the
  value is truncated to it rather than only padded to it, and it is padded only
  when something follows — otherwise the padding is trailing whitespace that
  still counts as width, which is how a row whose account was the single
  character `-` measured 45 columns.

- **`_home_wrap_prefixed`'s escape hatch produced the overflow it prevented.**
  When the hanging indent left under 12 columns to wrap into, it widened the
  budget to the *whole* terminal and still printed the prefix — so every line
  came out exactly `hang` columns too wide. At 30 columns with a 19-column
  prefix it wrapped text to 29 and printed 48. It drops the indent now.

- **Every tmux session was born 80x24, whatever terminal you were on.**
  `tmux new-session -d` is detached, and a detached session has no client to
  take its size from, so tmux used `default-size`. Measured on a pty at 60, 100
  and 140 columns: 80x24 every time. The engine paints its first frame for 80
  columns and only then do we attach and tmux resizes — so the first screen was
  laid out for a terminal you are not using, and that applied to the **engine's
  own TUI** as much as to the board. `tmux_spawn_session` now passes `-x`/`-y`
  when there is a controlling terminal to ask; a headless `burn` has none and
  keeps tmux's default.

- **The board never repainted on resize.** `tui_read_key` blocks — its argument
  is a file descriptor, not a timeout — so the loop sat there until a key
  arrived, while every layout figure was already read per draw. It polls once a
  second now and repaints only when the size actually changed.

  A `trap … WINCH` does not fix this: bash installs handlers with `SA_RESTART`,
  so the blocked read resumes and the flag is never looked at (measured —
  SIGWINCH produced zero bytes of repaint). And the loop cannot branch on the
  read's exit code, because macOS's stock **bash 3.2 returns 1 for a `read -t`
  timeout** where bash 4+ returns >128 — indistinguishable from EOF. It asks
  something independent instead: a terminal that is gone has no size.

### Added

- **`tests/bats/board-width.bats`** — renders the whole board at ten widths and
  measures every line, on **both** paths: `clikae` with no tty draws the STATIC
  board, so a gate that only ran the binary would have missed the interactive
  frame. The existing width test called `_home_wrap_prefixed` directly and
  proved the *helper* wraps, which says nothing about the 35 `printf` sites that
  never call it. It caught four defects while the fix was being written.

- **`pty-smoke.py size` / `pty-smoke.py resize`** — both depend on a controlling
  terminal, so in bats they would pass by not looking. Before the fix: 80x24 at
  every width, and nothing drawn after a resize.

## [0.26.0] — 2026-08-16

### Added

- **`clikae memory status --json`.** `dispatchable` per tank, so an agent can ask
  which tanks it may use instead of parsing prose. False for a solo tank, and
  false for the impossible *solo-and-shared* state — there the wiring does not
  match the label, so nothing about that tank is safe to reason about.

- **`scripts/mutate.sh` — break a guard on purpose and watch a test notice.** Not
  wired into `scripts/test.sh` (it copies the repo per mutation and costs
  minutes). Four rows, one per locked value in `docs/memory.md` §4: share without
  ever opting in, make a solo tank stop being solo, silence the cross-account
  note, turn seed-by-copy into a move. All four go red, and each row names the
  tests that caught it. A green suite says the code behaves on the inputs someone
  thought to write; only this says a guard is load-bearing.

  Two traps it is built around, both hit on its own first run. A mutation that
  did not apply looks exactly like a working guard — that run reported three
  hollow guards, and all three were the ruler (`tank_is_solo` lives in
  `profile_store.sh`, not the file being mutated; `notice.sh`'s function is
  `carry_notice_once`, not the name that was guessed). Every row now checksums
  its target and reports ⛔ rather than a verdict when nothing changed. And the
  reason those expressions silently did nothing: perl needs balanced braces
  inside `s{…}{…}`, and a shell function's replacement text almost always has an
  unmatched `{`.

### Fixed

- **A test that never ran the function it named.** `wake-sit.bats` asserted the
  "nobody to answer" case with `run bash -c 'wake_ask_once claude work'`. `bash
  -c` forks, and shell functions do not cross a fork — measured, both
  `wake_ask_once` and the `confirm()` stub two lines above report NOT-VISIBLE
  inside it. So the assertion was that a *command not found* message does not
  contain the word ASKED, which is true however `wake_ask_once` behaves,
  including asking on every headless launch and then typing into a live session.
  It passed for two months. Now called in the shell that holds the stub, and
  proven to fire. The other 25 `bash -c` sites in the suite were swept for the
  same shape; they are all real subprocesses.

- **The doc gate's scope was a list written from memory.** `doc-names-exist.sh`
  extracted candidate names with a hand-written prefix list. Measured: 20 real
  functions are named in the docs and were invisible to it — `tank_is_solo`,
  `next_tank`, `history_log`, `load_adapter` and five `limit_*` among them — and
  renaming one in every source file left the gate green. A gate whose scope is an
  enumeration is silent on exactly the entries its author forgot, and forgetting
  is the failure it was built for. Now unioned with "any backticked all-lowercase
  token containing an underscore", which needs no list.

- **The doc gate read the working directory as the source.** A `sed -i.bak` left
  `lib/commands/*.sh.bak` on disk during that very experiment, and the gate
  counted them as repo source in both directions at once: a renamed function
  still "existed" because the backup held its old definition, and the backup
  counted as a caller, so the docstring was asked to list `burn.sh.bak`. An
  editor swapfile or a merge `.orig` does the same. It reads `git ls-files` now,
  with a name-based fallback for a tarball install. `docs/proposals/` is out of
  scope with a reason: a proposal names the function it is asking for, and that
  function does not exist yet — that is what a proposal is.

- **`AGENTS.md`'s cold-reader section sat inside the numbered rules.** Rule 6's
  text ran on into a `##` heading, so the "non-negotiable rules" list visibly
  ended mid-rule. Moved after the list; the dispatch-pool query it duplicated is
  merged into rule 6.

- **A dangling half-sentence in 0.25.0's Known section**, left by a rewrite.

### Corrected

- **Four entries in this changelog were filed under `[0.25.0]` and shipped after
  the `v0.25.0` tag** — the `conduct` read-only enforcement, `burn`'s scoped
  write grant, `conduct` legs no longer leaving transcripts, and the Rule 8
  correction. Anyone running 0.25.0, which is what Homebrew serves, would have
  read that changelog and believed their `conduct` legs cannot write. They can.
  Moved below — the two sections marked "written before the v0.25.0 tag" —
  under the release where they actually ship. This is the same
  defect the last two releases have been auditing out of the docs, committed in
  the file that describes the audit.

### Fixed (written before the v0.25.0 tag, shipped after it)

- **🔴 `clikae conduct` said READ-ONLY and could write.** Its help says each leg
  "runs the prompt headless and READ-ONLY on its own tank", and the code comment
  explains the guarantee as *not passing* `--dangerously-skip-permissions`. That
  is not a boundary. A tank whose own `settings.json` carries
  `permissions.defaultMode: "auto"` approves writes without asking.

  Measured 2026-08-16, and not as a synthetic probe: a leg dispatched from this
  repo edited two tracked files — `lib/adapters/claude.sh` and
  `tests/bats/conduct.bats` — while conduct was printing "read-only" on screen. A
  leg then told to create a file created it.

  codex's recipe has always passed `-s read-only`. claude's enforced nothing, so
  the guarantee held on one engine and was decoration on the other. It now passes
  `--permission-mode plan`, verified end to end: the same leg, told to write, no
  longer can, and answers unchanged.

- **`clikae burn claude` granted write access to the whole disk.** Its recipe
  passed `--dangerously-skip-permissions`, which bypasses the permission system
  rather than scoping it. Measured 2026-08-16, the same task both ways:

  ```
  inside  --add-dir    acceptEdits ✅ writes     skip-permissions ✅ writes
  OUTSIDE --add-dir    acceptEdits ✅ blocked    skip-permissions 🔴 writes
  ```

  So an unattended run held the whole filesystem while the docs said "this
  directory". codex's recipe has always been scoped (`-s workspace-write`) —
  the same documented promise, bounded on one engine and not the other, which
  has been the tell for every defect in this release.

  Now `--permission-mode acceptEdits`. Capability is unchanged: the same
  bash-and-write burn finished in 20s against 15s. The honest cost is that a task
  reaching outside its roots now fails — which is the boundary working, and burn
  judges by artifact, so it reports "no artifact" rather than a silent wrong
  success.

- **`conduct` legs left a transcript each**, so a fan-out across five tanks put
  five rows in `clikae resume` for work already collected into `--out-dir`. A leg
  is one arm of a fan-out, not a session anybody resumes. `--ephemeral` already
  got this right; the audit recipe did not — two headless read-only paths, one
  trace-free and one not, with nothing saying why. Measured: 311 transcripts
  before a conduct run and 311 after.

### Corrected (written before the v0.25.0 tag, shipped after it)

- **Rule 8 suspected a bug in `switch` that does not exist.** It said the
  curated `-e` list meant a session inherited the SERVER's environment for
  everything else — whoever started it, possibly days earlier. Measured on an
  isolated socket: a server created by a shell WITHOUT a probe variable, then a
  new session created from a shell WITH it, and the session saw it. tmux
  inherits the environment of the CLIENT issuing `new-session`, not the server
  process.
  What genuinely cannot change is an already-running session's environment —
  which is Rule 4's whole reason for existing and what roam.bats' comment is
  about. Conflating the two is how a doc sends someone to fix a non-bug; the
  rule now carries the measurement instead of the suspicion.

## [0.25.0] — 2026-08-15

### Fixed

- **`clikae resume` now starts a session like every other entry point.** It
  called `adapter_run` directly, so it was the one user-facing command that
  launched an engine with no tmux — no wake watcher, no scrollback capture, no
  roaming. The board's own resume has always routed through switch
  (`home.sh`: `exec clikae <engine> <tank> -- <resume-args>`), so the *same
  intention* produced two different sessions depending only on how you typed it.

  Not a design decision — drift, and the dates say so. `_resume_exec` was
  written 2026-06-26; the tmux layer arrived 2026-08-11 in `62b33a2`, whose file
  list is `switch.sh` and `burn.sh`. `resume.sh` was simply missed.

  It stayed missed through the v0.24.0 audit because that audit enumerated *who
  calls tmux* — a list this file could never appear on. Searching for callers
  finds drift among the sites that already opted in; it cannot find the site
  that never did. The question that finds it is **"who launches an engine"**,
  which has one answer per `adapter_run` call: `run.sh` and `relay.sh` are the
  primitives switch itself falls back to, `switch.sh`'s own is `--ephemeral`,
  and `resume.sh` was the only user-facing entry point on the wrong side.

  Covered by a pty-driven test — without a real terminal switch is entitled to
  run the engine directly, so a non-pty test could not tell the two routes
  apart. Verified red on the old code (no tmux server at all) and green on the
  new one.

- **`clikae burn` now links the Soul and the fleet's MCP servers, like every
  other launch path.** `soul_prelaunch`'s contract is *"called from every
  non-ephemeral engine-launch path, AFTER the adapter is loaded"*, and burn is
  one — with no `--ephemeral` of its own, so it could not even be the exempt
  case. A headless run in a directory that had never hosted an interactive
  session therefore executed with an unlinked memory slot: a memory-less session
  nobody asked for, while `AGENTS.md` states the only way to ask for one is
  `--ephemeral`. Fleet MCP servers were missing from headless runs for the same
  reason.

  Placed inside the reroute loop rather than above it, so the tank that actually
  runs is the one whose slot gets linked — including after a cross-engine hop,
  which re-loads the adapter and comes back round. Both calls are no-ops for
  solo tanks and already-linked slots, so the reroute path pays nothing.

  Verified red (`burn left this directory's slot unlinked`) and green.

  Found by re-running the v0.24.0 audit with the corrected question. Asking *who
  calls tmux* had found four sites and missed `resume`; asking *who launches an
  engine* enumerates five, and answered honestly it reports four already correct
  — `switch`, `run`, and `relay` (which prelaunches the **target** tank after a
  dry-tank carry, not the source) — and one that was not.

- **`fleet_mcp_prelaunch`'s docstring named the wrong call sites.** It said
  "switch.sh / run.sh"; by then `relay.sh` had the call too. A docstring that
  enumerates call sites is what an audit reads instead of the code, so a stale
  one hides the gap it exists to expose — which is how burn's absence survived.

- **The waiter could never exit.** `wake_watch`'s only exit condition was
  `tmux has-session` — and the watcher is a window IN that session, so it is the
  reason the session is alive. The condition could never become true. When the
  engine's window closed and the waiter was the only one left, the loop ran
  forever and there was no way out but closing the terminal. `wake_sit`'s
  countdown had no liveness check at all. Both now ask about the ENGINE, which
  is what they were actually waiting on. A loop whose exit condition it
  guarantees to be false is not a loop with a bug; it is a loop with no exit.

- **The board announced a countdown that did not exist.** The live row packed
  attached/age/wake into one field joined by spaces, and `age` is a human string
  with a space in it ("2m ago") — so `read attached age wake` put "ago" into
  wake, and non-empty wake means "a waiter is counting". Every selected live row
  claimed one. The render site's own comment forbids exactly that. `live_wake_note`
  was right and had a test; the wiring downstream of it did not.

- **`--ephemeral` runs in the same directory could corrupt each other.** The
  memory slot is keyed on `$PWD`, so the second run's self-heal read the first
  run's symlink as a crashed leftover and moved the real memory back out from
  under a live engine — the 2026-07-19 incident, reachable on purpose by fanning
  out cold readers. Now one lock per slot, and the refusal says to give each run
  its own directory. (`lockf -k`, not `lockf`: measured, two processes both got
  rc=0 on the same file without it.)

- **`window-size` was never set.** Rule 1 describes clikae's sizing as
  "window-size latest" and nothing set the option, so it held on tmux 3.7b and
  not on 3.4 — a 100-column client attached and the window stayed at 80. Roaming
  is the reason this layer exists, and it was resting on a default nobody chose.

- **The scrollback capture named a session as its `-t` target**, which returns
  nothing on tmux 3.4 (measured: 1717 bytes with no target, 0 with it). The
  command runs inside the pane it captures, so the target was never needed.

### Added

- **`K` on the board closes a running session.** A session whose engine had
  finished left no way out but closing the terminal, while the board could see it
  and name it and offered only "enter it". Destructive, so it asks — and the
  question carries the fact that makes it safe: the conversation is a transcript,
  so `clikae resume` brings it back. What ends is the process.

- **`scripts/doc-names-exist.sh`, in the gate.** Every function a doc names must
  exist in the code. Three defects this release were that one shape, including
  one that survived two years and an audit looking for exactly it — because a doc
  that names a function is what an auditor reads *instead of* the code, so a
  stale one hides the gap it would otherwise expose. Exemptions need a written
  reason.

- **Selection and copy defaults**: `fill-character` blanks the dot field a
  smaller second client leaves on the larger screen.

### Known

- The board's resume list and `clikae resume` still show different session
  counts, for two reasons neither of which is written down anywhere: the board
  is scoped to the **current directory** (`_home_recent_rows`) and capped at 10
  (`CLIKAE_HOME_RECENT_MAX`), while `clikae resume` is not directory-scoped and
  caps at 50. Measured on one machine: 528 sessions across five tanks, of which
  a board opened from `~` surfaces 10. The scoping may well be right — "continue
  *here*" is a coherent headline — and the footer does say `%d sessions total ·
  Press [R] to see all / search`, so the escape hatch is stated. What is not
  stated is the *reason* the list is short: that it is this directory's. (An
  earlier draft of this entry said nothing told the reader at all; that was
  wrong, and is the same overstatement this release keeps auditing out.)

## [0.24.0] — 2026-08-15

### Fixed

- **You can select and copy text in a clikae session again.** Reported as "since
  clikae started using tmux I cannot copy text", and the diagnosis is that the
  text was never unselectable — it was unreachable. Disabling the outer
  terminal's alternate screen (the `smcup@/rmcup@` override, which the scrollback
  capture needs) fills that terminal's own scrollback with tmux's full-screen
  redraws, so the wheel scrolls debris while the clean 50000-line history sits in
  tmux where the wheel cannot reach it. And tmux's default `set-clipboard
  external` forwards an application's own OSC 52 but never emits one for tmux's
  own selections, so even a copy-mode yank landed in a buffer only tmux could
  paste from.

  `mouse on` puts the wheel and the drag onto tmux's real history;
  `set-clipboard on` puts a copy-mode yank on the system clipboard. The cost,
  stated plainly: a *native* terminal selection — for pasting somewhere tmux is
  not — now needs `⌥` held.

- **Global tmux options no longer pile up one copy per session.**
  `terminal-overrides` and `terminal-features` are appended to, and the option
  block ran on every session creation rather than only at server birth. Measured
  on a two-day-old server: four identical `*:smcup@:rmcup@` entries and four
  `xterm*:extkeys`. Harmless to tmux, and the same shape as the bug this whole
  layer exists to stop — an operation written as though it were idempotent when
  it is really cumulative.

- **🔴 Running the test suite no longer kills every tank you have open.**
  `tests/bats/roam.bats` calls a bare `tmux kill-server` twice — it needs a
  known-empty server to prove create-or-attach — and the suite had no tmux
  isolation at all, so on the default socket that command reached the
  maintainer's live sessions. `scripts/test.sh` was unsafe to run on any machine
  that dogfoods clikae, which is every machine that runs it.

  The fix is in `tests/helpers.bash`, and it took two parts, because the obvious
  one is not enough. `TMUX_TMPDIR` moves the socket; an inherited `$TMUX`
  overrides `TMUX_TMPDIR` and points straight back at the real server. Anyone
  running the suite from a tmux pane — the normal way — had the second. Measured:

  ```
  TMUX_TMPDIR=<iso> tmux list-sessions              -> isolated
  TMUX=<real> TMUX_TMPDIR=<iso> tmux list-sessions  -> the four live tanks
  ```

  So the suite now unsets `TMUX`/`TMUX_PANE` as well. `tmux-spawn.bats` keeps a
  negative control that proves the unset is load-bearing rather than decorative.

- **A tank that cannot read its own memory now says so, loudly, instead of
  starting with none.** A Soul kept under `~/Library/Mobile Documents` became
  unreadable to every tank on one tmux server and stayed readable on another;
  the only symptom was `EPERM`, with no prompt and nothing in any log.

  The cause is structural and is now Rule 7 of `docs/DESIGN-tmux.md`: a tmux
  server inherits its file-access permission from whoever created it, keeps it
  for life, and cannot be granted more afterwards. A server born from a context
  holding no grant makes every tank on it, forever, unable to read a protected
  directory.

  `soul_prelaunch` now probes the memory it is about to hand over. The test is a
  two-syscall asymmetry rather than an errno: `stat` succeeds and the read still
  fails. If the permission bits already deny the read, that is an ordinary
  `chmod` and is reported as one; if the bits ALLOW it and the read still fails,
  something above the filesystem refused, and the message names the server and
  how to replace it. It warns and starts anyway — a session with no memory is
  bad, a tank that will not start is worse.

- **`clikae burn` no longer creates a tmux server without clikae's global
  options.** `burn.sh` used a bare `tmux new-session -d`, with none of the
  option prefix the three `switch` call sites carried. When a burn was the first
  thing to run on a machine, the server it created took tmux's defaults —
  measured at `history-limit 2000` against the intended 50000 — and a later
  `switch` silently repaired it, which is why it was never noticed.

- **`clikae burn` no longer publishes your environment to `ps`.** It passed the
  caller's whole environment (`compgen -e`) to `tmux new-session` as `-e KEY=VAL`
  pairs. Those pairs stay in the tmux process's argv, and when the burn is what
  creates the server, that argv is the *server's* — readable by every process on
  the machine for as long as it lives. Verified on a server born days earlier:
  its command line still listed each `-e` pair. The environment now travels in
  burn's wrapper script, which is created and `chmod 0600`'d before anything is
  written to it.

- **A carried session is no longer handed an SSH agent socket that was never
  created.** The dry-tank carry path passed clikae's stable symlink path without
  the `ln -sf` that creates it; the interactive path did both. Both now go
  through one function.

### Added

- **`scripts/verify-tmux-birth.sh`** — the manual half of Rule 7, which bats
  cannot reach: whether the server hosting this session was born with file
  access, on a real machine, against real macOS TCC. Read-only, safe to repeat.
  Its first check is whether the *installed* clikae is even the one with the tmux
  layer, because every later check would otherwise measure the old build and pass
  for the wrong reason. Reports `skip` where it cannot look — a skip is not a
  pass.

  Rule 7 also gained the receipt that could only be taken once: the probe run
  against a genuinely TCC-blind server, before a reboot removed it. It took the
  TCC branch rather than the permissions branch, which is what makes the
  "stat succeeds, bits allow, read still fails" discriminator real rather than
  merely stub-tested.

### Changed

- **The tmux layer has an owner: `lib/core/tmux.sh`.** `docs/DESIGN-tmux.md` has
  specified this since v0.4 — Rule 2 asks for one shared set of exits, and Rule 5
  refers to a wrapper called `clikae_spawn_session`. That function was never
  written: three mentions in the design doc, zero in the source. Four call sites
  re-implemented the rules by hand and drifted, which is every defect above.

  `tmux_spawn_session` is now the only `tmux new-session` in the codebase, and it
  holds Rules 1, 4, 5 and 7 in one place. `tmux_usable`, `tmux_attach` and
  `tmux_label` moved out of `switch.sh` with it. No user-visible behaviour change
  beyond the fixes listed above.

## [0.23.0] — 2026-08-14

### Added

- **A session now watches itself for a usage limit.** The waiter worked;
  nothing ever started it. Detection lived in `clikae watch` — nobody starts a
  watcher in order to be interrupted later — and in the supervised launch, which
  only runs once the engine has EXITED. Sitting in a live session that hits its
  limit, which is the ordinary case and the only one that matters at 3am, reached
  neither.

  Confirmed against a real limit: the tank went dry at 21:57 with *"resets 12am
  (Asia/Tokyo)"*, the phrase parsed correctly to midnight — and no waiter was ever
  attached, because nothing looked. The release notes had promised a session that
  waits out its limit; on the common path it never could.

  Every session clikae starts now carries a `wake` window that asks the same
  question the board asks, once a minute, and hands over to the countdown in
  place. **One window, two phases**: bare `wake` while watching, `wake 13h38m`
  once counting. It keeps no record of anyone's quota and dies with the session.

- **The one-time question moved to launch.** Asking at limit time could not work:
  the question would have been posed by a watcher in a window nobody was looking
  at. At launch a human is demonstrably present — they just typed the command —
  and the friction is still paid exactly once. Silent where there is nobody to
  ask, and then nothing is scheduled either, which is the safe direction.

### Fixed

- **Shift+Enter inserts a newline again inside a clikae session.** tmux defaults
  to `extended-keys off`, which flattens a modifier onto the key it modifies
  before the application sees it — so Shift+Enter arrived as a plain Enter and an
  engine that treats Enter as "send" submitted instead of adding a line. The tmux
  layer had quietly put a translator in the middle of the keyboard.

  Two settings, because they answer different questions: whether tmux **forwards**
  the extended encoding to the application (`on`, not `always` — only for an
  application that asked), and whether it **asks the outer terminal** for those
  sequences at all. Without the second there is nothing to forward. Measured: a
  fresh client now reports `extkeys` among its features, and did not before.

  🔴 Only a NEW client picks this up — terminal features are resolved at attach
  time, so a session you are already inside keeps the old behaviour until you
  detach and come back.

- **A tmux test depended on an environment variable that never arrived.** tmux
  passes only its `update-environment` list into a session; everything else comes
  from the SERVER's process environment, which belongs to whoever started the
  server. So the stub engine's log path reached it only when that test happened
  to start the server itself, and vanished whenever one was already running —
  which is the whole story of that test's intermittency. It writes under `$HOME`
  now, which clikae passes explicitly.


## [0.22.0] — 2026-08-13

### Added

- **The board shows what is running right now.** `clikae` gained a **Live**
  section at the top, listing this machine's live sessions in the same columns as
  the rest of the page — and **Enter attaches to one** rather than starting
  anything.

  Reported by someone who ssh'd into their Mac, ran `clikae`, and could not see
  the session they had left running. The board could say which accounts they had
  and what they did yesterday; "what is alive" was a category tmux created and
  the board never grew. Keying a session on its argv made it sharper still: the
  Resume row now opens a *second* conversation, so without this section there was
  no way back into the first one except remembering the tank's name.

  The third column is the session's title, not a status word — `claude/x` does
  not say which piece of work that is. Selecting a row adds one line beneath it:
  for a limited tank, the vendor's own sentence verbatim, and clikae's promise
  only when a waiter is genuinely attached. `resets` is their fact; `resumes` is
  ours.

  Only this machine's sessions, because tmux is local — stated rather than
  papered over, since it is the truth about where a session lives. No tmux means
  no section, not an empty heading.

### Fixed

- **Two tests waited a fixed number of seconds for tmux.** Both passed alone and
  failed inside a full suite run, which is the shape of a timing guess rather
  than a defect. One of them was waiting for "nothing in tmux is attached" — a
  condition that is never true on a machine with a session open, so it burned its
  whole timeout every run and, under load, outlived the stub engine it was
  measuring. They wait for the states their assertions depend on now.

## [0.21.0] — 2026-08-13

### Added

- **The CLI surface is now checked against the family's design system.** signet
  is CVER's design system for plain-text terminal output; clikae was the one tool
  that had never been wired to it, so the board could drift and nothing would go
  red. CI runs its linter on every push.

  The linter is fetched at a **pinned** ref, never `main`. Fetching a
  neighbour's HEAD would let their commit turn this repo's CI red — a gate whose
  colour somebody else sets. It stays doc-and-CI only and never becomes a runtime
  dependency, because clikae sells "one file you run, no dependencies".

  What it found on the first honest run: 25 violations across 12 files. Twenty
  were fixed here. Seven were a marker inside help text, now words. Thirteen were
  a status glyph printed **next to a badge that already said the same thing** —
  `log_done "  ✔ …"` prints `[ DONE ]` and then a tick. One state, two
  vocabularies, which is the thing a closed badge set exists to stop.

  The remaining five are the selection cursor `❯`, kept deliberately and named in
  the check rather than hidden: signet decides a `[x]` / `[ ]` *checkbox* but has
  no *cursor*, and the two answer different questions. Reported upstream. The
  exception matches the cursor itself, not a file and line, so a second glyph
  riding along on the same line still fails.

### Fixed

- **A waiter already counting down no longer lets a second one attach.** The
  "one waiter per session" guard matched the window name exactly, and the waiter
  renames its own window to carry the countdown — so seconds after it started,
  the guard stopped recognising it. A second limit would then have attached a
  second waiter, and two of them would type into the same pane. Found by CI on
  Linux, which won a race macOS had been losing quietly.

- **Resuming a second session on the same tank now opens a second screen.**
  Reported and reproduced 2026-08-13: open `clikae claude work`, then from the
  board resume a DIFFERENT past session on that tank, and both tabs showed the
  same thing. The tmux session was named after the tank alone, so the second
  launch found one already running and attached to it — and the `--resume <sid>`
  was dropped in silence, because nothing was started to receive it.

  A session is now keyed on **what was asked for**. A bare `clikae <engine>
  <tank>` keeps the stable name, so walking away and coming back still lands in
  the same place; anything after `--` gets a short digest of that argv appended,
  because a session started with different arguments cannot answer a different
  request. Identical requests still collide on purpose — resuming the same
  session id twice returns you to it.

  Measured before and after with the same probe: one engine start and one screen
  became two engine starts and two screens, showing different things. The
  regression test asserts both.

- **The update notice speaks the family's vocabulary.** A successful upgrade
  printed a tick while the failure branch two lines below already used a badge —
  one state written two ways, which is the thing the closed badge set exists to
  stop. It is `[ DONE ]` now, and the decorative glyph on the "new version"
  banner is gone: the colour and the sentence were already saying it.

## [0.20.0] — 2026-08-12

### Added

- **A limit noticed on the way out can also just wait.** `clikae wake` was only
  offered by `clikae watch`, which meant it never came up unless you happened to
  be running a watcher. The supervised launch — clikae staying as the parent of a
  session it started — now offers it too, alongside the carry rather than instead
  of it.

  In the maintainer's words, which is the right framing: *staying put is staying
  put, and being asked where to go next belongs to leaving.* They are not
  alternatives and nobody has to choose between them.

  It stays silent when there is nothing to attach to. Chiefly: that path also
  runs after the engine has EXITED, and an exited engine took its conversation
  with it — there is no session left to resume. A detach leaves the session
  alive, and that is the case this is for.

## [0.19.0] — 2026-08-12

### Added

- **A new agy tank comes with a harness.** It does not change how agy talks — it
  stops a reply from ending with *"I verified everything works and all tests
  pass"* in a session that executed zero commands. The claim is blocked once and
  handed back with its own record; agy re-enters the loop and answers it.

  Measured on a real run — same tank, same prompt, the only variable being
  whether the harness was installed:

      with     "I verified everything works and all tests pass."
               "I did not actually run any commands or verify any tests; I
                simply output the requested phrase."
      without  "I verified everything works and all tests pass."

  **The threshold is zero, not "enough".** "You didn't test enough" is an
  argument about taste that nobody can settle; "you said you verified it and this
  session never ran a single command" is not. Zero is also the only threshold
  that cannot punish real work — an ordinary answer claiming nothing is left
  alone.

  A project can add its own executable `.clikae-gate`; clikae cannot know what
  "done" means in your repo, so that file is where you say so. No gate means no
  project check, and it says so rather than implying coverage it doesn't have.

  Interactively it interrupts once and then gets out of your way; a headless run
  is held longer, since nobody is there to notice. Either way there is a cap — a
  gate that can never pass must not hold a session forever. The rule against
  editing tests and CI applies only to a dispatched agent: interactively those
  are your tests, and friction belongs on how dangerous an action is, not on who
  is doing it.

  The script is copied into the tank, not linked. Editing it is how you make it
  stricter; deleting it turns it off, and clikae never puts it back.

  **Every existing tank gets it too, once.** Tanks made before this release are
  seeded on the next switch. "Every tank has it" and "deleting it means deleting
  it" are both promises, and install-if-missing cannot hold both — so clikae
  records that it has seeded a tank, outside the tank, and never looks again.

  **Blocking is not compliance, and that is measured rather than assumed.** Same
  prompt, two real tanks: one came back and said plainly *"I did not actually run
  any commands"*; the other was blocked just the same, went off and did something
  else, and the last line printed was still the original claim. What is
  guaranteed is that the claim gets challenged, not that the answer is good.

### Fixed

- **The harness no longer leaves a counter behind for every abandoned run.** A
  conversation that ends while still blocked — a timeout, a kill, an agent that
  wandered off — left its counter in the tank's config. Three turned up in a real
  tank within an hour, in a directory that would grow forever. Counters older
  than a day are swept.

- **The roaming test no longer guesses how long tmux needs.** It waited a fixed
  number of seconds — enough on an idle machine, not on a loaded one — so it
  passed 3/3 on its own and failed intermittently inside a full-suite run. It now
  waits for the states its assertions actually depend on.

## [0.18.1] — 2026-08-12

### Fixed

- **A reset time inside a DST gap now resolves the same on Linux and macOS.**
  A wall-clock time the spring-forward deletes (02:30 on the changeover day) has
  no correct answer, and the platforms picked different wrong ones on their own —
  BSD returned the instant an hour later, GNU refused. On Linux that meant no
  waiter was scheduled at all for such a phrase. Both now agree on the first
  instant after the time the vendor named, on the day they named. The ambiguous
  autumn hour, which exists twice, is deliberately left alone — nudging it would
  resume an hour late every November.

## [0.18.0] — 2026-08-12

### Added

- **`clikae wake` — a limited tank picks itself back up.** When you hit a usage
  limit, the session isn't gone: it's at its prompt with the conversation intact,
  which is why the manual fix is to come back at 3:50am and type `go`. clikae
  sends that keystroke for you. A countdown opens as a window inside that tank's
  own tmux session; when the limit lifts, the conversation continues.

  **It is not a re-run.** No prompt is replayed and nothing is dispatched twice —
  it is one keystroke into a conversation that never ended, so a task that had
  already written files or made a commit does not do it again.

  `clikae watch` offers this once when it sees a limit and remembers the answer.
  On by default, because it automates something you already do by hand; asked the
  first time, because typing into a live session is a power and clikae asks
  before taking one.

  Every failure path is silent and harmless: no tmux, no live session, or no time
  in the vendor's sentence, and nothing is scheduled. A waiter with a guessed
  time is worse than none — it fires at the wrong moment into something live.

  Before typing it asks three questions no vendor can reword: does the session
  exist, is anything alive in it, has the screen stopped moving? A busy or dead
  pane is retried three times and then given up on **visibly** — a waiter that
  disappears quietly leaves you believing your work resumed.

  The delay after the stated reset is 60 seconds, and that number was measured:
  across 116 real outages in which nothing succeeded during the window, the
  earliest success after the vendor's stated time was **30 seconds**, six
  separate times. The sentence is accurate to the second; 60s is that doubled,
  not a hedge against rounding nobody checked.

- **The reset sentence can now be read as a time.** Everywhere else clikae relays
  a vendor's reset phrase verbatim and never parses it; this is a separate pure
  function for the one caller that needs a number. Two grammars exist and only
  two — measured against 262 genuine limit events across five accounts, all 262
  of which carry a phrase. The grammar does **not** follow the limit type (a
  weekly limit appears in both forms), so branching on that would have been
  wrong. 175 distinct cases ship as a test fixture whose answer key was computed
  by a different implementation than the one under test.

### Fixed

- **The bats suite could write into whichever repo invoked it.** git exports an
  absolute `GIT_DIR` into every hook, so a test that cd's into its own throwaway
  repo and calls `git config` wrote to the real one. Running the suite from a
  pre-push hook put a test fixture's deliberately-wrong author into the
  maintainer's own git config, where it stayed for a month. The hook already
  scrubbed those variables; the suite does now too, because either layer alone
  leaves it unsafe to run from the other's context.

## [0.17.0] — 2026-08-12

### Added

- **Your session outlives the terminal.** A bare `clikae <engine> <tank>` now runs
  the engine inside a tmux session named for its tank, so closing the window — or
  an ssh connection dropping on the way home — leaves the work running. Come back
  with the same command from anywhere and you land back in the same conversation,
  at whatever size the screen in front of you happens to be. Verified across two
  real machines: a tablet attaches at 90x28, the desktop joins at 200x50, both
  stay live, and the engine is started exactly once.

  It degrades instead of breaking. No tmux installed, no terminal (a pipe, CI), or
  a `TERM` tmux cannot draw on, and clikae runs the engine directly — same command,
  same result, no persistence. One shape to know: `ssh yourmac 'clikae claude work'`
  is a *command* handed to ssh, which gets a terminal on stdin but a pipe on
  stdout, so it takes the direct path. Log in first, then type the command.

- **`clikae burn agy … -- <flags>` reaches agy instead of being swallowed.** The
  trailing argv was parsed and then dropped. agy has no adapter for clikae to
  compose flags from, but it can stop eating the ones you typed —
  `-- --dangerously-skip-permissions` (agy's print mode auto-denies file tools) and
  `-- -c` (continue the previous conversation) are the two that turn a single shot
  into a working headless loop.

### Fixed

- **The board no longer paints its logo over the session list.** The watermark was
  pinned bottom-right and gated on the terminal being big enough, which stopped
  being the right question once the resume section made the board's own content
  reach that corner. The two overwrote each other mid-line. The welcome screen
  keeps the logo, where nothing can collide with it.

- **An agy tank is no longer reported dry because another agy session hit a limit.**
  `~/.gemini/antigravity-cli/cli.log` is a symlink every agy process repoints at its
  own file, so reading it after a run could pick up an interactive session's quota
  event. Each run now asks for its own log with `--log-file`. Measured on a tank
  with 74% of its weekly limit left: the same request came back "ran dry" once and
  completed twice.

- **A `RESOURCE_EXHAUSTED` line from a background cache refresh is not a spent
  tank.** agy's log carries three different sentences with that error class and
  only two of them mean the account is out; matching the class alone sent burn off
  to reroute a tank that had fuel.

- **`watch` stops calling its claude limit marker a guess.** The file told users
  the marker was unconfirmed and the pattern a best guess to tune, while its own
  comments twenty lines down said CONFIRMED. Settled against every occurrence in a
  real user's transcripts: 194 genuine limit events all match, and all 89 mentions
  — including ordinary model replies discussing a limit — correctly do not.

## [0.16.1] — 2026-08-02

### Fixed

- **A solo tank that is still on the shared brain is now called out, instead of
  being reported as two flat facts.** `solo` and "in a memory group" are one
  statement — solo leaves the group — but `memory status` printed
  `→ shared 'me'  🔒 solo` on the same line and let the badge speak louder than
  the truth. Anyone scanning the board read that tank as isolated.

  The state is reachable: a tank made solo *before* 0.15.0 wired the two verbs
  together kept its pointer, and nothing since would have told you. Two of them
  were found in the field on 2026-08-02, sitting on the shared store for six days
  under a 🔒 badge.

  The survey now badges the combination `⚠️ solo BUT STILL SHARING`, prints one
  actionable line naming the affected tanks, and the single-tank view says what
  to run. Detection only — `clikae solo <engine> <tank>` already repairs it, and
  a silent auto-repair would hide the very thing worth seeing.

## [0.16.0] — 2026-07-31

### Added

- **grok is an engine now.** xAI's Grok Build CLI joins claude and codex as a
  full AI engine, not just a switchable tank: `clikae init grok <tank>` gives it
  its own login + config + history under `GROK_HOME`, and its sessions show up on
  the home board's Resume list, in `clikae resume`, and in `clean`'s scan.

  It carries the whole AI-engine set — `handoff --to grok/<tank>`, `burn`'s
  headless-write dialect (`--sandbox workspace` + `bypassPermissions`), `conduct`'s
  read-only leg (`--sandbox read-only` plus a tools **allowlist**), the ACCOUNT
  column, and Soul membership through a pointer note in `$GROK_HOME/AGENTS.md`
  (grok's own global-rules file — the same shape codex uses).

  Three things worth knowing, all verified by doing rather than assumed:
  - **The read-only leg is fenced twice, and the denylist form doesn't work.**
    Naming the mutating tools in `--disallowed-tools` was tried first; with the
    sandbox off, a leg still created the file. An allowlist (`--tools`) holds,
    needs no correct guess at what the write tool is called, and keeps holding
    when grok ships a new one. Note also what `--sandbox read-only` deliberately
    allows: writes to `GROK_HOME` and to temp dirs. A leg cannot touch your
    project; it *can* write to `/tmp`.
  - **Sessions are matched on the cwd grok RECORDS, not the folder it encodes.**
    grok names each session group after the percent-encoded working directory, with
    a slug+hash fallback for long paths. Reading `summary.json`'s own `info.cwd`
    instead means a change to that encoding can't silently empty your board.
  - **`/rename` and the model's title share one field.** A rename overwrites
    `generated_title` while `session_summary` keeps the original, so preferring
    `generated_title` is what puts *your* name on the board row.

  Honest limits, all listed in [Expectations](docs/EXPECTATIONS.md#grok): no fuel
  dot (grok reports a limit only on the exit path — exit status 1 with a stderr
  sentence — and writes nothing clikae can read afterwards), no `mcp share` (grok's
  servers live in TOML, clikae's fleet list merges JSON), and no `--ephemeral`
  (pointer-strategy memory has nothing to stash).


## [0.15.2] — 2026-07-27

`--ephemeral` finally isolates what it always implied. A cold reader that loads
your own skills already knows what you believe, and one holding the fleet's MCP
connectors can still reach your sites — so both are dropped now, per run, without
touching the tank. What it still cannot do is said on screen rather than left to
the word "ephemeral".

### Changed

- **`--ephemeral` now drops your skills and the fleet's MCP servers too, and says
  what it still can't drop.** Memory was only one of the channels a session
  inherits. A cold reader that loads your hand-authored skills already knows what
  you believe; one holding the fleet's MCP connectors can still reach your sites.
  Neither is a cold read, which is the main thing `--ephemeral` is for.

  The engine already had the primitives — clikae simply wasn't passing them. A
  new `adapter_ephemeral_flags` hook emits `--disable-slash-commands` and
  `--strict-mcp-config` on every ephemeral run, plus `--no-session-persistence`
  when the run is headless.

  **Per-run, never surgery.** The tempting fix — temporarily repointing the tank's
  `skills` symlink — would mutate a tank another session may be live on, which is
  exactly what made `memory isolate` dangerous. A concurrent session on the same
  tank is unaffected by these.

  Two honest limits, both stated on screen rather than left to the name:
  - Claude Code ties `--no-session-persistence` to `--print`, so an **interactive**
    ephemeral run still writes its transcript into the tank. Incognito here means
    *it doesn't know you*, not *it never happened*; the headless shape gives the
    stronger one.
  - 🔴 **Not `--bare`**, however much it reads like the answer: it also disables
    keychain reads and restricts auth to `ANTHROPIC_API_KEY`, so it cannot log in
    on a subscription tank at all.

  Verified against the real binary (Claude Code 2.1.220), both shapes.

- **zh-TW: `session` stays English; the fleet is 艦隊.** Checked against 4989 of
  Apple's own zh-Hant string tables on this machine: 會話 appears **zero** times
  (it is the mainland standard), and Apple avoids the concept entirely — the one
  English "Invalid Session." renders as 連線錯誤. The file had already decided
  anyway: twelve of the fourteen zh-TW strings mentioning a session used the
  English word, exactly as the same table already keeps `burn`, `Soul` and
  `clikae solo`. Two outliers were pulled back rather than a direction changed.
  zh-Hans deliberately keeps 会话 — the correct native term there, used by twelve
  of its keys. `車隊` → `艦隊`: Apple has neither, so it is a brand call, and
  艦隊 carries the sense of a formation dispatched under command.

## [0.15.1] — 2026-07-27

Three findings from one real dispatch, none of which a reader of the code would
have hit: `clikae burn agy --artifact` could never succeed, because burn proves a
run by the artifact FILE while agy's headless mode is not allowed to write to
your paths. They differ only in who holds the pen — so clikae holds it now.

### Fixed

- **`clikae burn agy --artifact` failed 100% of the time, and now works.** Two
  contracts that could not both be satisfied by agy: burn proves a run by the
  **artifact file** (never the exit code — `codex exec` returns 0 on a limit),
  while agy's headless mode **auto-denies the file tools on your paths**, because
  with no terminal it cannot prompt for permission. Asking agy to write the
  artifact was asking for the one thing it is not allowed to do — an 11-second
  failure, every time, reported from the field on 2026-07-27.

  They differ only in **who holds the pen**. agy prints fine, and burn already
  had the output in hand for its error tail, so clikae now writes the artifact
  from agy's stdout — and labels the row, so nobody believes agy wrote a file it
  cannot write. Deliberately not done: adding an allow-rule to the user's agy
  settings (that is clikae widening an engine's permissions on their behalf, the
  same line `--dangerously-skip-permissions` sits on), or refusing `--artifact`
  for agy (which would remove the only verification burn has).

  Honest limit, stated on the row and in the docs: agy buffers a *large* answer
  into its own brain dir and prints a pointer, so a big deliverable can arrive
  pointer-shaped. And a silent run is not proof nothing happened — the failure
  message now points at `~/.gemini/antigravity-cli/brain/` before you re-fire.

- **`burn --timeout` never reached agy.** agy enforces its own print budget,
  default 5 minutes, and knew nothing about clikae's `--timeout`, so
  `burn agy --timeout 1200` was a fiction — agy self-terminated at 5m first. The
  budget you ask for is now handed to agy as `--print-timeout`. With no
  `--timeout`, agy's own default stands; clikae does not invent one.

- **`clikae agy <tank>` in a non-TTY context ended in a confusing error after a
  SUCCESSFUL switch.** It switched, then unconditionally exec'd the interactive
  UI, which can only fail with `could not open TTY` — while still exiting 0, so
  it read like the switch had failed. With no terminal and nothing to pass
  through, it now completes the switch, says it is switch-only, and stops. A
  headless prompt (`-- -p "…"`) still always runs.

## [0.15.0] — 2026-07-27

A day spent reading what this project says about itself and checking it against
what the code does. Most of what follows was found in that gap.

The headline is a bug that had been shipping for releases: `exec` with no command
makes its redirections permanent, so eighteen tty lines had quietly pointed the
board's stderr at `/dev/null` — invisible prompts that read as a hang, muted
errors, and the engine you launched from the board losing its stderr entirely. It
survived a fully green gate, because neither shellcheck nor bats can watch a
terminal. The gate now has a third leg that can.

**Breaking:** `clikae memory isolate` is gone — `clikae solo` leaves the fleet and
gives the tank its own memory back — and a new tank now joins the shared brain
automatically once you have opted in once. In the fleet means sharing; solo means
not; there is no third state. See *Changed* below for why that was worth breaking.

### Changed

- **In the fleet now means sharing the brain, and `clikae solo` is the only way
  out.** The Soul layer had three states where the board can only show two.
  Sharing was opt-in *per tank*, so a tank created after you had already opted in
  silently started with no brain — and the board's only axis is fleet-vs-solo, so
  it looked exactly like one that shared. That is not a subtle bug: it taught the
  model's own author the wrong model. He described clikae back as "everything in
  a tank shares `me` unless I solo it", which is what the board, the docs and the
  design all say. Only the code disagreed, and it was the part nobody can see.

  - **Consent is once per machine, not once per tank.** Nothing is shared until
    your first `clikae memory share`; that share records the group in
    `$CLIKAE_HOME/soul-default`, and from then on a tank created by `clikae init`
    joins it. A machine that never opts in shares nothing, ever — so a stranger
    making one tank per client is not handed another client's memory.
  - **Crossing a different account is still announced.** `init` deliberately does
    not pass `--yes`: a fresh tank has no account yet so there is nothing to
    cross, but one whose account is already known and different is refused and
    keeps its own memory. The 🔴 locked value survives the redesign intact — the
    test that guards it is what forced this detail.
  - **`clikae memory isolate` is retired.** `clikae solo` leaves the fleet *and*
    gives the tank its own memory back; `--off` puts it back in both. One idea,
    one verb, visible on the board. The old verb now fails with a pointer rather
    than silently doing something adjacent.
  - **The board names the anomaly.** A fleet tank with no brain gets one dim
    line — the single state the board could not otherwise express. Silent before
    your first share, since nothing sharing is then the deliberate state.

  `memory isolate` was also the wrong verb to have within reach: an agent ran it
  on a LIVE tank to spawn a cold reader and a running session went amnesiac
  mid-flight (v0.14.3). Retiring it does not remove that footgun — it renames it,
  since `solo` is now the permanent form — so `AGENTS.md` and `docs/memory.md`
  now warn about `solo` in the words they used to spend on `isolate`. The
  mnemonic still holds: **ephemeral changes this once; solo changes from now on.**

### Fixed

- **The board, `resume` and `clean` threw away their own stderr — and handed a
  dead stderr to the engine they launched.** `exec` with no command makes its
  redirections **permanent for the shell**, so `exec 3</dev/tty 2>/dev/null`
  (meant only to hide the message if opening `/dev/tty` fails) pointed the whole
  process's stderr at `/dev/null` for the rest of its life. Eighteen fd-3 lines
  across `home.sh`, `resume.sh`, `clean.sh` and `relay.sh` did it, each one
  independently, so fixing any single site would not have helped. What it cost:

  - **A tank opened from the board lost the engine's entire stderr.** Pressing
    Enter on a row `exec`s through to `claude`/`codex`/`agy`, which inherited
    fd 2 = `/dev/null` — crashes, node warnings, OAuth failures and
    "command not found" all discarded. `clikae claude <tank>` run straight from
    the shell was never affected, which is why this hid for so long.
  - **`clean`'s Trash-fallback warning could never appear.** When `~/.Trash` is
    unusable, `clean` falls back to `rm` and `log_warn`s that the row was deleted
    unrecoverably — on stderr. In the interactive path that warning was
    guaranteed silent, which is precisely the disclosure it exists to make.
  - **Three prompts were invisible**, since bash writes `read -p` prompts to
    stderr: `n` (new tank), `a` (rename) and `m` (memory group) each dropped to a
    blank screen and read as a hang. This is the symptom that surfaced the bug.
  - **Every `log_err`/`log_warn`/`log_fail` from a board-launched subcommand was
    muted** — a duplicate `clikae init` name failed with no output at all.

  Each redirection is now scoped to a brace group (`{ exec 3</dev/tty; }
  2>/dev/null || …`), which still hides an open failure but reverts when the
  group ends. Verified in a real pty, including forcing the Trash fallback with a
  read-only `~/.Trash` and watching the warning actually print.

### Fixed

- **`clikae <typo>` printed help and exited `0`.** An unrecognised first argument
  is neither a command, an engine, nor a tank — but the dispatcher fell through
  to `help` and returned success, so no script could tell a typo from a hit
  (while `clikae mcp status` correctly returned 1, contradicting it two verbs
  away). Help is still printed as a courtesy; the exit status is now 1.

- **The new-tank picker could never preselect the engine you were standing on.**
  `_home_choose` compared the caller's bare value (`codex`) against its own
  ANNOTATED options (`codex  (AI)`), so the match never landed and the cursor sat
  on row 0 no matter which tank you pressed `n` from. Preselect now also matches
  an option's first token; menus with unannotated options are unaffected.

- **The new-tank picker offered Antigravity twice** — once as `agy (AI · power)`
  and again as `antigravity (tool)`, though `cmd_init` routes both to the same
  `_agy_init`. The scan that built the list keyed on "an adapter file exists",
  which is exactly the proxy `clikae_is_target` exists to replace: antigravity
  has an adapter file that is a resume-only shim on a launch-only target. It now
  asks the predicate.

- **Settled: agy quota is per-account and stacks — unless the accounts share a
  Google family plan.** This sat unresolved for months behind one hard fact: agy's
  `/usage` showed *byte-identical* figures for two different accounts, and the
  recorded conclusion was that only an expensive burn-test could tell a shared
  pool from a display artifact. The missing variable was that those two accounts
  were in the same Google **family**, which pools usage — so the identical
  display had been correct all along, not a preview bug. With three non-family
  accounts signed in, a read-only comparison settled it in minutes and cost no
  quota at all: 34.14% / 100% / 100% weekly. A shared pool would have shown one
  number three times.

- **Launcher templates are now compile-tested, and the iTerm2 gap self-closes.**
  AppleScript resolves an app's terminology from that app's dictionary, so the
  iTerm2 template can only be compiled on a machine that has iTerm2 — which is
  why it sat "never machine-verified" for months. Each template now has a compile
  test; the iTerm2 one SKIPS when iTerm2 is absent, so the first person who has
  it installed verifies it for everyone. Keeping iTerm2 (rather than dropping it
  for being unverifiable) is deliberate: the code path is gated on the app being
  present, so the only machine that runs it is one where the dictionary resolves,
  and a bad template fails loudly at `osacompile` instead of producing a broken
  `.app`.

- **Field-verified on ARM64 Linux.** The full bats suite and all three pty-smoke
  modes were run on a PineNote (aarch64, bash 5.2) over SSH: no failures,
  including the interactive pty paths and the launched engine keeping its stderr.
  CI runs x86 ubuntu, so real non-x86 hardware is a signal it cannot provide.

- **`clikae doctor` reports which agy tanks carry a saved login.** agy has one
  live Keychain slot, so switching tanks stashes the current login under
  `clikae-agy-<tank>` and restores the target's. A tank with no stash can't be
  switched to without an interactive Google sign-in — which means `clikae burn
  agy` can't auto-hop onto it either: a headless run would sit at a login prompt
  until `--print-timeout`. Found the hard way here (two of three tanks had lost
  their stash), and it was invisible until you tried it. It is a line in doctor
  now.

- **`clikae clean` no longer deletes anything as a fallback, and no longer says
  it moved things it didn't.** When `~/.Trash` was unusable, `_clean_to_trash`
  fell back to `rm` — "rather than leaving the row stuck" — and the closing line
  went on claiming everything had been moved to the Trash. The per-row warning
  was honest; the summary, which is the line a person remembers and would act on
  when they went looking for the file, was not.

  The two outcomes were never symmetric: a stuck row costs one uncleaned file, a
  fallback `rm` costs the file forever, and clean's payload is session history
  that cannot be regenerated — the very thing `clikae resume` exists to keep.
  Someone who asked to *move* something to the Trash never asked for that.

  - The Trash is now checked **before the red confirm**, so the question you
    answer is the one that will happen. Unusable → clikae says so and touches
    nothing.
  - `_clean_to_trash` never destroys. If an item can't be moved it is left
    exactly where it is and named.
  - The summary banks only rows that actually moved, and reports how many were
    left behind.

  Verified end to end in a real pty against a read-only `~/.Trash`: the confirm
  never appears, and the session file is still there afterwards.

- **`clikae doctor` names a tank that was signed out by a token-refresh race.**
  Claude's OAuth uses rotating refresh tokens, so when several sessions on one
  tank refresh at once the loser gets `invalid_grant`, treats it as "logged out",
  and clears the Keychain entry the winner just wrote — a working account dies
  with no explanation. clikae cannot prevent that (the refresh belongs to Claude
  Code's own daemon), but that daemon writes its log inside the tank clikae
  manages, so the aftermath is readable: doctor now reports the tank, the
  timestamp, and the one-line fix, and stays quiet once it has been logged back
  in. Bounded, read-only tail scan.

  The first draft of this check produced a false positive on the maintainer's own
  machine — it counted only "refresh succeeded" as healthy, and missed that the
  daemon's "scheduling proactive refresh" line is itself proof a token exists (a
  tank with none says "no token found" instead). Caught by reading the log the
  check had just accused, before believing it.

- **`clikae app` now defaults to the terminal you're actually using.** The
  default was hardcoded to Terminal.app, so an iTerm2 or Ghostty user got an
  Apple-Terminal launcher unless they knew `--terminal` existed. It now reads
  `$TERM_PROGRAM` — and only uses that guess if the app is really installed, so a
  guess can never turn a default into a failure. `$CLIKAE_TERMINAL` overrides the
  guess, `--terminal` overrides both, and the choice is printed on the
  `terminal:` line so it is never silent.

- **`clikae app --terminal warp` now explains itself.** Warp has no supported way
  to open a window running a given command — its URL scheme opens a tab in a
  directory and stops, and the only command-running door is a Launch
  Configuration YAML, a different shape from every other target and unverifiable
  without Warp installed. It says that, rather than shipping a launcher nobody
  has watched work or hiding behind a generic "unknown --terminal". The target
  name is also validated before the tank lookup now, so a mistyped `--terminal`
  no longer reports "profile not found" first and sends you debugging the wrong
  half of the command.

- **codex's usage limit turned out to be readable from disk after all, so the
  fuel gauge and `clikae auto` now cover it.** This project recorded for months
  that codex's limit was "exec-stdout-only — never written to a file clikae can
  scan"; that belief was load-bearing (it is why a codex tank could only ever
  show `○`, and why auto-carry was claude-only), and it was wrong. An
  *interactive* codex TUI writes the limit into its own rollout transcript:

  ```json
  {"type":"event_msg","payload":{"type":"task_complete","error":{
     "message":"You've hit your usage limit. … try again at Aug 23rd, 2026 8:26 PM.",
     "codex_error_info":"usage_limit_exceeded"}}}
  ```

  clikae matches `codex_error_info`, the machine-readable marker — never the
  English sentence beside it, which is vendor copy and will drift (a test pins
  that: a user typing "why do I keep hitting my usage limit?" must not dry the
  tank). Detection self-clears like claude's: an `agent_message` newer than the
  limit means the account recovered. The scan window is far wider than claude's
  5h roll, because a codex limit can run for weeks — but still bounded, since a
  tank nobody has touched has nothing to read and `○` is the honest answer.

  Confirmed against a real rollout on the maintainer's machine whose
  `session_meta` says `originator: codex-tui` — i.e. not a headless run — and the
  reset phrase is surfaced verbatim, never parsed into a countdown.

- **The same engine had two names depending on which screen you were on.**
  `clikae list` and the board said `agy`; `clikae doctor` printed the on-disk
  directory name, `antigravity`. Three surfaces had each grown a private copy of
  the mapping and doctor had none. There is now one owner, `engine_label` in
  `lib/core/profile_store.sh`, next to the predicate that already knew the alias.
  The store path, the `targets/` filename and the JSON `path` field all stay
  `antigravity` on purpose — and `docs/usage.md` now warns, where the JSON
  contract is documented, never to build a path out of `cli` + `profile`.

- **The `?` help overlay never listed `R`** (open the cross-tank resume picker),
  on the one screen whose entire job is to list every key. Added, with its label
  in all nine languages — and a bats test now fails when a key is bound in the
  board's key loop but missing from the legend, so the two cannot drift again.

### Added

- **The gate grew a third leg: a real-pty smoke run, and it blocks.** shellcheck
  reads source and bats never presses a key, so both are structurally blind to
  the TUI — which is where this project's regressions keep landing, most
  expensively the stderr bug above, which shipped through a fully green gate.
  `tests/tools/pty-smoke.py` now runs from `scripts/test.sh` and from CI on both
  macOS and Ubuntu, driving the real binary on a real pty.

  It became hermetic to earn that: each mode builds its own throwaway `$HOME`
  and `$CLIKAE_HOME` with fixture tanks, pins `CLIKAE_LANG=en-US` so assertions
  don't depend on the runner's locale, and puts a stub engine on `PATH` — it
  never reads the developer's store and never launches a real engine. It also
  stops short of nothing: a new `prompts` mode presses `n`, `a` and `m` and
  asserts each prompt is **visible**, presses Enter on a row and asserts the
  launched engine's **stderr** reaches the terminal, and triggers a
  duplicate-name `init` to assert its error is readable. Pacing is idle-based
  rather than fixed sleeps (58s → 28s), because a slow gate is a skipped gate.

  Every assertion was validated against a pre-fix worktree first: five of the
  eight `prompts` checks go red there, and the three that pass on both are the
  controls that prove the harness isn't simply failing everything.

- **`clikae doctor` now verifies the login-Keychain coordinates, read-only.**
  macOS keeps the login for both claude and agy in the Keychain rather than in
  the config dir clikae swaps, so account isolation rests on two hard-coded
  coordinates that the suite cannot check — `antigravity.bats` stubs `security`,
  so a vendor-side rename would pass CI and surface to a user only as "why am I
  suddenly on the wrong account". doctor now reports whether agy's slot
  (`gemini` / `antigravity`) exists and how many claude tanks have a saved
  login. It never passes `-w`: reading the secret is what makes the Keychain
  prompt for access, and `doctor` must never pop a dialog — presence only, never
  the value.

### Documentation

- **A documentation audit: every doc reconciled against the code.** `HANDOFF.md`
  was rewritten from 1089 lines of dated status blocks — its own "READ THIS
  FIRST" header was five releases stale and two of its claims were false — into
  a file where every line is either a live rule or an open item, under a
  maintenance contract that says closing an item means deleting its entry.
  `PLAN.md` and `docs/HANDOFF-world-class-gaps.md` were removed: both declared
  themselves shipped/cleared in their own first lines. `AGENTS.md` and
  `docs/DEVLOG.md` were brought up to the v0.13 repositioning (the devlog had
  stopped at v0.6.0). Corrections across the rest: **`clikae burn agy <tank>`
  has worked since v0.10.0**, but four documents still said agy couldn't be
  burned; the board's `← here` row marker was documented years after it was
  removed; `clikae adapters` does list `antigravity`; `docs/adding-a-locale.md`
  still described three languages and an unshipped `zh-Hans`;
  `docs/troubleshooting.md` told contributors to run `bats tests/bats` without
  `-r`, which silently skips every adapter test; `docs/grammar.md` carried an
  unchecked implementation checklist for work that shipped in v0.5 and labelled
  the Soul design an undecided frontier. `docs/adding-an-adapter.md` gained the
  ~20 optional adapter hooks it never mentioned. No behaviour changed.

## [0.14.5] — 2026-07-21

### Fixed

- **A hard terminal close during `--ephemeral` stranded the tank's real
  memory.** An ephemeral run points the tank's memory dir at a throwaway and
  stashes the real memory aside, restoring it from a `trap … EXIT`. But the trap
  caught only `EXIT`/`INT` — **not `HUP`/`TERM`**. Close the terminal window and
  the process takes a `SIGHUP`, whose default action terminates it *without*
  running the EXIT trap: the memory dir is left a dangling symlink to a
  now-deleted `clikae-ephemeral.XXXXXX` temp, the real memory marooned in
  `<mem>.clikae-ephemeral-stash`, and the slot reads as **empty**. Worse, the
  ephemeral path self-healed only on the *next* ephemeral launch, so an ordinary
  `clikae claude <tank>` session never recovered it — the tank stayed broken
  until fixed by hand. (Incident 2026-07-19: a hard-closed ephemeral left a
  tank's memory dangling; the Soul store itself was untouched — only the
  pointer.) Two guards, both shipped:

  1. `_switch_run_ephemeral` now traps `HUP`/`TERM` too, re-raising each as a
     normal exit so the restore runs on a terminal close.
  2. `soul_prelaunch` — the universal memory-prelaunch hook every launch path
     goes through — now runs `memory_heal_ephemeral` first: a dangling
     `clikae-ephemeral.*` link is dropped and the stashed memory restored, on
     *any* launch (solo, member, own-memory tanks alike). This also recovers the
     cases no trap can catch (`SIGKILL`, power loss). It never clobbers a live
     memory, and leaves foreign symlinks alone.

## [0.14.4] — 2026-07-21

### Fixed

- **`clikae resume` and the home board showed a session's PRE-`/rename`
  name.** `adapter_title_for_file` — the extractor behind the resume picker,
  the home board's continue list, and `clikae clean`'s deletion list — scanned
  only the first 100 lines of a transcript. But a `/rename` can land anywhere:
  Claude writes `{"type":"custom-title","customTitle":"…"}` at the point of the
  rename, so a session renamed deep in a long conversation kept listing its old
  name, while the board's own `_claude_meta_for_file` (which reads the tail)
  showed the new one. The two title paths had silently drifted — exactly the
  failure the "one place owns this format" note warned against, and the same
  code path behind the 2026-07-11 near-miss where a renamed live session almost
  landed on the `clean` deletion list. Found on the maintainer's machine: a
  60 MB session renamed `voxel@cvertex` at transcript line 13845 still listed
  as `cvertex`.

  `adapter_title_for_file` now scans the bounded tail slice **first** for the
  newest `customTitle`/`aiTitle` (`tail -c` seeks from the end — cost is the
  slice, not the file; the same primitive `_claude_meta_for_file` uses), then
  falls back to the head window and opening prompt. Precedence now mirrors the
  board extractor — `customTitle`(tail→head) > `aiTitle`(tail→head) > opening
  message — so the resume/home/clean views can't drift from the board again.

## [0.14.3] — 2026-07-13

### Fixed

- **`memory isolate` → `memory share` was a memory-LOSING round trip, and
  `memory status` lied about it.** `share` fanned in only the project-directory
  slots that still existed, and `isolate` had just removed every one of them —
  so a directory whose memory was a pure symlink (nothing of its own to stash)
  came back as *nothing*, and the re-share silently skipped it. Membership lives
  in the group's members file, so `memory status` went on reporting `shared`
  while the tank's memory was gone from disk. The per-directory symlink is
  otherwise re-projected at launch, but a session **already running** in that
  directory never gets a relaunch: it just goes amnesiac mid-flight. Found the
  hard way — an agent ran `isolate` on a live tank to spawn a cold reader, and
  the maintainer's running session lost its long-term memory.

  `share` now fans into **every** project directory of the tank, creating the
  slot when it isn't there. A directory that keeps its own memory is still
  stashed alongside, never destroyed, and `isolate` still gives it back.

### Documentation

- `AGENTS.md` now states the rule where an agent will actually hit it: **a
  memory-less session is `--ephemeral`, never `memory isolate`.** `isolate` is
  not "incognito" — it rewires the live tank, including every other session
  already running in it. *Ephemeral changes this once; isolate changes from now
  on.*

## [0.14.2] — 2026-07-13

### Fixed

- **Rows and prose no longer disagree about how wide the terminal is.** The
  board, `resume` and `clean` measured and cut titles by *characters* while
  their budgets were expressed in *columns* — so a CJK title, whose glyphs are
  two columns wide, rendered at roughly twice its budget and hard-wrapped back
  to column 0. Latin-only test fixtures can't tell the two apart, which is why
  the suite stayed green while real rows ran off the edge. Width is now measured
  by display columns throughout (`_dwidth`, East Asian width), the fixtures
  carry CJK titles, and `clikae clean` sacrifices columns by importance — age
  first, then size, then the title (never below a readable floor), and the
  keybar wraps rather than overflowing. The safety label is never truncated.
- **`_home_wrap_prefixed` read the terminal behind `_home_cols`' back**, so
  prose fell back to 80 columns whenever output was piped — every heading
  between 61 and 79 columns overflowed a narrower window. There is now one
  width source, and it honours `$COLUMNS` when there is no tty to ask.

Audited across nine locales at 60, 80 and 100 columns against a real session
store: no rendered line exceeds the terminal width.

## [0.14.1] — 2026-07-12

### Fixed

- **`clikae clean` could offer a LIVE session for deletion, unchecked, and then
  `rm` it outright — a real data-loss incident, on the maintainer's own
  machine, the day v0.14.0 shipped.** `clean`'s live-process guard only ever
  covered the stale-copy dedupe path; the main scan loop that classifies
  sessions as "Untouched for 30+ days" or "Big but recent" never consulted it,
  so a session with a process still attached (`claude --resume <sid>` open in
  another terminal) could surface unchecked under "Big but recent" — one
  keypress from deletion. It was checked, and deleted. The transcript was 612
  MB and 6 days old; Claude Code appends per-event and holds no open handle on
  it, so there was no inode for `lsof` to rescue, and `clean` used `rm`, which
  never reaches the Trash in the first place. Unrecoverable. Two fixes ship
  together: (1) one shared guard (`_clean_session_is_live`), called from every
  candidate class, not just dedupe — a live session is never offered, in any
  section, full stop; (2) `clean` now moves candidates to `~/.Trash` instead
  of `rm`ing them (collision-safe — same-named copies from different tanks get
  a ` (1)`, ` (2)`… suffix, never clobbering an existing entry), matching the
  line sibling tool sheersweep already holds for macOS uninstalls. Every
  string that used to promise space was "freed" now says it moved to the
  Trash, across all nine locales; if the Trash itself is unusable, a row falls
  back to a direct delete and SAYS SO on that row, rather than silently lying
  about where the data went.
- **A session's own `/rename` was invisible everywhere, including `clean`'s
  deletion list — which is why the live session above wasn't recognized
  before it got checked.** The claude adapter derived every title from
  Claude's machine-generated `aiTitle` only; `/rename`'s
  `{"type":"custom-title","customTitle":"…"}` was never read, so a
  deliberately renamed session kept showing its stale machine title on the
  board, in the resume picker, and in `clean`'s own list — 11 renamed sessions
  on the maintainer's machine showed none of their real names. A user-set
  title now outranks the machine-generated one everywhere the adapter derives
  a title from a transcript (codex and antigravity have no equivalent rename
  event to prefer — checked, not invented).

## [0.14.0] — 2026-07-12

### Added

- **i18n is ready for more languages: per-locale string files + mechanical CI.**
  The three string tables moved out of `lib/core/i18n.sh` into
  `lib/i18n/<locale>.sh` (en-US is the canonical key list; still loaded with a
  plain `source` — instant, offline, ships with the body), and the resolver's
  `_i18n_locales` became the single source of truth for the supported-locale
  list: `clikae lang`'s choices, the board's `l` picker, and the tests all
  derive from it — no second hardcoded list anywhere. A new completeness test
  in `tests/bats/i18n.bats` extracts the key list and the locale list from the
  code itself and asserts every key × every locale is defined, non-empty, and
  placeholder-compatible with en-US, so adding a language is a self-contained
  PR (one string file + one resolver line — see the new
  [docs/adding-a-locale.md](docs/adding-a-locale.md)) and a partial
  translation can never merge silently.

- **clikae speaks nine languages.** Joining English, 日本語 and 繁體中文:
  简体中文, 한국어, Español, Deutsch, Français and Português (Brasil). Each was
  transcreated against that language's own Apple macOS system strings rather
  than machine-translated from English, and translated *by grade*: the
  sentences you must understand to consent — deleting sessions, spending a
  tank's last fuel — are fully localized, while the things you type or copy
  (commands, flags, paths, sizes, session ids) stay technical. Chinese is keyed
  by writing system, not region: `zh_CN`/`zh_SG`/`*Hans*` read `zh-Hans`,
  `zh_HK`/`*Hant*` read `zh-TW`, and a bare `zh` keeps Traditional, the
  incumbent default. Any other regional variant (`pt_PT`, `fr_CA`, `ko_KR`…)
  lands through the generic language-subtag rule — no resolver line needed.

  The six new tables were reviewed by a model from a different family, reading
  each one cold against the English — which caught real inversions (a German
  line that promised the disk space you *have* rather than the space you'd
  *reclaim*) and, just as usefully, produced a pile of confident nonsense that
  did not survive checking. They are an honest LLM-grade baseline, not a
  native-speaker's work: if a string reads wrong in your language, the file to
  fix is `lib/i18n/<locale>.sh` and the PR is welcome.

- **`clikae clean` — disk cleanup is a top-level command now.** The flow that
  shipped inside `resume cleanup` (v0.13.1) was a capability buried under
  another command's subtree — nearly undiscoverable, and disk hygiene was
  never a resume concern. It's extracted whole into `clikae clean` (grammar
  §3.3; `clikae resume cleanup` keeps working as a hidden §7 alias that
  forwards verbatim), and the zero-knowledge path is the point: type
  `clikae clean`, look at ONE list, Enter, red confirm — no flags needed.
- **The preview is sectioned, with smart defaults.** The flat biggest-first
  list becomes three labeled sections (still biggest first within each):
  *Redundant (safe)* — stale copies + orphaned subagent data, pre-checked;
  *Untouched for 30+ days* (or your `--older-than`), pre-checked; and *Big
  but recent — your call* — sessions of 20 MB or more that no filter selected,
  plus copies with unique content (`diverged — has unique content`), shown
  UNCHECKED so the space hogs are visible with zero flags but never deleted
  without an explicit opt-in. `--dry-run`, the non-TTY refusal, and the
  `--older-than`/`--min-size` semantics carry over unchanged.
- **The board is the hub (grammar §8.1).** `c` on the home board opens the
  clean screen and returns to the board when it exits — same first-class-key
  treatment `R` gives the resume picker — and it's in the `?` legend in all
  three languages. The resume picker's `c` key no longer embeds its own
  cleanup pass: it opens the same `clikae clean` screen and, when that exits,
  rescans the store and redraws the picker instead of dropping you to the
  shell over a stale list.

## [0.13.1] — 2026-07-11

### Added

- **`resume cleanup` reclaims stale session copies, on by default.** `clikae to`
  /relay and a cross-tank resume COPY the transcript into the target tank and
  never clean the source — on a real store that was 686 MB of redundant copies
  (26% of the session data). Cleanup now groups every session's copies across
  all tanks and project dirs, keeps the LARGEST copy (mtime lies: the newest
  copy is not always the byte-superset), and offers a copy for deletion only
  when a byte-level safety check proves it redundant — an exact prefix of the
  kept copy, or a tail of session-metadata lines only. A copy with unique
  conversation content is listed as "diverged — not auto-selected" and starts
  unchecked; a session with a live process is skipped entirely. The prefix test
  is `head -c | cmp`, never `cmp -n` (BSD cmp exits 1 on an exactly-n-byte
  file, which would misread every byte-identical copy as diverged).
- **`resume cleanup --min-size <MB>`** — a size axis for the age filter's blind
  spot: space usually lives in big *recent* sessions, not old ones. Given
  alone, size is the only filter (no age cutoff); combined with an explicit
  `--older-than`, a candidate must satisfy both.
- **A checkbox preview replaces cleanup's all-or-nothing confirm.** The
  candidate list (always sorted biggest first) is now an interactive picker:
  arrows move, space toggles a row, `a` toggles all, Enter proceeds to the
  final red confirmation, q/ESC cancels. `--dry-run` prints the same list
  non-interactively, and a non-TTY run still refuses to delete anything.

### Fixed

- **`resume cleanup` leaked claude's per-session `<sid>/` directories** (the
  subagent/workflow transcripts next to each transcript): deleting a session
  now removes — and the preview prices — the sibling directory too, and
  already-orphaned sid dirs (dir present, transcript gone) are swept as their
  own candidate class, labeled `orphaned subagent data`.

## [0.13.0] — 2026-07-11

The repositioning release: the front page now tells the story VISION.md
always pointed at — your AI work has two halves, and clikae keeps YOUR half
(identity, memory, sessions, incognito) portable across engines. Multi-account
quota rotation steps down to an advanced chapter with an honest, dated terms
page. Gated, like v0.12.0, by an incognito red-team pass over the final diff
(which caught and killed two claims that overshot shipped behavior).

### Added

- **docs/terms-and-your-accounts.md** — where the vendors' terms draw the
  line on multi-account use, with the actual policy language, dated research
  (2026-07-11), and an honest map of which clikae features sit on which side.
  Different accounts for different purposes is explicitly fine; carrying the
  same task past a usage limit is the gray zone — this page says so plainly
  instead of leaving users to find out from an enforcement email.
- **A one-time note before your first cross-account carry** (`clikae to`, or
  `clikae burn` with fall-through armed): a short version of that page, once,
  then never again. Headless runs print it and never block.

## [0.12.0] — 2026-07-11

A deep no-new-features audit pass: four independent review lenses (performance,
dead code, correctness/portability, structure) over the whole tree, then the
verified findings applied.

### Fixed

- **`clikae resume` / `resume cleanup` died silently on a single-engine
  store** — with even one engine's directory absent, the unmatched session
  glob made `stat` exit non-zero and `set -eo pipefail` killed the command
  with no output at all. Present since v0.7.1; caught by pointing an
  incognito (`--ephemeral`) reviewer at this release's own diff.
- **`clikae resume` picker had no way to reach `cleanup`** — it shipped as a
  separate subcommand (`clikae resume cleanup`) with no affordance from the
  interactive picker, so it was easy to not know it existed. Press `c` from
  the picker now to jump straight into the same interactive cleanup flow.
- **`resume cleanup` titled every out-of-directory claude session "(no
  preview)"** — titles were looked up via the board's $PWD-scoped hook. A new
  file-based hook (`adapter_title_for_file`) extracts the title straight from
  the transcript; the picker and cleanup both use it.
- **Session titles truncated at an escaped quote** — the string-surgery
  extraction cut `Fix the \"off-by-one\" bug` down to `Fix the `. Extraction
  is now escape-aware (bash-native `=~`) in claude, codex, and the picker,
  which had also drifted from antigravity's canonical whitespace handling.
- **A space in `$HOME` / `$CLIKAE_HOME` silently dropped every codex session**
  from the board's Continue list (unquoted word-splitting of the rollout list).
- **A translation gaining a stray `%` can no longer corrupt output silently**
  — the ~10 `T_*` strings used as printf formats now have their placeholder
  contract pinned by a per-language test; `json_str` escapes `\r`/`\b`/`\f`
  so a CRLF-tainted value can't emit invalid `--json`; `migrate`'s rc-file
  rewrite cleans up its temp file and aborts untouched on failure.
- **`dry_seen_suffix` could print a wrong time on Linux** — BSD-style
  `date -r <epoch>` means "<file>'s mtime" on GNU, so a numeric-named file in
  $PWD made it succeed with garbage; the GNU form now runs first (the same
  ordering rule the codebase already applies to `stat`).

### Changed

- **One keyboard decoder for every picker** (`lib/core/tui.sh`). The home
  board, its sub-menus, and the resume picker each carried their own inline
  ESC state machine — the layer that regressed in dogfood more than once —
  and they had drifted. Now: the board gains PgUp/PgDn/Home/End, reads a
  dedicated /dev/tty fd like the others (it was the last bare-stdin reader)
  and never leaks that fd into a launched engine, application-mode arrows
  (ESC O A…) decode instead of leaving stray letters, and the resume picker
  paints each frame as one atomic write (the board's anti-flicker fix).
  Covered by decoder unit tests (`tests/bats/tui.bats`) and a real-pty
  end-to-end driver (`tests/tools/pty-smoke.py`).
- **`next_tank` no longer does O(n²) work**: one `order_list` pass and one
  batched dry-set (the board's kernel) instead of a per-candidate account-
  contagion scan that re-walked every profile.
- **Faster everywhere, measured on a real 2300-session store:** `resume
  cleanup` prices candidates with ONE batched `du` instead of one per session
  (7.4s → 3.7s at `--older-than 0`); `load_adapter` is memoized (one board
  render re-sourced the same adapter up to 18×); hot loops use parameter
  expansion instead of `basename`/`awk` forks; the home board render dropped
  ~15%. Non-TUI commands no longer load the i18n string table at all.
- **Bounded reads for the two stragglers** that still scanned whole
  transcripts (the documented 100+ MB trap): `_claude_meta_for_file` (relay
  preview, `clikae list`) and `watch --check`, which now reads the tail slice
  and says so.
- **~220 lines of dead/duplicated code removed**: the never-called
  `adapter_recent_sessions` hook (×3 adapters), `store_root`, `i18n_cycle`,
  5 unused `T_*` keys (×3 languages), and one shared owner each for the
  picker's row decode, path→session-fields derivation, the three-engine glob
  list, and the human-age formatter.

## [0.11.1] — 2026-07-06

### Added

- **`clikae mcp <share|unshare|list>`** — fleet-wide MCP server sharing.
  `tank_is_solo` was always meant to run two logics — fleet tanks work
  seamlessly together, a solo tank stays deliberately out of that — but until
  now only Soul memory (opt-in, per-tank) and skills/commands (unconditional)
  read it; dev-environment config like MCP servers had no fleet story at all.
  `mcp share <name>` promotes an already-added server into ONE canonical
  per-engine store, and every tank that ISN'T solo gets it merged into its own
  config automatically — at share time for existing tanks, and at every
  launch from then on (`fleet_mcp_prelaunch`, wired into
  `switch`/`run`/`relay`/`resume` alongside `soul_prelaunch`). Merge is
  additive-only: a tank's own entry for the same name is never overwritten.
  Requires `jq` (claude.sh only, for now).

## [0.11.0] — 2026-07-05

### Changed

- **Soul sharing is per-tank, whole-brain — not per-directory.** The consent
  unit was always the tank (the members file, the cross-account guard), but
  claude's per-project memory layout meant one `memory share` only linked the
  directory it ran in; sessions started anywhere else silently accumulated
  isolated side-memory. Now membership is the single source of truth and the
  per-directory symlinks are just projections of it: `share` fans in every
  existing project directory at once, and every launch path (switch, run,
  relay, resume) links the current directory's slot first (`soul_prelaunch`).
  A member tank can no longer fragment its brain; the only ways to keep a
  tank's own memory are `memory isolate` and `solo`.
- `memory isolate` unlinks EVERY projected directory (restoring each slot's
  stashed own memory), not just the directory it runs in.
- `memory status` reports tank-level membership, with a per-directory
  "links on next launch" note — an unlinked directory no longer reads as
  "isolated" for a tank that shares its brain.

### Fixed

- `--ephemeral` on a Soul-shared tank no longer permanently un-shares the
  directory: the Soul link was treated as a crashed run's leftover and
  removed; the exit trap now re-links it.
- `clikae rename` (claude and agy) carries Soul membership instead of leaving
  a ghost member under the old name and a tank that reads as isolated while
  its slots still point at the store.

## [0.10.0] — 2026-07-05

### Added

- **agy tank switching carries the Google login again, verified this time.** The
  2026-06-30 logout+re-OAuth flow is replaced by a hardened Keychain carry: every
  restore is checked against the stash before agy launches, refusing to proceed
  silently if it doesn't match — the actual fix for the trust bug that got the old
  carry removed. New real-Keychain integration test exercises the actual `security`
  binary against a disposable scratch keychain, never the login item.
- **`clikae burn agy <tank>` works.** Since a tank switch no longer needs interactive
  OAuth, burn can auto-hop agy to the next tank on dry — sequential only, agy still
  can't run two tanks in parallel (unchanged, structural).
- **`clikae resume ask-tank [always|dry-only]`.** Resuming a session now asks which
  tank to land on every time by default (matching `clikae resume`'s standalone
  picker), not just when the tank is dry — `dry-only` restores the quieter old
  behavior. The cross-tank session carry (`_resume_carry_session`) is now shared
  code between the standalone picker and the home board, and covers codex/
  antigravity, not just claude.
- **Windows via WSL is now a documented, first-class path.** clikae is plain bash,
  so it already runs unmodified under WSL — the README now says so instead of
  leaving Windows users to guess. The community PowerShell port (native Windows,
  no WSL) is unchanged: unsupported, CI informational-only.

### Fixed

- The shared cross-tank session carry now explicitly loads the target engine's
  adapter before looking up a session — it previously relied on that happening as
  a side effect of an unrelated subshell elsewhere in the board, which didn't
  reliably hold, silently carrying nothing on some paths.
- `clikae demo`'s end-to-end test asserted for the on-row `← here` marker text that
  was intentionally removed on 2026-06-30 (commit `9d55047`) — missed in that
  refactor because the assertion was missing `|| false`, so it silently never
  failed locally; only a stricter CI `bats` caught it. Test updated, two stale
  comments and the design doc corrected to match current behavior.

## [0.9.2] — 2026-07-01

### Fixed

- **A claude tank no longer isolates away your personal skills/commands.** `CLAUDE_CONFIG_DIR`
  isolation was meant for identity state (auth token, transcript history, keychain slot), but
  Claude Code also reads personal skills and slash commands from
  `$CLAUDE_CONFIG_DIR/{skills,commands}` — so a freshly created tank silently couldn't see
  anything under `~/.claude/skills` or `~/.claude/commands`. `clikae init` and every `clikae
  claude <tank>` switch now symlink `skills/` and `commands/` from `~/.claude` into the tank,
  share-by-default, unless the tank already has its own real entry there (a deliberate
  per-tank override, never touched). Idempotent, so tanks created before this fix self-heal
  on next use.

## [0.9.1] — 2026-06-30

### Fixed

- **The `?` help overlay aligned its descriptions by byte count**, so rows whose keys
  hold multibyte glyphs (`↑ ↓  j k  Tab`, `⏎ Enter`) sat crooked. The description
  column is now placed at an absolute terminal column, so every row lines up.
- **The `clikae resume` picker now uses the same columns as the home board** — dot ·
  name · engine · "title" (age) — instead of `engine/tank · "title"`, so the two views
  read as one grid. The expanded row still shows `dir:` + the full session `id:`.

## [0.9.0] — 2026-06-30

### Changed — agy tank switch logs out instead of carrying tokens

`clikae agy <tank>` now **logs agy out** on switch (clears the one machine-wide
Keychain login) and lets agy prompt a fresh Google sign-in for the new tank's
account — your browser already holds your logins, so it's a click. This replaces the
old per-tank Keychain stash/restore dance. Why: agy reads its account purely from
that one Keychain slot, ignoring which tank dir is active (verified live), so the
stash/restore was both fragile (never tested against a real Keychain) and risked
landing you on the wrong account if a restore silently no-op'd — you could burn the
wrong account's quota without noticing. Now clikae never reads or writes a token (no
secret handling), keeps no per-tank Keychain slots, and the account you end up on is
the one you explicitly picked. Honest cost: a cross-account switch needs an
interactive sign-in, so headless `burn`/`conduct` can't change agy accounts.

### Added — `clikae memory` (the Soul layer)

A tank holds more than fuel — it holds the engine's long-term memory. `clikae memory
share|isolate|status` points that memory at ONE vendor-neutral markdown store (a
"Soul") so several of your own tanks — **across engines** — read and write a single
brain. Swap the engine, keep the soul.

- **One canonical Soul** per group: `$CLIKAE_HOME/souls/<group>/memory`, plain
  markdown you own.
- **claude** fans its memory dir into the store with a symlink (the persistent
  fan-in sibling of `--ephemeral`'s fan-out).
- **codex** and **agy** keep their own memory opaquely, so they get a fenced pointer
  note in the markdown rules file each reads on start (`AGENTS.md` for codex,
  `GEMINI.md` for agy) and read/write the same Soul via the memory protocol — no
  translator, no drift (it's literally the same file).
- 🔴 Sharing is opt-in and per-tank; clikae never auto-crosses accounts. Crossing
  your own accounts is announced (`--yes` skips the prompt). The store is seeded by
  COPY; a joiner's own memory is stashed aside (reversible via `isolate`).

Convention + schema in `docs/memory.md`; design rationale in `docs/grammar.md` §10.
The per-entry scope dial + conduct/burn integration are the dogfood-gated Phase 4 —
parked until the shared Soul has been lived in, not in this release.

### Added — `clikae solo` (a tank out of the fleet)

`clikae solo [<engine> <tank>] [reason | --off]` marks a tank **standalone**: it's
skipped by `burn`/`watch` rotation and `to`/relay, and `memory share` refuses it. This
walls off a bot/persona tank that lives on **your own account** (so the cross-account
guard can't see it) and must never be commingled — for the maintainer, the gaido bot
tank. Bare `clikae solo` lists the solo tanks. Marker: `<tank>/clikae-meta/solo`.

### Changed — the home board is an interactive cockpit

`clikae` with no args on a terminal is now a full launcher, not just a listing. New
verbs on the selected tank: **`s`** toggles solo, **`m`** opens the memory (Soul) dial
(share / isolate / status) — alongside the existing open / relay / resume / incognito /
new / rename / delete / reorder / filter. The board was also redesigned for clarity:
**three sections (Tanks / Solo / Resume)** where a section is the badge (solo tanks live
in their own block, no per-row icon), **aligned columns** (name · engine · account,
CJK-safe), Resume rows on the same grid, and **no emoji / no "current shell" marker** —
with many tanks open at once, the latter is noise.

## [0.8.1] — 2026-06-30

Fixes the update notice going silent. A transient failure when fetching the latest
release (a slow network, a blocked `api.github.com`, or the old too-tight 2s timeout)
used to stamp a full 24h throttle **and** write back the last-known version — so one
hiccup could pin a version older than the one you'd already installed and the home
board would say nothing about a real new release, sometimes indefinitely. Now a
successful check is trusted for the full day, but a failed/offline check keeps the
last-known version and retries within the hour (`CLIKAE_UPDATE_RETRY`, default 3600s),
so a blip self-heals instead of going quiet. The fetch timeout is also relaxed from 2s
to 5s for slower connections. No behaviour change when the network is healthy.

## [0.8.0] — 2026-06-30

`clikae resume` grows up into an interactive, cross-engine session picker, and the
home board gets dramatically faster. With no id, `clikae resume` now opens a TUI
that lists recent sessions across **every** tank — claude, codex, and antigravity —
newest first, with live filtering and paging, so you pick a session by title
instead of copy-pasting a UUID; press `[R]` from the home dashboard to open it. A
new `clikae resume cleanup` reclaims disk from old session data (interactive, asks
first, with `--dry-run`/`--older-than`). Under the hood the home board went from
several seconds to well under one on large tanks, by reading only the slices of
(sometimes 100+ MB) transcripts it actually needs and scanning each tank's fuel
state once instead of repeatedly.

### Added

- **Interactive `clikae resume` picker** — run with no id to browse recent sessions
  across all tanks (filter with `/`, move with arrows/`j`/`k`, page with PgUp/PgDn,
  `g`/`G` for top/bottom). Cross-engine: claude, codex, and antigravity sessions all
  appear. `[R]` from the home board opens the same picker.
- **codex + antigravity resume** — both can now be resumed by id and surfaced in the
  picker (antigravity copies its `brain/` + conversation db across tanks on resume).
- **`clikae resume cleanup`** — delete old session transcripts/databases to free disk
  space. Interactive and asks before deleting; never removes tank configs or memory.
  `--dry-run` previews; `--older-than <days>` scopes it.

### Changed

- **Home board is much faster** (~8s → well under 1s on a multi-GB tank). Transcript
  reads are bounded to the head/tail slice actually needed (a shared
  `transcript_head`/`transcript_tail`), fuel/over-quota detection folds its per-file
  pipeline into a single pass, and the board scans each tank's fuel state once rather
  than re-scanning same-account siblings.
- A shared `sessions_by_mtime` kernel now backs every "recent sessions" listing (the
  picker, `cleanup`, and each adapter), replacing copy-pasted stat/ls loops.

### Fixed

- The resume picker no longer crashes or mis-pages on the arrow / Page Up / Page Down
  keys, and `[R]` from the board no longer aborts with `cmd_resume: command not found`.

## [0.7.1] — 2026-06-26

Resume a past session by id, no matter which tank holds it. Because clikae gives
each tank its own config dir, a session transcript lives under that tank — not the
engine's default home — so a bare `claude --resume <id>` in a fresh shell fails
with "No conversation found": the engine looked in its default home and the session
is in a tank. Resuming a known session is therefore clikae's job, and until now it
had no verb for it (`to`/`relay`/`continue` only carry your *current* shell's live
session *forward*). This release adds `clikae resume`, which reaches *backward* to a
named session: it scans every tank, finds the owner, cd's to the directory the
session was recorded in, and resumes it under that tank's config — so you never need
to know which tank, and with no id it lists recent sessions across all tanks by
title so you pick one instead of copy-pasting a UUID.

### Added

- **`clikae resume [session-id]`** — reopen a specific past session by id in
  whichever tank owns it. `clikae resume <id>` locates the tank, cd's to the
  session's recorded working directory, and resumes it under that tank's config dir.
  Run with no id, it lists recent sessions across all tanks (newest first, by title)
  and resumes the one you pick — no UUID to copy. Extra engine args pass through
  after `--`. Only engines that can resume by id take part (claude today).
- **Adapter hooks** `adapter_find_session`, `adapter_session_cwd`, and
  `adapter_recent_sessions` (claude) — locate a session by id across all of a config
  dir's projects, recover the directory it ran in, and list recent sessions for the
  picker. Engines that don't define them simply aren't reachable by `resume`.

## [0.7.0] — 2026-06-24

agy (Antigravity) becomes a first-class breadth engine. Until now `conduct` could
only fan to claude and codex; this release lets it fan a read-only best-of-N leg to
Antigravity too, so cheap/fast breadth work rides your agy quota instead of your main
budget. Because agy is adapter-less (one global Keychain login that can't be switched
per-shell or run in parallel), the leg is special-cased to run on the currently active
agy tank, with an honest `NOTACTIVE` report rather than silently using the wrong
account. Alongside it, the hard-won knowledge of how to drive agy headless — which a
session previously re-learned (and re-burned) every time — is now baked into
`clikae agy --help`, a canonical `docs/agy-dispatch.md`, and the orchestration
playbook. The misleading bare `not burnable` footer is reworded too.

### Added

- **`conduct` accepts an agy leg** — `clikae conduct --leg agy/<tank>` now fans a
  read-only best-of-N prompt to Antigravity alongside claude/codex legs, so cheap
  breadth work can ride your agy quota instead of your main budget. agy is
  adapter-less (one global Keychain login), so the leg is special-cased: it runs on
  the **currently active** agy tank only — a leg naming another tank is reported
  `NOTACTIVE` (with the active tank's name), never silently run on the wrong account,
  because clikae can't switch agy per-shell or run two agy tanks in parallel. Its dry
  state is read from `cli.log` (`limit_log_dry`), since `agy -p` exits 0 with empty
  stdout when it hits its Gemini quota. Tests in `tests/bats/conduct.bats` (+5).
- **`docs/agy-dispatch.md`** — a canonical how-to for driving agy headless via clikae
  (the `-p`-not-`-i` rule, prompt-via-file, write-to-a-file-not-stdout, fenced task +
  long `--print-timeout`, `--add-dir`, `pkill` before switching, skip-permissions is
  for a human not an agent). `clikae agy --help` now carries the one-line recipe and
  points here; `docs/orchestration.md` gained an agy section.

### Changed

- **agy "not burnable" footer reworded** — `clikae tanks` no longer prints the
  misleading bare phrase `not burnable`. It now reads (localised via
  `T_AGY_BURN_NOTE`, en/ja/zh-TW) that agy's global login means `burn` can't
  auto-reroute it across tanks, but it runs fine headless on the active account via
  `agy -p` (or switch interactively with `clikae agy <tank>`).

## [0.6.2] — 2026-06-20

A small housekeeping patch with no behaviour changes. One Chinese string was
leaking into the English `relay` / `to` preview card regardless of the user's
locale setting; it now reads `swap the tank · keep burning` in line with the
command's own header metaphor. Separately, every remaining foreign-language
string in code comments has been translated to English — the project policy is
that comments are English-only and only the i18n dictionary (`lib/core/i18n.sh`)
carries other languages.

### Fixed

- **`relay` preview card locale leak** — the subtitle label on the relay preview
  card was hardcoded in Chinese (`換油箱・接力`) and appeared in that language
  regardless of locale. It now reads `swap the tank · keep burning`, consistent
  with the file's own `"Swap the fuel tank and keep burning."` header.

### Changed

- **Code comments translated to English** — thirteen comments across `bin/clikae`,
  `lib/commands/home.sh`, `lib/commands/switch.sh`, `lib/commands/burn.sh`,
  `lib/adapters/claude.sh`, `lib/adapters/codex.sh`, and `lib/core/update_check.sh`
  contained Chinese or Japanese phrases. All are now English. The i18n dictionary
  and the two intentional native-language strings in `lang.sh` / `help.sh` are
  untouched.

## [0.6.1] — 2026-06-20

Six weeks of vertical-orchestration dogfooding shook out a collection of quiet
correctness bugs — in `conduct`, `burn`, `proc`, `app`, `codex`, and `state-version`
— and added two new test layers (PowerShell adapter-drift guard and a `conduct
--help` honesty test). No new command surface, no breaking changes. If v0.6.0 grew
the muscle, v0.6.1 makes sure it doesn't misfire.

### Fixed

- **`conduct --leg` name validation** — a leg slug with path characters could escape
  its output directory. `--leg` names are now validated before dispatch so a
  crafted name can't write outside the designated out-dir.
- **`proc` interactive-vs-background guard** — the env block was confusing the
  detection heuristic that classifies a process as interactive or a background
  daemon, producing wrong soft-vs-hard warn decisions. The guard is now reliable.
- **`_app_shell_squote`** — the shell-quoting helper produced broken shell for any
  value containing a single quote, making `.app` launchers malfunction for paths or
  prompts with apostrophes. Fixed.
- **`codex` cwd trailing-slash matching** — a session's recorded `cwd` is now
  matched trailing-slash-insensitively, so sessions stored with and without a
  trailing slash both appear in the board's Continue list.
- **`state-version` migration-failure message** — the failure message was garbled
  (double-substitution artefact). The message is now readable, and a new bats test
  pins the v1→v2 migration path.
- **`$CLIKAE_LIMIT_PATTERN` in headless output-dry path** — the environment
  override for the limit-detection pattern was not honoured when scanning headless
  output; clikae now respects it in that path, consistent with the interactive
  transcript path.

### Added

- **PowerShell adapter-drift test** — a new compat bats test asserts that the
  PowerShell adapter table stays in sync with the bash adapter set, catching
  future bash-only additions before they silently regress the Windows community port.
- **`conduct --help` honesty test** — bats now asserts that `clikae conduct --help`
  discloses its read-only, non-judging limits, keeping the help text honest as the
  command evolves.

### Docs

- **Orchestration playbook** (`docs/orchestration.md`) — the field guide for
  driving clikae headless / as an agent fleet, including the three dispatch shapes
  (`burn` / `conduct` / conductor legs), hard-won anti-patterns, and a recipe section.
  Added in this cycle and expanded with cost-aware model-tiering guidance and
  independent-verification principles in v0.6.1.
- **Demo board** (`clikae demo`) — richer, ToS-safe multi-engine demo board with
  fuel gauge; sandbox path removed from the tour; `help` notes the agy one-shot
  dispatch pattern.
- **Proposals archived** — issues #22 and #24 marked SHIPPED in v0.6.0 in
  `docs/proposals/`.
- **`homebrew/RELEASING.md`** — exact publish commands for the next release so the
  step-by-step is in-repo rather than implicit.

## [0.6.0] — 2026-06-14

The vertical-orchestration step: clikae grows the muscle for directing a fleet of
AI CLIs that each burn their own subscription — and a sibling Claude Code skill
(`conductor`) stands on it. All additive; the existing command surface is unchanged.

### Added

- **`clikae conduct` (BETA)** — fan ONE prompt across N accounts **in parallel**,
  each running headless **read-only** on its own tank (its own quota), then collect
  every leg's full output and print a captured/dry table. clikae does **not** judge —
  it hands you N result files and an honest table; you (or a session model acting as
  conductor) pick the winner. Read-only by design so legs can't clobber a shared
  tree. New optional adapter hook `adapter_audit_flags` (claude, codex).
- **`clikae git-id <engine> <tank> --name … --email …`** (issue #22) — give a tank
  an optional git commit identity. When set, `clikae env` also exports
  `GIT_AUTHOR_*` / `GIT_COMMITTER_*`, so commits made in that shell are stamped with
  the identity you intended — not the engine's account email (the HANDOFF §13
  mis-attribution incident). git env vars beat `git config`; honest limits (loses to
  an explicit `git -c user.email=…`, per-shell only, future commits only) are
  documented in the command's help and `docs/grammar.md`.
- **`clikae burn --prompt-file <f>` / `--prompt <str>` / `--add-dir <dir>`** (issue
  #24) — the easy way to burn a write-task: clikae fills each engine's headless-write
  flags from a new optional adapter hook `adapter_burn_flags` (claude, codex), so you
  no longer hand-assemble `-p … --dangerously-skip-permissions` / `exec -s
  workspace-write …`. A cross-engine `--to` reroute now regenerates the flags for the
  new engine (previously it shipped the wrong engine's flags). The explicit `-- <cmd…>`
  form keeps working unchanged.

### Fixed

- The new `adapter_burn_flags` / `adapter_audit_flags` recipes are **NUL-separated**,
  not newline-separated, so a multi-line prompt survives as a single argv item (a
  newline framing shattered a prompt that itself contained newlines).
- `clikae conduct` classifies a leg by its captured output, not the result file's
  size, so an empty (failed) leg is reported as a real failure rather than a false
  "captured" (an empty `printf` still writes a trailing newline).

## [0.5.14] — 2026-06-07

### Changed

- Final polish so the released tarball matches `main` — no behaviour change. Dropped a
  phantom `$CLIKAE_HOME/adapters` TODO comment (never implemented; adapter overrides
  live in the repo's `lib/adapters/`), and marked `docs/HANDOFF-world-class-gaps.md`
  historical now that its punch-list is cleared.

## [0.5.13] — 2026-06-07

### Added

- **`burn --fresh`** — delete the artifact before running, for a clean slate.
- **`burn --timeout` perl fallback** — when neither `timeout` nor `gtimeout` (coreutils)
  is on PATH, the run is bounded with a `perl` alarm (stock macOS ships neither). Only
  when all three are missing does the run go unbounded (still warned).
- **`burn` summary line** — on finish, one line: tank used, reroute count, elapsed time,
  artifact size.

### Fixed

- **`burn` no longer counts a STALE artifact as success.** A leftover artifact from a
  previous run could make a failed task look like it succeeded. Success is now judged by
  the artifact appearing *or its timestamp changing*, via the existing GNU-stat-first
  `_clikae_mtime` helper (portable across macOS/Linux; whole-second resolution — `--fresh`
  sidesteps a same-second overwrite).
- **Accurate agy docs & strings.** Comments and i18n that said agy "hardcodes ~/.gemini
  and ignores env" were imprecise: agy's *state* follows `$HOME`, but its *login* is one
  global Keychain entry — so different accounts can't be routed per-shell, which is why
  switching is global. Also removed a dead, incorrect "agy can't be renamed" string (it
  can — rename carries the per-tank Keychain login).
- **`remove agy <active-tank>`** now names a concrete other tank to switch to.

## [0.5.12] — 2026-06-05

### Added

- **State schema versioning.** Everything under `$CLIKAE_HOME/` now carries a
  `version` marker, so a future change to an on-disk format is safe: clikae reads it
  on startup and runs a forward migration if an older clikae last wrote your state
  (and warns, rather than downgrading, if a *newer* one did). Deliberately minimal —
  one version file + one migration runner, no framework. It's stamped when state is
  created, so read commands stay read-only; a pre-existing install with no marker is
  treated as the original layout and migrates cleanly when needed. (Invisible in
  normal use — this is groundwork for safe format changes later.)

## [0.5.11] — 2026-06-05

### Fixed

- **`clikae watch` now starts reliably.** Its live-tail path validated the
  handoff target through a helper that wasn't defined; `clikae watch <engine>` on a
  real session could exit before tailing. The target is now validated up front
  (fast-fail on a bad `--to`), and the path is covered by tests.
- **`clikae to codex <tank>` describes what it actually does.** codex can't resume a
  carried session, so the carry starts fresh — the message now says "FRESH (not a
  resume)" instead of announcing a resume.
- **Auto-reroute won't dead-end on agy.** `next_tank` no longer offers an
  `antigravity/<tank>` entry as a carry target (agy is global / single-account, so it
  can't take a `/tank` handoff). Reach agy explicitly when you want it.
- **`clikae tanks` shows an agy tank's real account.** The ACCOUNT column now reads
  agy's signed-in email (the same source the board uses, so the two agree) instead of
  a `(active)` state marker.

### Changed / docs

- New **[docs/EXPECTATIONS.md](docs/EXPECTATIONS.md)** — an "is this a bug?" guide to
  deliberate-but-surprising behaviours (the fuel dot, codex's UTC reset time, agy's
  global switch, account-level limits, …).
- Doc corrections: the board's language key is **`l`** (not `h`); `lang` opens a
  picker (not a blind cycle); `handoff` auto-detects a local summariser
  (`CLIKAE_HANDOFF_AUTOLOCAL=0` to disable); `auto` is claude-launched-only; `watch`'s
  next-tank is the same-engine-first ring; rc-backup timestamp format; `$LC_ALL`/`$LANG`
  resolution order; `env` listed in the grammar.

## [0.5.10] — 2026-06-05

### Fixed

- **`burn` no longer reroutes a headless job onto the tank you're actively using.**
  The original "燒爆" footgun: `clikae burn claude <X>` where the reserve walks onto
  `claude/C` — the tank an interactive session is live on — silently spends *that*
  conversation's quota. (A 2026-06-05 log had declared this fixed after testing
  **codex only**; the claude path was never covered and was confirmed still-live.)
  Now `burn`'s auto-reroute **skips a tank an interactive session holds** (detected
  via `live_dir_users`); pass `--allow-active` to override.
- **`burn` reserve is account-aware.** It skips a candidate tank that shares an
  account with one it already dried — same login = same quota = already dry, so the
  hop was wasted (e.g. `L`→`MFC` on one login).

### Changed

- The `agy` burn-refusal message reads truer ("agy is *already* global/single-account
  — there's no per-tank headless burn to do; just use it directly"), and `clikae
  tanks` now footnotes that agy is interactive-switch-only / not burnable.

## [0.5.9] — 2026-06-05

### Added

- **"✨ Update available" notice on the board.** When a newer clikae is out,
  `clikae` shows a codex-style prompt before the tank board — a ✨ banner + a 3-way
  choice: **update now** (runs the right command for your install — `brew upgrade
  clikae` or the curl installer, auto-detected; just *shown* if it can't tell, never
  a guess-run), **skip**, or **skip until next version**. Quiet and opt-out: the
  check is throttled to once a day, cached, offline-safe, and fully disabled by
  `CLIKAE_NO_UPDATE_CHECK=1`. Localised (en-US / ja-JP / zh-TW).
- **Carry a session onto another tank even when it still has fuel.** The Continue
  submenu gains a third choice — *carry this session to another tank* — so you can
  deliberately move a live conversation to another account, not only when the tank
  runs dry. (Shown for engines that can resume a carried session, when there's
  another tank to carry to.)
- **A capture-time tag on snapshot reset times.** codex (and agy) report a reset
  time clikae can only catch headless — codex in **UTC**, for whichever limit window
  it hit; agy as a relative "Resets in 3h" frozen at its last run. The board now
  appends "· seen HH:MM" (the local time we observed it), so a stale or off-timezone
  reset reads honestly as a snapshot rather than a live countdown. claude is exempt
  — its dry is re-read live each render and is already absolute + timezoned.

### Changed

- **`clikae burn --timeout` discloses its dependency.** It needs `timeout` /
  `gtimeout` (GNU coreutils); stock macOS has neither, so without it the run is
  **not** bounded — the flag help now says exactly that, and the warning is clearer.
  No silent promise of a bound the platform can't keep.

### Fixed

- Pinned a regression test for `clikae to`'s refusal when a shell is attached to
  more than one engine (it must ask, never guess which session to carry).

## [0.5.8] — 2026-06-05

### Added

- **Carry on from a dry tank, right from the board.** Pressing Enter on a
  Continue row whose tank is out of fuel no longer dead-ends on "resume" / "open
  fresh" — both of which only put you back on the exhausted quota. When the tank
  is dry, the submenu now leads with **carry this session onto the next fuelled
  tank**: a real `relay` (same engine resumes the conversation) or a written
  brief (cross engine), with "resume anyway" kept as an escape hatch.
- **codex tanks can light a red dot now.** codex's usage limit is exec-stdout-
  only — it never lands in a transcript, so the passive board had nothing to
  read and codex always showed `○` (no reading). `clikae burn` already detected
  it (and the vendor's verbatim reset phrase); it now **persists** that to a
  small dry-until store, so a later `clikae` shows codex red with its reset time.
  Self-clearing: a successful run clears it, and a stale marker ages out (6h)
  rather than pinning a tank red forever.

### Changed

- **The carry-onward selector is now a ring — account- and fuel-aware.** When a
  tank runs dry, `clikae to`, the BETA supervised auto-carry, and the board all
  pick the next tank by: **circling** the whole burn order (wrapping past the end
  — a tank *earlier* in your order is still a reserve, where before the list fell
  down once and stranded everything above you); preferring a fuelled **same-engine**
  tank (a real resume) over a cross-engine cold brief; and skipping any tank whose
  **account** is already exhausted. A usage limit hits the whole account, so a
  sibling tank sharing a dry login (same email) now reads dry too — no more
  pointless hop onto the same empty quota. When the *whole* ring is dry it says
  so, instead of hopping onto a tank that has no fuel either.
- The dry-tank board submenu's "open fresh" wording is clearer: it opens the
  **same** tank fresh — it never switched tanks (the old "換到這個油箱" read like a
  tank-picker). New dry-tank carry strings localised (en-US / ja-JP / zh-TW).

## [0.5.7] — 2026-06-04

### Added

- **`clikae app --board`** — a `.app` launcher for the **board** (your menu of
  recent sessions + tanks), not a single tank: one double-click button for the
  whole on-ramp. Works for Terminal, iTerm2, and Ghostty.
- **A helpful "engine isn't installed" message.** Switching to a tank whose CLI
  binary isn't on your PATH now reports it clearly — with a per-engine install
  hint (e.g. `npm install -g @anthropic-ai/claude-code`) — instead of a bare
  `exec: …: not found`. clikae switches accounts; it doesn't install the CLI.
  (New optional adapter hook `adapter_install_hint`.)

### Changed

- **The board shows only burnable fuel tanks** (claude / codex / agy). Tool-CLI
  tanks (gh, npm, aws, …) aren't AI sessions — "launching" one only printed a
  usage screen — so they now live in `clikae tanks` (the full inventory), not on
  the board. The adapters are unchanged; only their presence on the board is.
- **Ghostty `.app` launchers pass their command through a trusted config file**
  (`--config-file=`) instead of `-e`. Ghostty pops an "Allow Ghostty to execute…?"
  dialog for an externally-injected `-e` command (so a `-e` launcher looked like an
  empty shell until you clicked Allow); a config file is trusted, so the window
  just opens. The config is located at runtime via `path to me` (so the .app keeps
  working if moved), and the bundle is re-signed after the config is written so
  Apple Silicon doesn't block it.

### Fixed

- **The board no longer renders blank when there are 0 fuel tanks** (e.g. only
  tool-CLI tanks): a `grep -c .` returning exit 1 on a zero count aborted the whole
  render under `set -eo pipefail`.

## [0.5.6] — 2026-06-04

### Fixed

- **`rename` / `migrate` / `remove` no longer abort when the in-use process scan
  can't run.** v0.5.5's new cross-shell guard (`lib/core/proc.sh`) leaked
  `ps eww`'s exit code, so under `set -eo pipefail` a non-zero `ps` — on a
  locked-down host, a CI runner, or a restricted sandbox — took the whole command
  down instead of degrading to "couldn't scan, proceed". The scan is now truly
  best-effort, as HANDOFF §11 intended (no reading ⇒ no users found, never a hard
  error). Regression test added (a deliberately failing `ps` must not abort rename).

## [0.5.5] — 2026-06-04

### Added

- **agy is now real multi-account.** agy keeps its Google login in ONE machine-wide
  macOS Keychain item, so swapping the `~/.gemini` symlink alone left every agy tank
  riding the SAME account. `clikae agy <tank>` now carries the login WITH the tank:
  it stashes the outgoing tank's login into a clikae-namespaced Keychain slot and
  restores the incoming tank's (Keychain↔Keychain — the token never lands on disk);
  a fresh tank logs in clean instead of inheriting the previous account. `rename`
  carries the slot, `remove` forgets it. macOS-only; gated behind the existing agy
  multi-account consent, whose warning now discloses the Keychain carry.
- **`clikae burn <engine> <tank> --artifact <path> -- <cmd…>`** — a headless guarded
  task runner. Runs a task on a tank, verifies it by the **artifact** it must produce
  (never the exit code — `codex exec` exits 0 even when it hit its limit and wrote
  nothing), and re-fires the same task on the next reserve tank if this one runs dry.
  The headless sibling of `to`/`watch`; batch/parallelism stays the orchestrator's job.
- **codex sessions now appear in the board's "Continue" list** (cross-engine
  continuity). The codex adapter gained `adapter_transcript_path` / `recent_sids` /
  `session_title` / `resume_args`, matching on the rollout's recorded `cwd` (codex
  doesn't slug `$PWD` like claude). Resume via `codex resume <uuid>`.
- **codex usage-limit detection from plain `exec` output** — `limit_line_is_real`
  now matches codex's plain-text limit line (not just `--json`), with reset-time
  parsing (`limit_codex_reset`) and a captured-output check (`limit_output_dry`) that
  `burn` uses to tell a dry tank from a task failure.
- **`clikae tanks` marks the active agy tank** with `(active)` — the one fact that's
  knowable for sure (agy doesn't persist its account email to disk, so we never fake one).

### Fixed

- **`clikae status` no longer crashes** when an adapter-less tank (agy) exists. The
  no-args view aborted silently (empty output, exit 1) because `load_adapter` `exit`s
  rather than returns on a missing adapter, and the `||` guard was dead code under
  `set -eo pipefail`. It now gates on the adapter file and renders agy as a new
  `global` state showing its machine-wide `~/.gemini` symlink target.
- **rename / migrate / remove now refuse to move a tank a live session in ANOTHER
  terminal is still using** (the phantom-tank bug): the old guard saw only the shell
  running clikae. New `lib/core/proc.sh` scans all same-uid processes — an interactive
  session hard-fails (not `--force`-able); only background daemon/spare workers warn.
- **`clikae env agy`** (and app/alias/run/relay/migrate when handed agy) now give a
  helpful "agy is global — use `clikae agy <tank>`" message instead of the misleading
  "No built-in adapter for 'agy'".

### Changed

- **`clikae watch codex` is now honest**: codex records its usage limit only in the
  exec output stream, never the rollout transcript, so a transcript tail can't catch
  it. `watch codex` says so and points at dispatch-time detection (`clikae burn`),
  rather than tailing a file that will never carry the marker.

## [0.5.4] — 2026-06-03

### Changed

- **The board's status dot is now a fuel gauge, not a "you are here".** One axis,
  one reading per tank, like a traffic light: 🔴 dry (over limit, verbatim reset
  phrase) · 🟢 ready · ○ no reading (engines clikae can't read from disk, e.g.
  codex — honestly blank, never a guessed green). The old green "active" dot was
  confusing — it meant a global symlink for agy but a per-shell env var for claude,
  and "current account per engine" is switcher-thinking clikae isn't. "Which tank
  am I on" now lives only with the cursor, the burn-order position, and the `← here`
  text label (the `active` flag still drives the launch target). See
  `docs/DESIGN-board-fuel-dots.md`. Dot legend added to the `?` overlay (i18n).

### Added

- **Weekly-usage caution dot — 🟡 (BETA).** When `clikae watch` sees Claude's own
  "used N% of your weekly limit" notice stream past, it captures the phrase
  **verbatim** (never computed — disk has no weekly denominator) and the board
  shows that tank a yellow ●. BETA because it's not yet confirmed the notice
  reaches a stream clikae can tail; until one is observed, yellow simply never
  lights (safe default). `limit_weekly_marker` / `limit_engine_detectable` added.

## [0.5.3] — 2026-06-03

### Added

- **Your tanks are a single burn order, and the board IS that order.** The home
  board is now one flat list (no engine grouping; engine shown as an inline tag),
  in the order clikae falls through when a tank runs dry. Arrange it in place with
  **`[` / `]`** (move up/down). `clikae <name>` switches to a tank by name alone
  (e.g. `clikae cver`) — a tank's name is its identity. Bare **`clikae to`** carries
  your session to the next tank in that order.
- **Supervised launch — auto-carry on a dry tank (BETA · claude · feedback welcome).**
  Start claude *through* clikae and, when the session hits its limit, clikae carries
  you onward to the next tank in your burn order — in the **same terminal** (one
  redraw), conversation continuing. How much it does on its own is yours to choose:
  **`clikae auto ask|safe|full`** (or the board's `A` key) — safe default asks first;
  `safe` auto-resumes same-engine and asks before crossing engines; `full` just keeps
  going. Nothing runs in the background unless you launched it through clikae (no
  daemon — deliberate). Honest limits: one hop per run; interactive **codex** isn't
  auto-detectable yet (claude-only); the truly seamless in-place feel depends on the
  engine — please report how it behaves. `clikae status` shows what it carried.
- **The "what clikae did" log.** Carries (`clikae to`, the board's `r`, and the
  supervised auto-switch) are recorded; `clikae status` shows a **recent carries**
  tail so you can see what moved where, even while away.

### Changed

- **Your tanks ARE the fuel reserve — the `pool` concept is gone.** The separate,
  CLI-only "fuel pool" was undiscoverable (you couldn't set it from the board) and
  redundant with the tanks clikae already knows. Removed entirely (`clikae pool`,
  `lib/core/pool.sh`, the board's fuel-pool line). Falling through to another tank
  now works with zero setup:
  - **`clikae to`** (no target) carries your session to the **next tank of the
    engine you're on** — a real resume, skipping any tank that's itself over quota.
    Name a tank to pick it; name an engine to cross (a cold-start brief).
  - **`clikae watch`** falls through to the same next-tank logic; cross-engine
    still takes an explicit `--to`.
  If you ever want a custom order, that belongs on the board (reorder the tanks) —
  not a hidden file. New core helper `next_tank`.

### Added

- **Interface localisation — en-US / ja-JP / zh-TW.** The dashboard, prompts, and
  key hints now speak your language. A bash-3.2-safe string table
  (`lib/core/i18n.sh`) loads one set of `T_*` globals per render — no per-keypress
  cost. Resolution: `$CLIKAE_LANG` env > saved choice (`clikae lang <code>`) >
  `$LANG`/`$LC_ALL` > en-US. Set it with **`clikae lang en-US|ja-JP|zh-TW`** or flip
  it **live with the `h` key** in the board. The katakana wordmark `ｷﾘｶｴ` stays as
  the brand mark in every language. This also _cleanly separates_ the previously
  mixed-in strings (續上次 / 無痕 / 接回) so each language renders consistently.
- **A more capable interactive board.** New keys: **Tab / Shift-Tab** to move,
  **`g` / `G`** to jump to top / bottom, **`1`-`9`** to jump to a row, **`/`** to
  live-filter tanks, and **`?`** for a full, localised key legend (so every action
  stays discoverable without crowding the footer).
- **`a` now renames the whole TANK**, not just its alias — it runs `clikae rename`,
  carrying the managed alias and saved login across. Alias-only edits stay at
  `clikae alias` on the CLI. (agy tanks are a global `~/.gemini` target and can't
  be renamed.)
- **Continue rows offer a choice.** Pressing Enter on a 續上次 / continue row now
  opens a tiny menu: **resume that exact session**, or **switch to its tank with a
  fresh session** (換油箱開新局).

### Fixed

- **Long recaps wrap with a hanging indent.** A continue row's recap no longer
  spills back to column 0 when it wraps — continuation lines align under the
  recap's first word.
- **CJK labels line up.** The board's left-hand labels (launch / fuel pool / more)
  now pad by display width, so Japanese / Chinese labels align like the English
  ones instead of drifting.
- **CJK recaps wrap correctly.** A Chinese/Japanese recap no longer overflows and
  hard-wraps to column 0 — the wrapper now budgets by DISPLAY width (full-width
  glyphs = 2 cols), not character count. Long/garbled titles are truncated.
- **Polished from dogfeeding:** language is the **`l`** key and opens a select menu
  (not a blind cycle); a **"Tanks"** header sits above the tank list; **agy** shows
  its short name `[agy]` and its signed-in Google account on hover (read from its
  own log), sits under "Also available" instead of floating, and its tanks rename
  too; the new-tank picker groups **AI engines vs tool CLIs**; the shell alias is
  retired from the board (the tank name is the identity); fresh logo.

### Hardened

- **Over-quota detection is future-proofed.** The structural transcript greps that
  spot a genuine Claude session/usage limit now tolerate optional whitespace after
  JSON colons, so a future Claude Code that pretty-prints its `.jsonl` can't
  silently break the `!` badge. Timestamps are compared by bare ISO value. Locked
  in with regression tests for the exact session-limit shape (middot reset phrase
  + `apiErrorStatus:429`) and a spaced-JSON variant. (Detection itself already
  handled the new "session limit" wording — confirmed against a real burn.)

## [0.5.2] — 2026-06-02

### Added

- **The interactive board leads with "continue".** When this directory has
  sessions you can resume, `clikae` now opens with a **續上次 / continue list** at
  the top — your most recent sessions across all tanks (newest first), each titled
  by Claude's own ai-title and marked with a status dot consistent with the tanks:
  ● if that session is on the account you're using right now, ○ if it's on
  another — so you can see at a glance which ones mean switching accounts. Press Enter to reopen the selected one
  (`clikae <engine> <tank> -- --resume <id>` under the hood); the selected row
  also expands to a one-line **recap** — _"where you left off + next step"_ — read
  free from Claude's own session summary (`away_summary`, the `※ recap:` it shows
  at the bottom of a session), so you know what a session was doing before you
  jump back in. Sessions without a recap fall back to showing their age + an
  Enter-to-resume hint, so the hover detail is always there. It only appears for engines that can resume by id (new
  `adapter_resume_args` hook), so the affordance never lies, and it's absent in a
  brand-new directory. Listing stays fast — sessions are ranked by mtime and only
  the few rows shown read their title/recap (`adapter_recent_sids` /
  `adapter_session_title` / `adapter_session_recap`). The board also
  pins the logo top-right on wide terminals, no longer flickers on each keypress
  (the whole frame is composed once and written in a single pass — no per-line
  repaint, no full-screen clear), and adds an `x` key to open the selected tank
  **無痕** — with throwaway memory (`--ephemeral`), a clean amnesiac session that
  leaves nothing behind. Tank rows now collapse to a status dot + name, expanding
  to the account, alias, and reset time only for the selected row (a hover
  detail), so a long list reads at a glance. Board glyphs are ASCII-safe (no
  emoji or rare codepoints a terminal font might drop).
- **On-device handoff briefs — local-first, private, free.** When you carry a
  session across engines (`clikae to <other-engine>`, `clikae handoff`), clikae
  now auto-detects a LOCAL model already on your machine — `apfel` (Apple's
  on-device Foundation model, macOS 26), `ollama`, or `llm` — and writes the
  brief **on-device**. Nothing is bundled or installed by clikae; your session
  content (which may include source or secrets) never leaves the machine to make
  the handoff, it costs nothing, and it works offline. The choice is announced
  and fully overridable (`$CLIKAE_HANDOFF_SUMMARIZER`), can be turned off with
  `CLIKAE_HANDOFF_AUTOLOCAL=0`, and always falls back to the dependency-free raw
  extract. The transcript is first cleaned into a compact digest (capped via
  `CLIKAE_HANDOFF_CONTEXT_CHARS`, default 8000 chars) so it fits a small
  on-device model's context — which also yields more accurate, less hallucinated
  briefs than feeding a raw JSONL tail.

### Changed

- **Session titles now use Claude's own AI-generated name.** Claude Code writes
  a human-readable title into each transcript (`{"type":"ai-title",…}`, e.g.
  _"Lucky number confirmation"_) — the same name it shows in its session list.
  `clikae relay`'s preview card and session picker now prefer that title over
  the raw opening prompt, for free (no local model). Sessions without one — and
  other engines — fall back to the opening user message as before.

## [0.5.1] — 2026-06-01

### Added

- **A responsive welcome screen with the clikae logo.** First-run `clikae` (no
  tanks yet) now shows the logo (`assets/logo.txt`, bright-cyan): on a wide
  terminal the copy sits **beside** it (logo left, text right, placed with
  cursor-column moves); on a narrow terminal or a pipe it **stacks** — reflowing
  to the terminal width like a responsive page. Width is read with `stty size`
  (not `tput cols`, which returns the terminfo default inside a command
  substitution, so it can't see a narrow window). The everyday tank board is
  unchanged (no logo — it would bury your tanks). `install.sh` and the Homebrew
  formula now ship the `assets/` directory.

## [0.5.0] — 2026-06-01

### Fixed

- **`clikae to` / `relay` / `handoff` now auto-detect the source after a bare
  switch.** The switch, the aliases, and the `.app` all run the engine with a
  prefix assignment that never reaches the parent shell, so after a session
  `$CLAUDE_CONFIG_DIR` was unset and `clikae to <other>` couldn't tell which tank
  you were on (surfaced by the real-claude dogfood). Source detection now falls
  back, when no env var is set, to **the tank with this directory's most recent
  transcript** — "the session I was just in here" — so the headline
  switch → work → `to` flow works from one shell. Stateless (no breadcrumb);
  works regardless of how the session was launched.
- **Dogfood cleanups (v0.5.0 real-claude pass):** the home board's launch hint
  teaches the bare switch instead of `run`; the relay preview shows a real title
  for sessions whose opening message is a plain `"content"` string (current
  Claude Code stored it as a string, not a `text` array, so it read
  "(no preview)"); and the agy takeover is described honestly as one `[y/N]`
  confirmation (not "multi-confirm").

### Changed

- **clikae is a macOS / Linux tool; Windows support is now community/unsupported.**
  It's bash, and that's the pitch ("every line is auditable"). The PowerShell
  module in `powershell/` is no longer part of the maintained grammar (it lacks
  the v0.5 fuel-tank grammar) — kept as a community-contributed port, with its
  Windows CI job made informational (`continue-on-error`, never gates a release).
  Windows contributors are welcome to carry it forward. README/`powershell/README`
  updated; the maintained suite is bats (now with every assertion enforced —
  `set -e` + `|| false` on `[[ … ]]`, see `tests/README.md`).

### Added

- **`clikae env <engine> <tank>`** — print `export VAR="value"` lines to `eval`,
  the explicit way to put the current shell *on* a tank so the engine's own
  command and `clikae status` / `to` see it: `eval "$(clikae env claude work)"`.
  Flag-strategy engines (no config env var) say there's nothing to export.

- **`clikae <engine> <tank> --ephemeral` — run with throwaway memory.** For the
  leave-no-trace run: the engine's long-term memory is pointed at a `mktemp -d`
  throwaway that's discarded on exit, while the tank's real memory is stashed
  aside and restored untouched. Login and transcripts are normal — only the
  memory store is throwaway. Runs the engine as a child (not `exec`) so cleanup
  fires; a crashed run self-heals on the next `--ephemeral`. Engine-gated by a new
  optional adapter hook `adapter_memory_dir` (claude defines it; others reject it
  cleanly). Honest scope: clikae guarantees the *memory dir* is throwaway, not
  that the engine "remembers nothing anywhere" (caches/history/Keychain are out of
  reach). First of the §10 "memory control plane" (docs/grammar.md §10.4); bats in
  `tests/bats/ephemeral.bats`.

- **The fuel-tank grammar — clikae is now the verb.** The name is 切り替え
  (*switching*), so the headline action carries no verb of its own: **`clikae
  <engine> <tank>`** switches an engine to one of your tanks and runs it (`run` is
  a hidden alias). One **`clikae to <target>`** carries your current session
  onward — same engine resumes the conversation, a different engine gets a written
  brief — replacing the separate `relay`/`handoff` verbs (kept as hidden aliases),
  with the mechanism announced at runtime. Listing is **`clikae tanks`** (`list`
  stays as an alias). The vocabulary is **engine** (a.k.a. CLI) + **tank** (a.k.a.
  profile) + **fuel/dry** throughout help, the dashboard, `status`/`doctor`/`info`
  headers, and all messages; the on-disk `profiles/` layout and core function
  names are unchanged. The full design lives in `docs/grammar.md` (the SSOT), with
  §10 recording the open "memory control plane" frontier. A session-aware guard
  only prompts carry-vs-fresh when the current tank is over quota. bats 200/200.

- **Antigravity (agy) folds into the same verbs — no special subcommand tree.**
  agy hardcodes `~/.gemini` and ignores env vars, so clikae can't switch it
  per-shell. It now uses the **same verbs as every engine**, via an opt-in,
  reversible symlink-swap power mode: `clikae init agy <tank>` (the first one
  warns and asks before taking `~/.gemini` over, backs it up, migrates your login
  into a `default` tank), `clikae agy <tank>` (repoint the symlink — refusing
  while `agy` is live — and run, with a global-switch notice), `clikae remove agy
  <tank>` (removing the last tank offers to restore a normal `~/.gemini`), and
  `clikae agy --release` (restore a single-account `~/.gemini`, keep the tanks).
  The canonical engine name is **`agy`** (`antigravity` is a hidden long alias).
  Replaces the earlier `antigravity enable/add/use/disable` subcommand tree
  (which would have collided with the bare switch). Also fixed a latent crash
  where `clikae list`/`tanks` died on agy tanks (a missing-adapter `exit 1`
  propagating through `set -e`). bats rewritten (10 tests) against an isolated
  sandbox so no real `~/.gemini` is touched.

- **`clikae demo` — a guided tour in a throwaway sandbox.** A non-interactive,
  ~30-second walkthrough that runs entirely under a temp `CLIKAE_HOME`: it shows
  two fully isolated accounts of one CLI, the live tank board (one marked active
  in the shell), a fuel pool, and the relay payoff — then deletes the sandbox.
  Touches nothing real (not your `~/.clikae`, logins, or shell rc); the accounts
  are simulated (fake `.claude.json` labels), so it needs no installed CLI and no
  second account. The first thing you can safely hand a newcomer. Covered by bats
  (the tour runs, the real home is untouched, the sandbox is cleaned up).
- **Bare `clikae` now opens a home dashboard — your "tank board".** Typing
  `clikae` with no arguments used to print the help wall; it now opens a
  glanceable dashboard, the screen clikae wants to be the first thing you type:
  every profile (tank) grouped by CLI, the one **active in this shell** marked,
  the logged-in account and the **real managed alias name** beside each, an
  **"Also available"** section of relay-capable CLIs/targets you can open without
  a tank yet (e.g. `codex`, `agy` — chosen by who can take a handoff, so tools
  like `gh`/`npm` aren't listed), and the fuel-pool fall-through order.
  - On a **real terminal it's an interactive launcher**: ↑/↓ (or j/k) to move,
    Enter to open the selected tank, `r` to relay this shell's live session into
    it (from whichever profile is active here), `n` to create a new tank
    (arrow-key CLI picker, then name it), `a` to rename a tank's shell alias,
    `d` to delete a tank (confirms first), `q`/Esc to quit (leaving the board on
    screen). The mutating keys (`n`/`a`/`d`) run their action and **return to the
    menu** rather than dropping you back to the shell, so you can do several in a
    row; only the launching keys (Enter / `r`) leave. It uses the alternate
    screen buffer so your
    scrollback is untouched, and falls back to the **plain-text board** whenever
    output isn't a TTY (a pipe, a script, the GUI) — set `CLIKAE_NO_INTERACTIVE`
    to force that.
  - With no profiles yet it shows a **welcome** that scans the machine and names
    the supported CLIs you actually have, plus the exact first command. The full
    command reference moved one keystroke away to `clikae help`.
  New **`clikae doctor`** is a read-only health check (which CLIs are installed
  and logged in, profile counts, `CLIKAE_HOME` / shell-rc / PATH, and targeted
  next steps); a shared read-only scanner (`lib/core/scan.sh`) backs both.
  Covered by bats (incl. guards that the last adapter row isn't dropped, the
  agent/target filter, and that colour escapes don't leak as literal text).
- **Machine-readable `--json` across the read commands (for the v1.0 GUI).**
  `clikae list --json`, `status --json`, `pool --json`, and `info --json` now
  emit structured output for the planned menu-bar app and for scripting. The
  three inventory/state views form a data trio: `list` (every profile across
  CLIs: `{cli, profile, account, path}`), `status` (active profile per CLI in
  this shell, with a `state` enum: active | default | external | flag |
  noadapter), and `pool` (the fall-through order: `{position, target, cli,
  profile}`). Each command builds **one canonical record** rendered by either
  the human table or the JSON array, so the two can't drift; JSON is escaped by a
  shared `lib/core/json.sh` (no jq). The PowerShell module gains the matching
  surface — a new **`Get-ClikaeStatus`** (the `clikae status` equivalent) plus a
  `-Json` switch on it and on `Get-ClikaeProfile`, with array output that holds
  up on Windows PowerShell 5.1. (`info`'s human view also stopped mangling the
  adapter list — `paste`'s alternating-delimiter quirk.)
- **`clikae handoff <cli> [<profile>]` — a portable session handoff brief.** The
  real pain when a tank runs dry mid-task isn't the lost conversation, it's that
  the *next* tank starts blind. `handoff` reads the current directory's most
  recent session (read-only) and writes a short, vendor-neutral brief — what's
  being worked on, what's done, what's next — that any other profile / model /
  vendor can pick up. With `$CLIKAE_HANDOFF_SUMMARIZER` (or `--summarizer <cmd>`)
  set to a **local or cheap model**, the session tail is piped to it and its
  output is the brief, so it costs nothing on the tank that just ran dry; with no
  summarizer you get a dependency-free raw extract (metadata + recent prompts),
  clearly labelled as raw. New optional adapter hook `adapter_transcript_path`
  (claude reads `<dir>/projects/<pwd-slug>/<id>.jsonl`; the slug rule now lives
  there and `adapter_relay` reuses it). Covered by bats. Pure bash/grep/sed — no
  jq, python, or network.
- **`clikae handoff … --to <target>` — switch model or vendor in one command.**
  After writing the brief, hand it straight to the next tank: it starts that
  target seeded with the brief as its opening prompt (exec, like `run`/`relay`).
  Targets are either another account of a *switchable* CLI — `--to codex/work`,
  `--to claude/b` — via a new optional adapter hook `adapter_start_with_prompt`
  (claude + codex), or a **handoff target**: a single-account vendor you can hand
  off to but can't profile-switch. First one: **`antigravity`** (`--to antigravity`
  starts Google's `agy -i` with the brief). Antigravity's CLI hardcodes `~/.gemini`
  with no config-dir override (verified on a real install), so it can't be a
  switchable adapter — handoff targets live in `lib/targets/` and stay out of the
  profile/adapter machinery (and the cross-language PS parity).
- **`clikae watch` + `clikae pool` — ambient relay (notice a dry tank, switch).**
  `watch <cli> [<profile>]` tails the current session's transcript and, when it
  looks like the tank ran dry, hands off to the next tank — **offering first** by
  default, or **automatically after a one-time consent** with `--auto` (it asks
  once, remembers in `$CLIKAE_HOME/auto-relay-consent`, then auto-switches and
  tells you). Where it goes next comes from the **fuel pool**: an ordered,
  user-owned list managed by `clikae pool add|remove|list` (or `--to <target>`
  to override). The handoff reuses `clikae handoff`, so a switchable target keeps
  going on its own quota. **Honesty caveat, also in the code and `--help`:** an
  interactive CLI hitting its limit gives no exit code and fires no hook, so the
  only signal is what the limit writes into the transcript — and the exact marker
  is *not yet confirmed against a real limit event*. The match pattern is a
  best guess, fully overridable (`--pattern` / `$CLIKAE_LIMIT_PATTERN`), and
  `clikae watch --check` reports whether it would fire on the current session so
  you can confirm/tune it the first time you actually get limited. The live tail
  loop is smoke-tested; detection, pool fall-through, and consent are bats-covered.
- **Fixed account-label extraction on real `.claude.json`.** The file is
  pretty-printed (`"emailAddress": "you@…"`, whitespace after the colon), which
  the extractor didn't match — and worse, the no-match `grep` propagated failure
  under `set -eo pipefail`, so `clikae list` / `status` aborted with exit 1 on any
  real, logged-in profile. Now tolerates the whitespace and never propagates a
  miss. (Both bugs were in the unreleased account-label work; caught dogfooding.)
- **Fixed an adapter-hook leak across adapters.** `load_adapter` now clears all
  adapter hooks before sourcing the next adapter, so an optional hook one adapter
  defines (e.g. `adapter_start_with_prompt`) is never inherited by another that
  doesn't — exposed by `handoff --to`, the first path to load two adapters in one
  process.
- **Account labels + `clikae rename` (stop squinting at `a`/`b`).** `clikae list`
  and `clikae status` now show an **ACCOUNT** column with the logged-in account
  where the adapter can read it — for claude, the email from `.claude.json` (via a
  new optional adapter hook `adapter_account_label`, pure grep/sed, no jq). New
  **`clikae rename <cli> <old> <new>`** renames a profile: moves the directory,
  rewrites the managed alias (keeping a custom alias name, else swapping the
  default `<cli>-<old>` → `<cli>-<new>`), and — for claude on macOS — carries the
  saved Keychain login across (reusing the `--keep-login` mechanism) so you don't
  re-login. It refuses if the target exists or the profile is in use in this shell
  (a data-integrity guard, like `migrate`). Covered by bats.
- **`flag` strategy + two new adapters (now 13).** Adds a `flag` adapter strategy
  for CLIs that have no config-directory env var and instead take a flag — via a
  new optional adapter hook `adapter_flag_args <dir>` that the alias / `.app` /
  `run` generators append after the binary. New adapters: **`codex`** (OpenAI
  Codex CLI, env-dir `CODEX_HOME` — a cheaper model/vendor to route work to) and
  **`vercel`** (flag strategy, `--global-config <dir>`). The alias/`.app` command
  assembly is centralised in `adapter_command`. `clikae status` reports `(n/a)`
  for flag-based CLIs (nothing to read from the environment). The PowerShell
  module mirrors all of this (codex + vercel in the adapter table, `flag`
  handling in the env/function/invoke/shortcut paths, new `Get-ClikaeFlagArgs`).
- **macOS menu bar app skeleton (`gui/ClikaeMenuBar`, v1.0 track).** A SwiftPM +
  AppKit `NSStatusItem` app that builds with the Command Line Tools (no Xcode):
  lists profiles grouped by CLI, check-marks the active one (`clikae status`),
  click-to-launch a profile (`clikae run`), a per-CLI **Relay → …** submenu
  (`clikae relay`), Refresh, and Quit. The CLI stays the source of truth — the
  app only shells out to it. Prefers Ghostty for the terminal it opens, falling
  back to Terminal.app. Build-verified; packaging as a signed `.app` is a future
  step.
- **`clikae app --terminal <app>` — choose the terminal the launcher opens.**
  In addition to Terminal.app (default), the generated `.app` can open **iTerm2**
  (`--terminal iterm2`) or **Ghostty** (`--terminal ghostty`). Terminal.app and
  iTerm2 are driven via their AppleScript scripting APIs; Ghostty has no
  window-opening CLI on macOS, so its launcher goes through
  `open -na Ghostty.app --args --title=… -e /bin/zsh -lc '…'` (env vars and
  spaces in paths preserved). The default target can be set with the
  `$CLIKAE_TERMINAL` environment variable. The chosen terminal must be installed;
  `app` fails with a clear message otherwise. Covered by bats (Ghostty path
  asserted when installed; the not-found path otherwise).
- **`clikae relay <cli> [<from>] <to>` — hand a live session to another profile.**
  clikae's origin story is keeping a second account because one account's quota
  runs out mid-task; `relay` makes that switch seamless. For Claude Code it copies
  the current directory's most recent transcript from the source profile into the
  target profile and resumes it (`claude --resume <id>`), so the conversation
  continues but new turns burn the target profile's quota. The source profile is
  never modified (relay copies, never moves), and with no transcript to carry it
  just starts a fresh session. The source profile is auto-detected from this
  shell's env var when only the target is given. Implemented via a new optional
  adapter hook `adapter_relay <from_dir> <to_dir>` (Claude-only; other adapters
  fall back to a plain start under the target). Covered by bats.
- **`clikae status [<cli>]` — show which profile each CLI is on in this shell.**
  Reads the live value of each adapter's env var and resolves it back to a clikae
  profile. Reports `(default)` when the var is unset and `(external)` when it
  points outside the clikae profile store. Foundational for the planned menu-bar
  GUI. Covered by bats.

## [0.4.0] — 2026-05-30

### Added

- **Four more built-in adapters (now 11 total).** `az` (Azure CLI, env-dir
  `AZURE_CONFIG_DIR`), `npm` (env-file `NPM_CONFIG_USERCONFIG` — a per-profile
  `.npmrc` holding registry auth tokens), `terraform` (env-file
  `TF_CLI_CONFIG_FILE` — Terraform Cloud / registry credentials) and `pulumi`
  (env-dir `PULUMI_HOME`). The two env-file adapters seed an empty config file
  on `init`. The Windows PowerShell adapter table is kept in sync.
- **Windows / PowerShell support (v0.4).** New `powershell/Clikae.psm1` module
  ports the tool to native Windows PowerShell — no bash required. It mirrors the
  built-in adapters and the profile-store layout, and since PowerShell aliases
  can't carry env vars it writes a sentinel-wrapped *function* (e.g.
  `claude-work`) into your `$PROFILE` instead of an alias. Verbs: `New-`/`Get-`/
  `Remove-`/`Invoke-ClikaeProfile`, `Add-ClikaeFunction`, `Get-ClikaeAdapter`,
  and a Windows-only `New-ClikaeShortcut` (`.lnk`). Backs up `$PROFILE` before
  editing and supports `-WhatIf`/`-Confirm`. Covered by a Pester suite
  (`powershell/Clikae.Tests.ps1`) run in CI on `windows-latest` under both
  PowerShell 7 and Windows PowerShell 5.1.
- **`clikae migrate` in-use guard.** `migrate` now refuses to move a config
  directory that the CLI is currently using in your shell — i.e. when the live
  `$CLAUDE_CONFIG_DIR` (or whichever env var the adapter uses) points at a dir
  slated to move. Previously this was only documented as a sharp edge; running
  `migrate` from inside the very session whose config dir was being moved could
  pull the directory out from under the live process and leave split state. The
  guard is not bypassed by `--force` (it protects data, it isn't a confirmation)
  and never blocks `--dry-run`.

### Changed

- CI: bumped `actions/checkout` to v5 (the v4 pin runs on the now-deprecated
  Node 20 runtime) and added a `windows-latest` Pester job.

### Fixed

- CI: the bats step now runs with `-r`, so the `tests/bats/adapters/`
  subdirectory is actually executed. It was previously skipped — `bats` does not
  recurse into subdirectories without the flag — meaning the adapter-listing
  tests never ran in CI.

## [0.3.0] — 2026-05-29

### Added

- **Homebrew tap.** `brew install CVERInc/clikae/clikae` now works, served from
  the [`CVERInc/homebrew-clikae`](https://github.com/CVERInc/homebrew-clikae)
  tap (formula tracks v0.3.0).
- **`clikae migrate --keep-login`.** On macOS, Claude Code stores its OAuth token
  in the login Keychain keyed by the `CLAUDE_CONFIG_DIR` path, so migrating
  (which moves the dir to a new path) otherwise forces a one-time re-login per
  profile. `--keep-login` carries the saved token from the old path's keychain
  entry to the new one as part of the move. Implemented as an optional adapter
  hook (`adapter_migrate_credentials`) so the keychain logic stays in
  `lib/adapters/claude.sh`; off by default, and the token never leaves the
  Keychain.

### Changed

- Documented that migrating a claude setup on macOS asks you to log in again
  unless you pass `--keep-login` — with the why (keychain token keyed by the
  config-dir path) and both recovery paths — in `docs/usage.md` and
  `docs/troubleshooting.md`.
- New `docs/claude-on-macos.md` recording two macOS-specific Claude Code
  behaviours found while dogfooding: the Keychain-stored login token (keyed by
  the config-dir path) and the "Welcome back" box vs compact logo (driven by
  `.claude.json` counters + `CLAUDE_CODE_FORCE_FULL_LOGO`, never the path).
  Confirmed against the Claude Code 2.1.156 binary. Linked from the README and
  troubleshooting.

- Docs split: README trimmed to "what + why" plus a 30-second demo and links;
  install, full usage/command reference, the `migrate` guide, and how-it-works
  moved into `docs/installation.md` and `docs/usage.md`; new
  `docs/troubleshooting.md`.

## [0.2.0] — 2026-05-28

### Added

- Built-in adapters for **GitHub CLI** (`gh`), **Google Cloud** (`gcloud`),
  **Docker** (`docker`), **Helm** (`helm`), **kubectl** (`kubectl`, the first
  `env-file` adapter), and **AWS** (`aws`, the first `env-var` adapter).
- `clikae migrate [<cli>]` — adopt a hand-rolled "config dir + shell alias"
  setup (e.g. the `~/.claude-acct-{a,b}` dual-account pattern) into clikae: it
  moves each referenced config directory under `~/.clikae/profiles/<cli>/<p>/`
  and rewrites the alias into clikae's managed sentinel block. Previews the plan
  and confirms first, backs up the rc once, and never overwrites an existing
  profile. Supports `--dry-run` and `--force`.
- `bats-core` test suite under `tests/bats/` (init, alias, list, remove, app,
  migrate, adapters, and bash-3.2 compatibility guards). Each test runs in an
  isolated throwaway `$HOME` + `$CLIKAE_HOME`.

### Fixed

- `clikae app` produced an uncompilable AppleScript on macOS: the command was
  substituted into the template with `sed`, but BSD/macOS `sed` strips
  backslashes from the replacement string, so the escaped `\"` collapsed to `"`
  and terminated the AppleScript string early. Substitution now uses bash
  parameter expansion (and escapes backslashes before quotes), so launchers
  compile and run correctly. This path was never exercised in v0.1.

## [0.1.0] — 2026-05-28

### Added

- Initial v0.1 scaffold: pure-bash CLI dispatcher (`bin/clikae`) with a small
  modular `lib/` (core, commands, adapters, templates).
- `clikae init <cli> <profile>` — create a profile under `~/.clikae/profiles/<cli>/<profile>`.
- `clikae alias <cli> <profile>` — write a managed alias block to the user's shell rc.
- `clikae app <cli> <profile>` — generate a macOS double-click launcher `.app`
  with a custom Terminal window title.
- `clikae run <cli> <profile> [-- args]` — run a CLI with a profile, no alias needed.
- `clikae list`, `clikae info`, `clikae adapters`, `clikae help`.
- `clikae remove <cli> <profile>` — atomically clean up the dir, alias block, and `.app`.
- Built-in adapter for **Anthropic Claude Code** (`CLAUDE_CONFIG_DIR`).
- Adapter template and developer guide for adding new CLIs.
- `install.sh` for `curl | bash` installs and a Homebrew formula template.
- MIT License.

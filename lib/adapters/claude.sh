# shellcheck shell=bash
# lib/adapters/claude.sh — adapter for Anthropic Claude Code CLI.
# Reference: https://docs.claude.com/en/docs/claude-code/iam (CLAUDE_CONFIG_DIR)

adapter_meta_name()        { echo "Claude Code"; }
adapter_meta_cli_binary()  { echo "claude"; }
adapter_meta_env_var()     { echo "CLAUDE_CONFIG_DIR"; }
adapter_meta_strategy()    { echo "env-dir"; }
adapter_meta_description() { echo "Anthropic Claude Code CLI (credentials + settings in CLAUDE_CONFIG_DIR)"; }
# Optional: how to install the binary, shown when a switch finds it missing.
adapter_install_hint() { echo "npm install -g @anthropic-ai/claude-code"; }

# Optional hook (#60 round-1 review): declares this adapter maps `clikae
# burn`'s --permission onto its own headless permission flag, and which modes
# it accepts. burn.sh checks for this function's PRESENCE, not its cli_binary
# name — an adapter that doesn't define it gets a truthful degradation line
# instead of silently keeping a fixed mode under the name of a mode it never
# actually ran (see grok, which has no --permission mapping despite shipping
# its own --permission-mode).
adapter_meta_permission_modes() { echo "acceptEdits auto"; }

# Per-tank CLAUDE_CONFIG_DIR isolation is meant for IDENTITY state (auth token,
# transcript history, keychain slot) — it was never meant to also isolate
# ASSETS the user hand-authors once and expects everywhere (personal skills,
# slash commands). Claude Code reads both of those from
# $CLAUDE_CONFIG_DIR/{skills,commands}, so a freshly-created tank silently
# couldn't see anything under ~/.claude/skills or ~/.claude/commands — a real
# bug hit 2026-07-01 (tank saw none of the user's personal skills). Fix:
# share-by-default via symlink, but only when the tank has NOT already got its
# own real directory there — an existing real dir (or a symlink the user made
# themselves) is a deliberate override and must never be touched.
#
# Idempotent and safe to call on every switch (see adapter_run below), so
# tanks created before this fix self-heal the next time they're used — no new
# command for the user to learn or remember to run.
_claude_link_shared_asset() {
  local profile_dir="$1" name="$2"
  local src="$HOME/.claude/$name"
  # Nothing to share, or this tank's own config dir IS ~/.claude (no isolation
  # in play) — leave alone either way.
  [ -d "$src" ] || return 0
  [ "$profile_dir" = "$HOME/.claude" ] && return 0
  # Existing entry (real dir or user's own symlink) = an intentional
  # per-tank override. Never clobber it.
  if [ -e "$profile_dir/$name" ] || [ -L "$profile_dir/$name" ]; then
    return 0
  fi
  ln -s "$src" "$profile_dir/$name" 2>/dev/null || true
}

adapter_init() {
  local profile_dir="$1"
  _claude_link_shared_asset "$profile_dir" "skills"
  _claude_link_shared_asset "$profile_dir" "commands"
}

# Optional hook: paths, relative to a tank dir, that CLAUDE ITSELF writes
# there — never anything clikae writes. #61 round-2 P1-1: no longer a
# precondition for adoption (the one-time sweep in profile_store.sh is
# inclusive) — `doctor` uses this only as a read-only hint explaining why a
# stray directory looks like it used to be a claude tank.
#
# #61 round-2 P2-3 (corrected): `settings.json` used to be listed here too,
# but that file is what `clikae settings apply`/`init`'s permissions
# template WRITE — never something claude itself creates — so naming an
# empty directory on the command line (`clikae settings apply claude
# zzempty`) seeded exactly the fingerprint this hook is supposed to require
# the ENGINE to have produced, and the next walk adopted it as a permanent
# tank. `.claude.json` alone is real: claude writes it the moment it logs
# in, whether or not a tank was ever touched by `settings apply`.
adapter_tank_fingerprint() {
  printf '.claude.json\n'
}

# Optional hook: path to this tank's config file that holds `mcpServers` (used
# by `clikae mcp` / fleet_mcp_prelaunch, lib/core/fleet_mcp.sh, to fan the
# fleet-wide MCP list into every non-solo tank). Claude Code keeps user-scope
# MCP servers in the same top-level file as everything else (oauthAccount,
# projects, caches) — fleet_mcp_prelaunch only ever touches the mcpServers key.
adapter_mcp_config_file() {
  local profile_dir="$1"
  printf '%s/.claude.json\n' "$profile_dir"
}

# Optional hook: path to this tank's config file that holds `hooks` (used by
# `clikae hooks` / fleet_hooks_prelaunch, lib/core/fleet_hooks.sh, to fan the
# fleet-wide hook list into every non-solo tank). Claude Code keeps hooks in
# settings.json, beside the permissions clikae's own template writes — so
# unlike .claude.json this file exists from the moment a tank does, and a
# brand-new tank gets its hooks without waiting for a first launch.
#
# 🔴 The writer is _settings_snapshot/_settings_write_file (lib/commands/
# settings.sh), which derives the path from the tank directory: an engine
# whose hooks live under a DIFFERENT name must not implement this hook until
# it has a writer of its own. fleet_hooks_prelaunch refuses the mismatch
# rather than editing a file it was never told about.
adapter_hooks_config_file() {
  local profile_dir="$1"
  printf '%s/settings.json\n' "$profile_dir"
}

# Print KEY=VALUE pairs (one per line) to export when activating this profile.
adapter_export_env() {
  local profile_dir="$1"
  printf 'CLAUDE_CONFIG_DIR=%s\n' "$profile_dir"
}

# ── Stable executable path (#59) ─────────────────────────────────────────────
# Claude Code installs every version under ~/.local/share/claude/versions/<v>
# and repoints ~/.local/bin/claude. macOS TCC identifies an unsigned-bundle CLI
# by its RESOLVED executable path (signatures are byte-identical across
# versions), so each auto-update silently drops a Full Disk Access grant —
# background sessions just get EPERM, with no prompt. clikae therefore launches
# claude through a path it owns, $CLIKAE_HOME/bin/claude, kept as a HARD LINK
# (copy when the link crosses volumes) to the current version's binary.
# Never a symlink: TCC resolves symlinks, which would put the versioned path
# right back. Opt out with CLIKAE_CLAUDE_STABLE_PATH=0; =1 forces it on off
# macOS (default: on for Darwin only). Structural fix — TCC itself is untested.

_claude_stable_enabled() {
  case "${CLIKAE_CLAUDE_STABLE_PATH:-auto}" in
    0|off|no|false) return 1 ;;
    1|on|yes|true)  return 0 ;;
  esac
  [ "$(uname -s 2>/dev/null)" = "Darwin" ]
}

_claude_stable_path() { printf '%s/bin/claude\n' "${CLIKAE_HOME:-$HOME/.clikae}"; }

# Resolve every symlink in <path> to the real file (no GNU readlink -f needed).
_claude_resolve() {
  local p="$1" d t n=0
  while [ -L "$p" ] && [ "$n" -lt 40 ]; do
    t="$(readlink "$p")" || return 1
    case "$t" in /*) p="$t" ;; *) d="$(cd -P "$(dirname "$p")" 2>/dev/null && pwd)" || return 1; p="$d/$t" ;; esac
    n=$((n + 1))
  done
  d="$(cd -P "$(dirname "$p")" 2>/dev/null && pwd)" || return 1
  printf '%s/%s\n' "$d" "$(basename "$p")"
}

# The installed binary the stable path should mirror ("" if none).
_claude_stable_source() {
  local c; c="$(command -v claude 2>/dev/null)" || return 1
  case "$c" in /*) ;; *) return 1 ;; esac
  local r; r="$(_claude_resolve "$c")" || return 1
  [ "$r" = "$(_claude_stable_path)" ] && return 1   # the stable path itself is on PATH
  [ -f "$r" ] && [ -x "$r" ] || return 1
  printf '%s\n' "$r"
}

# 0 when <stable> is exactly <src>: same inode (link) or same bytes (copy).
_claude_stable_current() {
  local stable="$1" src="$2"
  [ -f "$stable" ] && [ -x "$stable" ] || return 1
  [ "$(cat "$stable.source" 2>/dev/null)" = "$src" ] || return 1
  [ "$stable" -ef "$src" ] && return 0
  cmp -s "$stable" "$src"
}

# Print the executable to launch claude with. Refreshes the stable path when the
# installed target changed; on any failure falls back to plain `claude`.
_claude_launch_bin() {
  _claude_stable_enabled || { printf 'claude\n'; return 0; }
  local src stable tmp
  src="$(_claude_stable_source)" || { printf 'claude\n'; return 0; }
  stable="$(_claude_stable_path)"
  if ! _claude_stable_current "$stable" "$src"; then
    mkdir -p "$(dirname "$stable")" 2>/dev/null || { printf 'claude\n'; return 0; }
    tmp="$stable.new.$$"
    rm -f "$tmp"
    # Hard link first; a copy when the link fails (e.g. across volumes). The
    # rename is atomic, so a session already running the old inode is unharmed.
    if ln "$src" "$tmp" 2>/dev/null || cp -p "$src" "$tmp" 2>/dev/null; then
      if mv -f "$tmp" "$stable" 2>/dev/null; then
        printf '%s\n' "$src" > "$stable.source" 2>/dev/null || true
      else
        rm -f "$tmp"; printf 'claude\n'; return 0
      fi
    else
      rm -f "$tmp"; printf 'claude\n'; return 0
    fi
  fi
  printf '%s\n' "$stable"
}

# Optional hook (burn): the executable to run instead of adapter_meta_cli_binary.
adapter_launch_binary() { _claude_launch_bin; }

# Read-only doctor lines: the stable path, the version it mirrors, and whether
# the installed binary moved since (a stale link is the trap #59 exists for).
_claude_stable_doctor() {
  local stable src rec state
  stable="$(_claude_stable_path)"
  if ! _claude_stable_enabled; then
    printf '  %-16s %s\n' "claude path" "stable path off (CLIKAE_CLAUDE_STABLE_PATH) — launches through PATH"
    return 0
  fi
  src="$(_claude_stable_source)" || src=""
  if [ ! -f "$stable" ]; then
    printf '  %-16s %s\n' "claude path" "$stable — not created yet (made at the next launch)"
    return 0
  fi
  rec="$(cat "$stable.source" 2>/dev/null)"
  if [ -z "$src" ]; then state="installed claude not found on PATH"
  elif _claude_stable_current "$stable" "$src"; then state="up to date"
  else state="STALE — installed claude moved to $src; refreshed at the next launch"
  fi
  local ver="unknown"; [ -n "$rec" ] && ver="$(basename "$rec")"
  printf '  %-16s %s\n' "claude path" "$stable → version $ver — $state"
}

# Exec the CLI with this profile's env applied.
adapter_run() {
  local profile_dir="$1"; shift
  # Self-heal tanks created before shared-asset linking existed.
  _claude_link_shared_asset "$profile_dir" "skills"
  _claude_link_shared_asset "$profile_dir" "commands"
  CLAUDE_CONFIG_DIR="$profile_dir" exec "$(_claude_launch_bin)" "$@"
}

# Optional hook: how to run claude HEADLESS-with-write for `clikae burn`'s
# convenience form (--prompt-file / --prompt). Prints the engine argv (after the
# binary), one item per NUL, that runs <prompt> non-interactively with write
# permission in each <add-dir>. NUL-separation (not newline) is what lets a
# multi-line prompt survive as ONE argv item — a newline framing would shatter a
# prompt that itself contains newlines (independent-audit catch, 2026-06-13). This
# is the principled home for the headless flags a caller would otherwise
# hand-assemble (the 2026-06-06 tugtile burn-writeup friction #1).
adapter_burn_flags() {
  local prompt="$1"; shift
  # 🔴 acceptEdits, not --dangerously-skip-permissions. burn's contract is
  # "write to --add-dir", and the two grants differ in blast radius, not in
  # capability. Measured 2026-08-16, same task both ways:
  #
  #   inside  --add-dir   acceptEdits ✅ writes    skip-permissions ✅ writes
  #   OUTSIDE --add-dir   acceptEdits ✅ blocked   skip-permissions 🔴 writes
  #
  # So the old recipe handed an unattended run the whole disk while the docs
  # said "this directory". codex's has always been scoped (-s workspace-write);
  # the same documented promise was bounded on one engine and not the other.
  #
  # Honest cost: a task that reaches OUTSIDE its roots now fails where it used to
  # succeed. That is the boundary doing its job — and burn judges by artifact, so
  # it reports "no artifact" rather than a silent wrong success. Real burns are
  # unaffected: the same bash-and-write task finished in 20s against 15s.
  #
  # --permission (#60) picks the mode within that same boundary: acceptEdits
  # approves file edits but still stops on shell commands print mode can't
  # answer; auto lets Claude's classifier approve those too. Neither bypasses
  # the --add-dir boundary above — that is still only --dangerously-skip-permissions.
  # burn_permission is a cmd_burn local, inherited here via bash dynamic
  # scoping through _burn_compose; direct callers of this hook keep the
  # historical acceptEdits default.
  printf -- '-p\0%s\0--permission-mode\0%s\0' "$prompt" "${burn_permission:-acceptEdits}"
  # #237: burn's --model / --effort, in claude's own words. Same dynamic-scope
  # convention as burn_permission; a direct caller of this hook sets neither.
  [ -z "${burn_model_flag:-}" ] || printf -- '--model\0%s\0' "$burn_model_flag"
  [ -z "${burn_effort_flag:-}" ] || printf -- '--effort\0%s\0' "$burn_effort_flag"
  local d; for d in "$@"; do printf -- '--add-dir\0%s\0' "$d"; done
}

# --- #237: the model and effort a burn runs with ---------------------------
# Contract: lib/core/burn_knobs.sh. Everything below is from `claude --help`
# (claude 2.1.326: `--model <model>`, `--effort <level>` with the five levels
# listed) and Claude Code's settings reference:
#   · model:  --model, then ANTHROPIC_MODEL, then the settings file's `model`.
#   · effort: CLAUDE_CODE_EFFORT_LEVEL, then --effort, then the settings file.
#     In the settings file a model's own level under `modelSettings` beats the
#     top-level `effortLevel`, and in the USER settings file — which is what a
#     tank's settings.json is — the top-level key applies only to older models;
#     newer ones ignore it and start at their own default.
_CLAUDE_EFFORT_LEVELS="low medium high xhigh max"

adapter_burn_knobs_check() {
  local model="$1" effort="$2" env_effort="${CLAUDE_CODE_EFFORT_LEVEL:-}"
  : "$model"   # any model name is the engine's to accept or reject
  [ -n "$effort" ] || return 0
  if [[ " $_CLAUDE_EFFORT_LEVELS " != *" $effort "* ]]; then
    printf 'claude cannot honour --effort %s: its --effort accepts %s.\n' \
      "$effort" "${_CLAUDE_EFFORT_LEVELS// /, }"
    return 1
  fi
  # The variable outranks the flag, and a burn hands the engine the caller's
  # environment — so a different value there would quietly win.
  if [ -n "$env_effort" ] && [ "$env_effort" != "$effort" ]; then
    printf 'claude cannot honour --effort %s: CLAUDE_CODE_EFFORT_LEVEL=%s is set in this environment and Claude Code ranks it above --effort. Unset it, or drop --effort.\n' \
      "$effort" "$env_effort"
    return 1
  fi
  return 0
}

# The options of `claude --help` (claude 2.1.326), each written as the help
# writes it. What follows the names says what the option does with the
# argument after it — which is what decides whether a later `--model` is an
# option at all:
#   (nothing)  a flag: takes no value
#   <x>        a value: the next argument is its value whatever it looks like,
#              `--` and `--model` included
#   <x...>     variadic: a value, and then every argument up to the next one
#              that starts with `-`
#   [x]        optional: the next argument is its value unless it starts with
#              `-` (then the option has no value and that argument is read on
#              its own — `--` after it is the terminator)
# tests/bats/burn-knobs-argv.bats reads the installed `claude --help` and is
# red when it lists an option that is missing here, or with another kind.
_CLAUDE_HELP_OPTIONS='
--add-dir <directories...>
--agent <agent>
--agents <json-or-file>
--allow-account-switch
--allow-dangerously-skip-permissions
--allowedTools, --allowed-tools <tools...>
--append-system-prompt <prompt>
--autocompact <auto|tokens>
--ax-screen-reader
--bg, --background
--bare
--betas <betas...>
--brief
--chrome
--cloud [description|session_id|url]
-c, --continue
--dangerously-skip-permissions
-d, --debug [filter]
--debug-file <path>
--desktop
--disable-slash-commands
--disallowedTools, --disallowed-tools <tools...>
--effort <level>
--environment <environment_id>
--exclude-dynamic-system-prompt-sections
--fallback-model <model>
--file <specs...>
--fork-session
--forward-subagent-text
--from-pr [value]
-h, --help
--ide
--include-hook-events
--include-partial-messages
--input-format <format>
--json-schema <schema>
--max-budget-usd <amount>
--mcp-config <configs...>
--model <model>
-n, --name <name>
--no-chrome
--no-session-persistence
--output-format <format>
--permission-mode <mode>
--permission-prompts <target>
--plugin-dir <path>
--plugin-url <url>
-p, --print
--prompt-suggestions [value]
--remote-control [name]
--remote-control-session-name-prefix <prefix>
--replay-user-messages
--restricted
-r, --resume [value]
--safe-mode
--session-id <uuid>
--setting-sources <sources>
--settings <file-or-json>
--strict-mcp-config
--system-prompt <prompt>
--system-prompt-snapshot <on|off>
--teleport [session]
--tmux
--tools <tools...>
--verbose
-v, --version
-w, --worktree [name]
'
# The options claude 2.1.326 accepts and its help does not list (`claude
# --max-turns 1 --bogus` complains about --bogus only). They are declared in
# the program next to the listed ones, in the same notation; the same test
# file reads those declarations out of the installed claude and is red when
# one is missing here.
_CLAUDE_UNLISTED_OPTIONS='
-d2e, --debug-to-stderr
--advisor <model>
--agent-color <color>
--agent-id <id>
--agent-name <name>
--agent-type <type>
--agents-view-if-allowed
--allow-other-models
--append-subagent-system-prompt <prompt>
--append-subagent-system-prompt-file <file>
--append-system-prompt-file <file>
--attach-serve <session_id>
--await-claim
--await-initialize
--channels <servers...>
--client-data-url <url>
--correlation-id <id>
--dangerously-load-development-channels <servers...>
--deep-link-cwd-b64 <b64>
--deep-link-last-fetch <ms>
--deep-link-origin
--deep-link-repo <slug>
--enable-auth-status
--enable-auto-mode
--fast-mode <on|off>
--forward-home-settings <true|false>
--host-auth-is-org-sign-in
--include-unsupported-models
--inherit-permission-mode <mode>
--init
--init-only
--lead-verify-key <time.key>
--maintenance
--managed-settings <json>
--managed-settings-in-initialize
--max-thinking-tokens <tokens>
--max-turns <turns>
--messaging-socket-path <path>
--on-branch <branch>
--parent-session-id <id>
--permission-prompt-tool <tool>
--plan-mode-instructions <instructions>
--plan-mode-required
--plugin-dir-no-mcp <path>
--pool <pool_id>
--prefill <text>
--prefill-b64 <b64>
--proactivity <level>
--project-config-root <dir>
--rc [name]
--ref <ref>
--remote [description|session_id|url]
--reply-on-resume
--resume-drops-turn <message id>
--resume-session-at <message id>
--rewind-files <user-message-id>
--runner-declares <names>
--sdk-url <url>
--session-began-as-copy <value>
--session-mirror
--system-prompt-file <file>
--task-budget <tokens>
--team-name <name>
--teammate-mode <mode>
--thinking <mode>
--thinking-display <display>
--watch-artifact <artifact>
--watch-artifact-no-autoreact <artifact>
--workload <tag>
'
# The first plain argument that is not an option's value, when it is one of
# these, is a subcommand: claude reads no option of its own after it. The
# first line is what `claude --help` lists, the second the ones it does not.
_CLAUDE_COMMANDS=" accept-program agents attach auth auto-mode doctor gateway import install logs mcp plugin plugins purge respawn rm setup-token stop kill ultrareview update upgrade \
edit-hook import-conversations project rc remote-control rollback sandbox workspace-trust worktree-hook "
# ASCII control characters, by list: a named class is the C library's and the
# locale's to define (see lib/adapters/codex.sh).
_CLAUDE_CNTRL=$'[\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037\177]'

# The two lists above, by kind — every name, short ones included, between
# spaces. A variadic option is in _CLAUDE_OPTS_VALUE too. Filled on first use.
_CLAUDE_OPTS_FLAG="" _CLAUDE_OPTS_VALUE="" _CLAUDE_OPTS_OPTIONAL="" _CLAUDE_OPTS_VARIADIC=""

_claude_opts_load() {
  [ -z "$_CLAUDE_OPTS_FLAG" ] || return 0
  local line names n kind f=" " v=" " o=" " r=" " IFS=$' \t\n'
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in
      *' <'*'...>') kind=r ;;
      *' <'*)       kind=v ;;
      *' ['*)       kind=o ;;
      *)            kind=f ;;
    esac
    names="${line%% [<[]*}"
    for n in ${names//,/}; do
      case "$kind" in
        f) f="$f$n " ;;
        v) v="$v$n " ;;
        r) v="$v$n "; r="$r$n " ;;
        o) o="$o$n " ;;
      esac
    done
  done <<EOF
$_CLAUDE_HELP_OPTIONS
$_CLAUDE_UNLISTED_OPTIONS
EOF
  _CLAUDE_OPTS_FLAG="$f"; _CLAUDE_OPTS_VALUE="$v"; _CLAUDE_OPTS_OPTIONAL="$o"; _CLAUDE_OPTS_VARIADIC="$r"
}

# _claude_opt_kind <word> -> _claude_kind: flag | value | variadic | optional,
# or empty when <word> is not the name of an option claude has.
_claude_opt_kind() {
  _claude_kind=""
  case "$1" in ''|*' '*) return 0 ;; esac
  _claude_opts_load
  if   [[ "$_CLAUDE_OPTS_FLAG" == *" $1 "* ]];     then _claude_kind=flag
  elif [[ "$_CLAUDE_OPTS_VARIADIC" == *" $1 "* ]]; then _claude_kind=variadic
  elif [[ "$_CLAUDE_OPTS_VALUE" == *" $1 "* ]];    then _claude_kind=value
  elif [[ "$_CLAUDE_OPTS_OPTIONAL" == *" $1 "* ]]; then _claude_kind=optional
  fi
  return 0
}

# _claude_knob_value <model|effort> <value> <separate:0|1> -> _claude_value:
# `=<value>` when that is certainly what claude gets, else `?`. A separate
# value that starts with `-` is taken by claude as the value; it is reported
# as "cannot tell" because it is far more likely a slip than a name. An effort
# is one of the levels the help lists, or it is not known what runs.
_claude_knob_value() {
  local LC_ALL=C v="$2"
  _claude_value="?"
  case "$v" in ''|*$_CLAUDE_CNTRL*) return 0 ;; esac
  if [ "$3" -eq 1 ]; then case "$v" in -*) return 0 ;; esac; fi
  if [ "$1" = effort ]; then
    case "$v" in low|medium|high|xhigh|max) ;; *) return 0 ;; esac
  fi
  _claude_value="=$v"
}

# _claude_read_argv <guesses> <argv...> — one reading of the argv, by the
# rules claude's own option parser applies (#240, #242), in its order:
#   · `--`, read where an option could stand, ends the options. Where an
#     option takes its value it is the value: `--system-prompt -- --model x`
#     names a model, `--debug -- --model x` does not
#   · a variadic option takes every argument up to the next that starts
#     with `-`
#   · an argument that is an option's name is that option, and takes the next
#     argument by its kind (see the lists above)
#   · a cluster of short options is read letter by letter: a letter that
#     takes a value takes the rest of the cluster, one that takes none leaves
#     the rest to be read as `-<rest>`
#   · `--name=value` is one argument
#   · the first plain argument that no option took, when it names a
#     subcommand, ends claude's own options. What follows is the subcommand's;
#     a `--model` / `--effort` there is "cannot tell"
# The model and the effort have a long form only, `--model <model>` and
# `--effort <level>`, each also written with `=`: there is no `-m`, and an
# abbreviation is refused (`claude --vers`: "unknown option"). A knob given
# twice with two different values is "cannot tell".
#
# An option that is in neither list cannot be placed: claude 2.1.326 refuses
# it, a later claude may have it, as a flag or with a value. <guesses> says
# what to take each such option for, one letter per option in the order met:
# F a flag, R a value, V variadic (an optional value reads as F or as R, by
# what follows). When the letters run out the reading stops and
# _claude_fork says how many guesses the option it stopped at has (3; 2 for a
# letter in a cluster with more after it — the rest is its value or is not).
# Result in _claude_m / _claude_e: empty, `?` or `=<value>`.
_claude_read_argv() {
  local guesses="$1" a v knob used=0 variadic=0 operand=0
  shift
  _claude_m=""; _claude_e=""; _claude_fork=0
  while [ "$#" -gt 0 ]; do
    a="$1"; shift
    [ "$a" != "--" ] || break
    case "$a" in
      -?*) ;;
      *)
        # A plain argument (a lone `-` included): a variadic option's value,
        # a subcommand, or the prompt.
        [ "$variadic" -eq 0 ] || continue
        if [ "$operand" -eq 0 ] && [[ "$a" != *' '* ]] && [[ "$_CLAUDE_COMMANDS" == *" $a "* ]]; then
          for a in "$@"; do
            case "$a" in
              --model|--model=*)   _claude_m="?" ;;
              --effort|--effort=*) _claude_e="?" ;;
            esac
          done
          return 0
        fi
        operand=1
        continue ;;
    esac
    variadic=0
    knob=""
    _claude_opt_kind "$a"
    case "$_claude_kind" in
      flag) ;;
      value|variadic)
        case "$a" in --model|--effort) knob="${a#--}"; v="?" ;; esac
        if [ "$#" -ge 1 ]; then
          if [ -n "$knob" ]; then _claude_knob_value "$knob" "$1" 1; v="$_claude_value"; fi
          shift
        fi
        [ "$_claude_kind" != variadic ] || variadic=1 ;;
      optional)
        if [ "$#" -ge 1 ]; then case "$1" in -?*) ;; *) shift ;; esac; fi ;;
      *)
        case "$a" in
          --model=*|--effort=*)
            knob="${a%%=*}"; knob="${knob#--}"
            _claude_knob_value "$knob" "${a#*=}" 0; v="$_claude_value" ;;
          --*=*) ;;               # one argument, whichever option it is
          --*|-?)
            case "${guesses:$used:1}" in
              '') _claude_fork=3; return 0 ;;
              R)  [ "$#" -lt 1 ] || shift ;;
              V)  variadic=1 ;;
            esac
            used=$((used + 1)) ;;
          *)
            # A cluster: its first letter decides.
            _claude_opt_kind "-${a:1:1}"
            case "$_claude_kind" in
              flag) set -- "-${a:2}" "$@" ;;
              '')
                case "${guesses:$used:1}" in
                  '') _claude_fork=2; return 0 ;;
                  F)  set -- "-${a:2}" "$@" ;;
                esac
                used=$((used + 1)) ;;
            esac ;;
        esac ;;
    esac
    case "$knob" in
      model)  case "$_claude_m" in ''|"$v") _claude_m="$v" ;; *) _claude_m="?" ;; esac ;;
      effort) case "$_claude_e" in ''|"$v") _claude_e="$v" ;; *) _claude_e="?" ;; esac ;;
    esac
  done
  return 0
}

# What the argv names. With every option known there is one reading
# (_claude_read_argv), and its answer is certain. With an option claude's
# lists do not have, the argv is read once per way that option could be
# taken, and a knob is reported only as far as every reading agrees:
#   · the same value in all of them: that value
#   · no model in any of them: none — text that every reading leaves after
#     the terminator, or as some option's value, names nothing
#   · anything else: "cannot tell". The declared value is not reported in its
#     place: one of the readings is of a model that would outrank it
# With more than four such options the readings are not all made: any
# argument that looks like the knob at all is "cannot tell".
# Out comes `model=<v>` / `effort=<v>`, or `model?` / `effort?` for one that
# is set but cannot be read with certainty. `effort-outranked` stands for an
# effort the argv sets while CLAUDE_CODE_EFFORT_LEVEL is set: the variable is
# what runs here, but the argument is still in the argv. Not read: a model or
# effort inside `--settings <file-or-json>`. The argv itself is never touched.
adapter_burn_knobs_from_args() {
  local LC_ALL=C a m="" e="" g todo="." seen=0 readings=0
  _claude_opts_load
  while [ -n "$todo" ]; do
    g="${todo%% *}"
    if [ "$g" = "$todo" ]; then todo=""; else todo="${todo#* }"; fi
    readings=$((readings + 1))
    if [ "$readings" -gt 121 ]; then
      m=""; e=""
      for a in "$@"; do
        case "$a" in *-model*) m="?" ;; esac
        case "$a" in *-effort*) e="?" ;; esac
      done
      break
    fi
    _claude_read_argv "${g#.}" "$@"
    case "$_claude_fork" in
      3) todo="${g}F ${g}R ${g}V${todo:+ $todo}"; continue ;;
      2) todo="${g}F ${g}R${todo:+ $todo}"; continue ;;
    esac
    if [ "$seen" -eq 0 ]; then
      m="$_claude_m"; e="$_claude_e"; seen=1
    else
      [ "$m" = "$_claude_m" ] || m="?"
      [ "$e" = "$_claude_e" ] || e="?"
    fi
  done
  case "$m" in '') ;; '?') printf 'model?\n' ;; *) printf 'model=%s\n' "${m#=}" ;; esac
  case "$e" in
    '') ;;
    # With the variable set, an --effort in the argv is not what runs.
    *) if [ -n "${CLAUDE_CODE_EFFORT_LEVEL:-}" ]; then printf 'effort-outranked\n'
       elif [ "$e" = '?' ]; then printf 'effort?\n'
       else printf 'effort=%s\n' "${e#=}"; fi ;;
  esac
  return 0
}

# _claude_settings_leaf <leaves> <path> -> the value at <path> in
# json_string_leaves output (the last one, as a JSON parser would keep).
_claude_settings_leaf() {
  printf '%s\n' "$1" | awk -F'\t' -v k="$2" '$1 == k { v = $2; hit = 1 } END { if (hit) print v }'
}

adapter_burn_knobs_declared() {
  local dir="$1" model="$2" leaves="" v="" top="" us=$'\037'
  leaves="$(json_string_leaves "$dir/settings.json")"
  if [ -z "$model" ]; then
    if [ -n "${ANTHROPIC_MODEL:-}" ]; then
      model="$ANTHROPIC_MODEL"
      printf 'model\tenv\t%s\n' "$model"
    else
      model="$(_claude_settings_leaf "$leaves" model)"
      [ -z "$model" ] || printf 'model\tprofile\t%s\n' "$model"
    fi
  fi
  case "${CLAUDE_CODE_EFFORT_LEVEL:-}" in
    '') ;;
    auto|unset)
      printf 'note\t%s\n' "CLAUDE_CODE_EFFORT_LEVEL=$CLAUDE_CODE_EFFORT_LEVEL tells Claude Code to send no effort level; the model's default decides."
      return 0 ;;
    *) printf 'effort\tenv\t%s\n' "$CLAUDE_CODE_EFFORT_LEVEL"; return 0 ;;
  esac
  if [ -n "$model" ]; then
    # Entries are keyed by the model's full name; `[1m]` selects a context
    # window, not another model. An alias (`opus`) is the engine's to resolve,
    # so it never matches here — which reads as undeclared, on purpose.
    v="$(_claude_settings_leaf "$leaves" "modelSettings${us}${model%\[1m\]}${us}effortLevel")"
    if [ -n "$v" ]; then printf 'effort\tprofile\t%s\n' "$v"; return 0; fi
  fi
  top="$(_claude_settings_leaf "$leaves" effortLevel)"
  [ -z "$top" ] || printf 'note\t%s\n' "settings.json's top-level effortLevel is set to '$top', but in a tank's own settings Claude Code applies that key only to older models, and clikae cannot tell which model '${model:-the default}' resolves to. A per-model level is read from modelSettings under the model's full name. To pin the effort, pass --effort."
  return 0
}

# Optional hook: the per-run flags that make `--ephemeral` actually incognito.
# <headless> is 1 when the caller is running a print-mode job, 0 for interactive.
#
# Why flags and not surgery: clikae's ephemeral used to isolate ONE channel, the
# long-term memory, while the session still saw the user's personal skills, the
# fleet's MCP servers, and wrote its transcript into the tank. The tempting fix —
# temporarily repointing the tank's skills symlink — is the `memory isolate`
# mistake again: it mutates a tank that another session may be live on. These are
# per-RUN flags, so a concurrent session on the same tank is untouched.
#
# 🔴 NOT --bare, however much it looks like the answer. It also disables keychain
# reads and restricts auth to ANTHROPIC_API_KEY, so it cannot log in on a
# subscription tank at all — the one flag named for this job is the one that
# breaks it.
adapter_ephemeral_flags() {
  local headless="${1:-0}"
  # "Disable all skills" (its own help text) — the user's hand-authored skills
  # and slash commands are exactly the beliefs a cold reader must not inherit.
  printf -- '--disable-slash-commands\0'
  # Only MCP servers named by --mcp-config, and we name none — so the fleet's
  # shared connectors (fleet_mcp_prelaunch merges them at every launch) are out.
  # That withdraws capability as well as context: an incognito reviewer should
  # not be able to reach the user's sites.
  printf -- '--strict-mcp-config\0'
  # Sessions are not written to disk and cannot be resumed. Claude Code only
  # honours this with --print, so an interactive ephemeral run still leaves a
  # transcript in the tank. That limit is stated to the user rather than papered
  # over: incognito means "it does not know you", not "it never happened".
  [ "$headless" = "1" ] && printf -- '--no-session-persistence\0'
  return 0
}

# Optional hook: start a fresh session under this profile, seeded with an initial
# prompt. Used by `clikae handoff --to` to hand a brief to the next tank. Claude
# Code takes an initial prompt as a positional argument.
adapter_start_with_prompt() {
  local profile_dir="$1" prompt="$2"; shift 2
  CLAUDE_CONFIG_DIR="$profile_dir" exec "$(_claude_launch_bin)" "$prompt" "$@"
}

# Optional hook: the CLI flags to RESUME a specific session by id, one per line
# (each line becomes a separate argv item). The home board's "continue" headline
# uses this to reopen this directory's most recent session — effectively
# `clikae claude <tank> -- --resume <sid>`. Defining this hook is what marks an
# engine as resume-capable on the board, so the "⏎ resume" affordance only shows up
# when the session can really be resumed.
adapter_resume_args() {
  local sid="$1"
  [ -n "$sid" ] || return 1
  printf -- '--resume\n%s\n' "$sid"
}

# Optional hook: given the engine argv clikae is about to run (the SAME argv
# adapter_resume_args above builds, or one a human typed by hand), print the
# session id it names — the inverse of adapter_resume_args — and return 0.
#
# 🔴 Returns 0 (printing NOTHING) for every OTHER shape that already carries
# resume/continue semantics with no id to read back: a bare `--resume` /
# `-r` (the resume picker — no id known yet), `-c` / `--continue` (resumes
# whichever session claude itself judges most recent — clikae cannot know
# which), or `--fork-session` used alongside one of the above. Only a
# GENUINELY fresh launch — none of this — returns 1.
#
# Why the tri-state matters: switch.sh's identity block only calls
# adapter_new_session_args (which appends `--session-id <uuid>`) when this
# returns 1. claude's own rule is "`--session-id` can only be used with
# `--continue` or `--resume` if `--fork-session` is also specified" (verified
# live, claude 2.1.267) — so appending it unconditionally, as the previous
# round did, made every one of `-- --continue` / `-- -c` / `-- -r <sid>` /
# `-- --resume` refuse to start at all (R2-P1-2). A caller that only checked
# "is _launch_sid empty" could not tell "fresh launch" apart from "resume
# shape, id not spelled out here" — both printed nothing — so the hook itself
# has to say which case it is, via its exit status, not just its output.
#
# Recognises every argv shape claude actually accepts (`--help`, 2.1.267):
# `--resume [sid]` / `-r [sid]` / `--resume=<sid>`, `-c` / `--continue`,
# `--fork-session`, and the user's OWN `--session-id <uuid>` / `--session-id=
# <uuid>` (so a hand-typed `-- --session-id <uuid>` is recognised as already
# having identity and is never handed a SECOND one).
adapter_sid_from_args() {
  local prev="" a hit=0 sid=""
  for a in "$@"; do
    if [ "$prev" = "--resume" ] || [ "$prev" = "-r" ] || [ "$prev" = "--session-id" ]; then
      case "$a" in
        -*) : ;;                            # next token is itself a flag: no value given
        *)  sid="$a"; hit=1; prev="$a"; continue ;;
      esac
    fi
    case "$a" in
      --resume=*)     sid="${a#--resume=}"; hit=1 ;;
      --session-id=*) sid="${a#--session-id=}"; hit=1 ;;
      --resume|-r|--session-id|-c|--continue|--fork-session) hit=1 ;;
    esac
    prev="$a"
  done
  [ "$hit" -eq 1 ] || return 1
  printf '%s' "$sid"
  return 0
}

# Optional hook: the cwd claude's OWN argv carries — see codex.sh's twin for
# why `clikae burn`'s raw '-- <cmd...>' mode needs this (#74 round-3 P1-1).
# claude has no cwd-override flag at all (`claude --help`, 2.1.267): it always
# runs in the process's actual OS cwd, which for a raw burn IS $PWD already —
# defined (not left absent) so the "does this engine have such a flag" answer
# is explicit rather than implied by a missing function.
adapter_cwd_from_args() {
  return 1
}

# Optional hook: the CLI flags to START A FRESH SESSION with a caller-chosen id,
# one per line (same one-line-per-argv-item contract as adapter_resume_args).
# Claude Code accepts a v4 UUID up front (`claude --help`: "--session-id <uuid>
# Use a specific session ID for the session"), so — unlike a resume, which only
# knows its id because it is reopening a PAST conversation — clikae can hand a
# brand-new conversation an id before the engine ever runs. Defining this hook
# is what lets switch.sh give a bare "start fresh" launch exact identity too,
# instead of the tank-scoped guess the board falls back to when no id was ever
# recorded (see _home_live_rows, lib/commands/home.sh). codex/antigravity leave
# this hook undefined — they expose no equivalent flag today — and a launch on
# either still degrades to that same honest guess (DESIGN-tmux.md Rule 2).
adapter_new_session_args() {
  local uuid="$1"
  [ -n "$uuid" ] || return 1
  printf -- '--session-id\n%s\n' "$uuid"
}

# Optional hook: the canonical session id for a transcript PATH — the single
# derivation BOTH `clikae burn`'s sidecar writer and `clikae resume`'s picker
# must agree on, or a burn session can be written under one id and looked up
# under another and never actually get hidden (#74 round-1 P1-1 — codex's two
# derivations disagreed this way; claude's never has, since its transcript
# filename already IS the sid, but the hook exists here too so a caller never
# has to special-case which engine keeps that invariant for free).
adapter_sid_canonical() {
  local f="$1" sid
  sid="${f##*/}"
  printf '%s' "${sid%.jsonl}"
}

# Optional hook: a one-line RECAP of a session — "where you left off + next step".
# Claude Code writes these into the transcript as
#   {"type":"system","subtype":"away_summary","content":"…"}
# (the "※ recap:" line it shows at the bottom of a session). We take the LAST one
# (most recent), flatten newlines, and drop its "(disable recaps in /config)"
# hint. Empty if the session has none. Used by the home board's continue list to
# show what a session was actually doing — far richer than a title. grep/sed only.
adapter_session_recap() {
  local dir="$1" sid="$2" f
  [ -n "$sid" ] || return 0
  f="$dir/projects/$(_claude_project_slug "$PWD")/$sid.jsonl"
  [ -f "$f" ] || return 0
  if declare -F reading_cache_run >/dev/null; then
    reading_cache_run claude-recap "$f" _claude_recap_uncached "$f"
  else
    _claude_recap_uncached "$f"
  fi
}

_claude_recap_uncached() {
  local f="$1"
  transcript_tail "$f" | grep '"subtype":"away_summary"' | tail -n 1 \
    | grep -oE '"content":"([^"\\]|\\.)*"' | head -n 1 \
    | sed -E 's/^"content":"//; s/"$//' \
    | sed -E 's/\\n/ /g; s/\\t/ /g; s/\\"/"/g' \
    | sed -E 's/ ?\(disable recaps in \/config\) ?//' \
    | sed -E 's/  +/ /g; s/^ //; s/ $//'
  return 0
}

# --- session carry-over for `clikae relay` ----------------------------------
#
# Claude Code stores each conversation as a JSONL transcript at
#   <CLAUDE_CONFIG_DIR>/projects/<slug>/<session-id>.jsonl
# where <slug> is the absolute working directory with every non-alphanumeric
# character replaced by "-" (so /Users/me/dev → -Users-me-dev). `claude --resume
# <session-id>` resumes a transcript by id within the current directory.
#
# So to hand the *current directory's* live conversation from one profile to
# another (e.g. when the first profile hit its usage limit), we copy that
# directory's most recent transcript into the target profile's matching project
# dir, then resume it under the target profile — new turns burn the target's
# quota. The source profile is never touched.
#
# Returns non-zero (without exec'ing) if there's no transcript to carry, so the
# caller can fall back to starting a fresh session.
_claude_project_slug() {
  # Claude Code keys a project by its RESOLVED path, so a directory reached through
  # a symlink (macOS: /var -> /private/var) must slug the same way, or clikae reads
  # and links a project directory the engine never opens (#194).
  local p="$1" real
  if [ -d "$p" ] && real="$(cd "$p" 2>/dev/null && pwd -P)"; then p="$real"; fi
  # Mirror Claude Code's own slugify: [^A-Za-z0-9] -> '-'.
  printf '%s' "$p" | LC_ALL=C sed 's/[^A-Za-z0-9]/-/g'
}

# Optional hook: where Claude Code keeps THIS directory's long-term memory, for
# `clikae <engine> <tank> --ephemeral`. Same projects/<slug> layout as transcripts
# (slug = $PWD slugified); memory lives in a `memory/` subdir. Defining this hook
# is what marks an engine as ephemeral-capable.
adapter_memory_dir() {
  local dir="$1"
  printf '%s\n' "$dir/projects/$(_claude_project_slug "$PWD")/memory"
}

# Optional hook (#33): the transcript SHAPE belongs to the adapter, not to
# handoff.sh. Prints one line per TEXT BLOCK of <role> ("user"/"assistant")
# — an assistant message with two text parts becomes two lines, not one
# (round-1 review P3-1: docs/adding-an-adapter.md used to say "one line per
# message" for every engine; codex/grok really are one-line-per-message, this
# one isn't, and the doc now says so) — text only, unescaped, newest last —
# used by `clikae handoff`'s digest (lib/core/handoff.sh, _handoff_extract).
# This is the SAME grep pipeline handoff.sh ran inline before #33, moved here
# verbatim — proven byte-identical before/after against a FROZEN pre-#33
# golden fixture (tests/fixtures/handoff-claude-golden.txt,
# tests/bats/handoff.bats's "byte-identical" test), so this shape can't
# change without breaking that receipt — the DOC was fixed to match this
# code, not the other way round. It is also the shape
# _handoff_default_extract (handoff.sh) falls back to for any adapter that
# doesn't define this hook, so third-party adapters keep working.
adapter_handoff_extract() {
  local t="$1" role="$2"
  case "$role" in
    user)
      # `"role":"user","content":"` anchors on role immediately followed by a
      # *string* content — a person's typed turn. Tool results carry an array
      # content (`"content":[`) and a "toolUseResult" field; system/slash
      # wrappers are tagged (<command-name>, <local-command-caveat>) or
      # flagged "isMeta"; sub-agent turns are "isSidechain" — all dropped so
      # this shows real prompts, not file dumps / command output / sub-agent
      # chatter that also lives under role:user. Still best-effort (it
      # truncates a prompt at a literal `"}`).
      # 🔴 `|| true` (round-1 review P3-3, extended to this branch too — see
      # its comment on the assistant case below for why): a transcript with
      # no matching lines makes the LAST stage of this pipe (the trailing
      # `grep -av`) exit 1 on truly empty input, which aborts the caller
      # under `set -eo pipefail` — verified by doing (empty transcript, this
      # branch, no `|| true`: the shell dies mid-command, nothing after it
      # runs). codex/grok's hooks already guard the equivalent tail this way.
      grep -a '"role":"user","content":"' "$t" 2>/dev/null \
        | grep -av '"toolUseResult"' \
        | grep -av '"isMeta":true' \
        | grep -av '"isSidechain":true' \
        | sed 's/.*"role":"user","content":"//; s/"}.*//' \
        | sed 's/\\n/ /g; s/\\t/ /g; s/\\"/"/g; s/\\\\/\\/g' \
        | grep -av '^[[:space:]]*<command-' \
        | grep -av '^[[:space:]]*<local-command' \
        | grep -av '^[[:space:]]*$' || true
      ;;
    assistant)
      # 🔴 `|| true` (round-1 review P3-3): same reason as the user branch
      # above — the trailing `grep -av` is the last stage of this pipe, and
      # exits 1 on a transcript with no assistant text at all, which aborts
      # the caller under `set -eo pipefail` with nothing to show for it.
      # codex.sh / grok.sh's twin of this function already end this way.
      grep -a '"role":"assistant"' "$t" 2>/dev/null \
        | grep -aoE '"text":"([^"\\]|\\.)*"' \
        | sed 's/^"text":"//; s/"$//' \
        | sed 's/\\n/ /g; s/\\t/ /g; s/\\"/"/g; s/\\\\/\\/g' \
        | grep -av '^[[:space:]]*$' || true
      ;;
  esac
}

# Optional hook: print the path to the *current directory's* most recent
# transcript under the given config dir, or return non-zero if there is none.
# Used by `clikae relay` (to carry/resume a session) and `clikae handoff` (to
# summarise a session into a portable brief). Keeping the lookup here means the
# slug rule lives in exactly one place.
adapter_transcript_path() {
  local dir="$1"
  local proj
  proj="$dir/projects/$(_claude_project_slug "$PWD")"
  [ -d "$proj" ] || return 1
  local latest
  latest="$(ls -t "$proj"/*.jsonl 2>/dev/null | head -n 1 || true)"
  [ -n "$latest" ] || return 1
  printf '%s\n' "$latest"
}

# Build a relay-preview row for one transcript FILE:
#   <session-id> \037 <last-active> \037 <approx-msgs> \037 <title>
# The title is the opening user message, left untruncated so multibyte (CJK)
# titles never get sliced mid-character (a 200-byte guard caps a runaway line).
# One place owns this format so the single-session and list views can't drift.
_claude_meta_for_file() {
  local f="$1"
  [ -f "$f" ] || return 1
  local sid mtime nmsgs title
  sid="${f##*/}"; sid="${sid%.jsonl}"
  # GNU stat FIRST (Linux `stat -f` = --file-system, prints garbage instead of
  # failing, so it must not lead); BSD/macOS stat rejects `-c` and falls through.
  mtime="$(stat -c '%y' "$f" 2>/dev/null | cut -d. -f1 \
        || stat -f '%Sm' -t '%Y-%m-%d %H:%M' "$f" 2>/dev/null \
        || true)"
  [ -n "$mtime" ] || mtime="?"
  # Approximate turn count: lines carrying a role marker. Cheap and good enough
  # for a preview; never let a no-match abort under the caller's pipefail.
  # LC_ALL=C: byte-wise matching on a pure-ASCII pattern is several times faster
  # on the multi-MB transcripts this can hit, with identical counts.
  nmsgs="$(LC_ALL=C grep -c '"role"' "$f" 2>/dev/null || true)"
  [ -n "$nmsgs" ] || nmsgs=0
  # Title: a USER-set title outranks Claude's machine-generated one. `/rename`
  # writes  {"type":"custom-title","customTitle":"…"}  — a deliberate rename is
  # the strongest signal there is, and letting a stale ai-title shadow it made a
  # renamed session unrecognizable everywhere it's shown, INCLUDING `clikae
  # clean`'s deletion list (the 2026-07-11 incident: 11 renamed sessions on the
  # maintainer's own machine showed nothing but stale machine titles, which is
  # why a still-live session wasn't recognized before it got checked for
  # deletion). Absent a customTitle, fall back to the ai-generated one — the
  # transcript carries a  {"type":"ai-title","aiTitle":"…"}  line, the same
  # human-readable name Claude shows in its session list (e.g. "Lucky number
  # confirmation"); either is already in the file, so a real title costs
  # nothing: no local model needed. Take the LAST match of whichever field wins
  # (either can be set more than once) — but from BOUNDED slices, never a
  # whole-file regex pass (the documented 100+ MB transcript trap; see
  # profile_store.sh's transcript_head/tail kernel). The newest write lives in
  # the tail slice; a session titled/renamed once early has it in the head
  # slice only. Two honest degradations vs. a whole-file scan, both
  # preview-only: a mid-file-ONLY title falls to the opening-prompt fallback
  # below, and a title set early then changed mid-file (outside both slices)
  # shows the EARLIER value, not the newest.
  title="$(transcript_tail "$f" | LC_ALL=C grep -oE '"customTitle"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' 2>/dev/null \
        | tail -n 1 \
        | sed -E 's/^"customTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  [ -n "$title" ] || title="$(transcript_head "$f" | LC_ALL=C grep -oE '"customTitle"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' 2>/dev/null \
        | tail -n 1 \
        | sed -E 's/^"customTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  [ -n "$title" ] || title="$(transcript_tail "$f" | LC_ALL=C grep -oE '"aiTitle"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' 2>/dev/null \
        | tail -n 1 \
        | sed -E 's/^"aiTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  [ -n "$title" ] || title="$(transcript_head "$f" | LC_ALL=C grep -oE '"aiTitle"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' 2>/dev/null \
        | tail -n 1 \
        | sed -E 's/^"aiTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  # Fallback = the opening user message. The first line with a user role carries
  # the prompt in one of two shapes, depending on the Claude Code version:
  #   "content":"…"                          (current — a plain string)
  #   "content":[{"type":"text","text":"…"}]   (older / tool-augmented — an array)
  # Take the first user line, then try the array's "text" field, falling back to
  # the plain "content" string. (No jq/python — grep+sed only.)
  if [ -z "$title" ]; then
    local _uline
    _uline="$(LC_ALL=C grep -m1 '"role"[[:space:]]*:[[:space:]]*"user"' "$f" 2>/dev/null || true)"
    title="$(printf '%s' "$_uline" \
          | grep -oE '"text"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' | head -n 1 \
          | sed -E 's/^"text"[[:space:]]*:[[:space:]]*"//; s/"$//')"
    [ -n "$title" ] || title="$(printf '%s' "$_uline" \
          | grep -oE '"content"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' | head -n 1 \
          | sed -E 's/^"content"[[:space:]]*:[[:space:]]*"//; s/"$//')"
  fi
  title="$(printf '%s' "$title" \
        | sed -E 's/\\n/ /g; s/\\t/ /g; s/\\"/"/g' \
        | tr '\t\n' '  ' \
        | sed -E 's/  +/ /g; s/^ //; s/ $//')"
  [ -n "$title" ] || title="(no preview)"
  [ "${#title}" -gt 200 ] && title="${title:0:200}…"
  printf '%s\037%s\037%s\037%s\n' "$sid" "$mtime" "$nmsgs" "$title"
}

# Optional hook: describe ONE session for `clikae relay`'s preview card — the
# current directory's newest transcript under <dir>, or a specific one when <sid>
# is given. Returns non-zero if there's no such transcript.
adapter_session_meta() {
  local dir="$1" sid="${2:-}" f
  if [ -n "$sid" ]; then
    f="$dir/projects/$(_claude_project_slug "$PWD")/$sid.jsonl"
  else
    f="$(adapter_transcript_path "$dir" || true)"
  fi
  [ -n "$f" ] || return 1
  _claude_meta_for_file "$f"
}

# Optional hook: list recent sessions for the current dir under <dir>, newest
# first, one preview row each (same columns as adapter_session_meta), capped at
# [limit] (default 10). Powers relay's "pick another session" chooser. Returns
# non-zero when there are none.
adapter_list_sessions() {
  local dir="$1" limit="${2:-10}" proj f any=0 emitted=0
  proj="$dir/projects/$(_claude_project_slug "$PWD")"
  [ -d "$proj" ] || return 1
  # Same question as the board's list — "which conversation do you want?" — so
  # the same answer about subagent transcripts (adapter_transcript_is_resumable).
  # The limit is enforced HERE, inside the loop, not by piping a filtered
  # stream into `head -n "$limit"` afterward: once `head` has its fill and
  # exits, the next write on the other end of that pipe gets SIGPIPE, and a
  # bash builtin (this loop's `printf`, one call down in _claude_meta_for_file)
  # reports that as a literal "printf: write error: Broken pipe" line on
  # stderr instead of dying silently the way an external command would — see
  # tests/bats/adapters/session-meta.bats "list_sessions honours a limit".
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ "$emitted" -lt "$limit" ] || break
    adapter_transcript_is_resumable "$f" || continue
    _claude_meta_for_file "$f" && { any=1; emitted=$((emitted + 1)); }
  done < <(ls -t "$proj"/*.jsonl 2>/dev/null)
  [ "$any" -eq 1 ] || return 1
}

# Optional hook: CHEAP list of this directory's recent sessions under <dir> —
# "<epoch-mtime> \037 <session-id>" per line, newest first, capped at [limit]
# (default 5). No content reads (just the dir listing + mtimes), so the home
# board can rank sessions across many tanks fast, then pull the title/recap for
# only the few it actually shows. GNU stat first (Linux `stat -f` prints garbage
# instead of failing), BSD/macOS falls through.
# Optional hook: a session's title only (no message count / no full meta), as
# cheaply as possible — for the home board's continue list, which reads many
# sessions. Prefers Claude's ai-title; falls back to the opening user prompt.
# Fast path: a LITERAL line match (not a whole-file regex extraction), then
# extract from that single line. Avoids the costly grep -oE / grep -c full scans
# that _claude_meta_for_file does — important on multi-MB transcripts.
adapter_session_title() {
  local dir="$1" sid="$2"
  [ -n "$sid" ] || return 0
  adapter_title_for_file "$dir/projects/$(_claude_project_slug "$PWD")/$sid.jsonl"
}

# Optional hook (#153): interactive / headless / unknown for the board's
# Continue list — see antigravity.sh's twin for the contract (prints the word;
# rc 0 / 1 / 2). `continued` also leaves the list: the same conversation is listed
# under its new id. The signal is the transcript's own "entrypoint" field, never
# its text: "cli" is the interactive TUI, "sdk-cli" is print/SDK mode (every
# `claude -p`, which is what `clikae burn` runs). Measured on a real tank
# (tuna, newest 80 transcripts, 2026-09-27): cli 6, sdk-cli 38, the rest carry
# no entrypoint near the head at all (older builds) — those are `unknown`, and
# the board still lists them, with a shorter title. Any other value is
# `unknown` too: only the two values that were actually measured decide.
#
# Bounded: one builtin read of the first CLIKAE_MODE_HEAD_BYTES (64 KiB) — no
# fork, no whole-file scan — and cached per transcript size+mtime.
adapter_session_mode() {
  local dir="$1" sid="$2" f
  f="$dir/projects/$(_claude_project_slug "$PWD")/$sid.jsonl"
  if [ -z "$sid" ] || [ ! -f "$f" ]; then printf 'unknown'; return 2; fi
  if adapter_session_continued "$f"; then printf 'continued'; return 1; fi
  if declare -F reading_cache_run >/dev/null; then
    reading_cache_run claude-mode "$f" _claude_mode_uncached "$f"
  else
    _claude_mode_uncached "$f"
  fi
}

# Optional hook: has this conversation moved on to another transcript that exists?
# The marker is cached with the file, and the new file is looked up every time: it
# appears later without touching this one, and until it does this is still the only
# place to find the conversation.
adapter_session_continued() {
  local id
  declare -F transcript_continued_in >/dev/null || return 1
  if declare -F reading_cache_run >/dev/null; then
    id="$(reading_cache_run claude-continued "$1" transcript_continued_in "$1")"
  else
    id="$(transcript_continued_in "$1")"
  fi
  [ -n "$id" ] && _transcript_sibling "$1" "$id" >/dev/null
}

_claude_mode_uncached() {
  local LC_ALL=C
  local chunk="" re='"entrypoint": ?"([^"]*)"'
  IFS= read -r -d '' -n "${CLIKAE_MODE_HEAD_BYTES:-65536}" chunk < "$1" 2>/dev/null || true
  if [[ "$chunk" =~ $re ]]; then
    case "${BASH_REMATCH[1]}" in
      cli)     printf 'interactive'; return 0 ;;
      sdk-cli) printf 'headless';    return 1 ;;
    esac
  fi
  # rc 0 on purpose: the head of a transcript that did not say is only ever
  # appended to, and reading_cache_run re-reads it the moment it grows.
  printf 'unknown'; return 0
}

# Optional hook: title straight from a transcript FILE. The resume picker and
# `resume cleanup` list sessions across ALL projects, so deriving the path from
# $PWD (what adapter_session_title above does, correctly, for the board's
# this-directory list) made every out-of-$PWD session show "(no preview)".
# Extraction is bash-native =~ (escape-aware: the old ${line%%\"*} surgery cut a
# title at its first internal \" — an ai-title like `Fix the \"off-by-one\" bug`
# lost everything past `Fix the `). Self-contained: it sources no core lib (the
# adapter unit tests exercise it standalone), so the only fork is one `tail -c`.
adapter_title_for_file() {
  if declare -F reading_cache_run >/dev/null; then
    reading_cache_run claude-title "$1" _claude_title_uncached "$@"
  else
    _claude_title_uncached "$@"
  fi
}

_claude_title_uncached() {
  local f="$1"
  [ -n "$f" ] && [ -f "$f" ] || return 0

  # TAIL-FIRST (bounded): a /rename can land ANYWHERE in the transcript — deep in
  # a long session, far past the head window below. Claude re-emits the
  # custom-title line near the end, so scan the last slice FIRST for the NEWEST
  # customTitle / aiTitle. `tail -c` seeks from the end (cost is the slice, not
  # the file) — the sole fork this otherwise bash-native extractor makes; a small
  # transcript just yields the whole file. Take the LAST match in the slice (=
  # newest). Without this, a head-100-only scan showed the PRE-rename name in
  # `clikae resume`/home/clean for any session renamed after its first 100 lines
  # — the two views silently drifted from the board (2026-07-21 incident: a
  # session renamed "voxel@cvertex" at transcript line 13845 listed as "cvertex").
  # 🔴 ONE grep over the slice, not a bash loop over every line in it. This used
  # to `while read` the whole 512 KiB tail and run two `[[ =~ ]]` per line — in
  # bash 3.2, against lines that can each be megabytes (an inlined tool result).
  # Measured on the maintainer's largest real transcript (370 MB): 262.7 ms for
  # ONE title, and the board asks for several before it can draw. The grep form
  # is exactly what the sibling extractor _claude_meta_for_file (90 lines above,
  # same file, same precedence rules) has always used; this one simply never
  # adopted it. `tail -n 1` keeps the LAST match, which is the semantics the
  # loop had. Every grep guarded: a no-match must not abort under pipefail.
  # ONE pass for BOTH keys. This used to hold the 512 KiB slice in a variable and
  # push the whole thing back through a pipe twice, once per key — bash reads the
  # slice out of a subshell, stores it, then writes half a megabyte out again for
  # each grep. Matching both keys in a single scan leaves only the handful of
  # matched fragments to sort out, and grep -o preserves file order, so "the last
  # customTitle" is still the last line that starts with that key.
  local tail_custom="" tail_ai="" _hits
  _hits="$(tail -c "${CLIKAE_TX_TAIL_BYTES:-524288}" "$f" 2>/dev/null \
    | LC_ALL=C grep -oE '"(customTitle|aiTitle)"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' \
        2>/dev/null || true)"
  tail_custom="$(printf '%s\n' "$_hits" | LC_ALL=C grep '^"customTitle"' 2>/dev/null \
    | tail -n 1 | sed -E 's/^"customTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  tail_ai="$(printf '%s\n' "$_hits" | LC_ALL=C grep '^"aiTitle"' 2>/dev/null \
    | tail -n 1 | sed -E 's/^"aiTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"

  # HEAD window (bounded): an EARLY customTitle, else the latest aiTitle, else the
  # opening user message. A USER-set title (/rename →
  # {"type":"custom-title","customTitle":"…"}) outranks the machine-generated
  # aiTitle — see the twin comment on _claude_meta_for_file above for why
  # (2026-07-11 incident). Scan the full bounded window (no early break) so a
  # rename that lands AFTER an earlier ai-title within these 100 lines still wins.
  # 🔴 grep here too, and this half is a HANG not a slowdown. bash's `[[ =~ ]]`
  # runs the nested-star `(([^"\]|\\.)*)` with an exponential backtracker:
  # measured on a real transcript line of 229,385 bytes, one match attempt did
  # not finish in 30 SECONDS — and neither did the same regex against just the
  # first 4 KB of that line, so trimming the input does not rescue it. The same
  # extraction with grep over the whole 512 KiB tail takes 22 ms.
  #
  # A transcript earns such a line the moment a tool result or a pasted file is
  # inlined into one of its first hundred, and the board asks for a title on
  # every recent session — so this was a board that could simply stop, with no
  # error, on ordinary content. Found because a whole-store differential run sat
  # on one 0.3 MB file for 35 minutes.
  # Same single-pass treatment as the tail. The head window is only 100 LINES, but
  # a line can be 229 KB (see above), so it is not automatically small either.
  local custom_in="" ai_in="" user_msg_in="" _head _uline
  _head="$(head -n 100 "$f" 2>/dev/null || true)"
  _hits="$(printf '%s\n' "$_head" \
    | LC_ALL=C grep -oE '"(customTitle|aiTitle)"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' \
        2>/dev/null || true)"
  custom_in="$(printf '%s\n' "$_hits" | LC_ALL=C grep '^"customTitle"' 2>/dev/null \
    | tail -n 1 | sed -E 's/^"customTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  ai_in="$(printf '%s\n' "$_hits" | LC_ALL=C grep '^"aiTitle"' 2>/dev/null \
    | tail -n 1 | sed -E 's/^"aiTitle"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  # The opening user message: the FIRST user line, then its "text" (the array
  # shape) or, failing that, its "content" (the plain-string shape).
  _uline="$(printf '%s' "$_head" | LC_ALL=C grep -m1 '"role"[[:space:]]*:[[:space:]]*"user"' 2>/dev/null || true)"
  if [ -n "$_uline" ]; then
    user_msg_in="$(printf '%s' "$_uline" \
      | LC_ALL=C grep -oE '"text"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' 2>/dev/null \
      | head -n 1 | sed -E 's/^"text"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
    [ -n "$user_msg_in" ] || user_msg_in="$(printf '%s' "$_uline" \
      | LC_ALL=C grep -oE '"content"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' 2>/dev/null \
      | head -n 1 | sed -E 's/^"content"[[:space:]]*:[[:space:]]*"//; s/"$//' || true)"
  fi

  # Precedence mirrors _claude_meta_for_file (the board's extractor) so the two
  # views can't drift again: newest customTitle (tail → head) outranks aiTitle
  # (tail → head), which outranks the opening user message.
  local stitle="$tail_custom"
  [ -n "$stitle" ] || stitle="$custom_in"
  [ -n "$stitle" ] || stitle="$tail_ai"
  [ -n "$stitle" ] || stitle="$ai_in"
  [ -n "$stitle" ] || stitle="$user_msg_in"
  # 🔴 CAP BEFORE CLEANING. The three `${//}` substitutions below are global and
  # bash runs them in roughly O(n²): on a title taken from a 229 KB user line —
  # which is what the opening-message fallback yields when a tool result or a
  # pasted file is inlined — they did not finish in 60 SECONDS. That is the
  # second half of the same hang the grep rewrite above fixed, and it survived
  # the first fix because the extraction was no longer slow, only the cleaning.
  #
  # A caller renders this in a handful of columns, so nothing past a couple of
  # hundred characters is ever seen. _claude_meta_for_file already caps at 200
  # for exactly this reason; this function never did. Cut generously (the cap is
  # on BYTES here and the display truncation is on COLUMNS, so leave room for a
  # multibyte title to still have enough to show).
  [ "${#stitle}" -gt 400 ] && stitle="${stitle:0:400}"
  stitle="${stitle//\\n/ }"
  stitle="${stitle//\\t/ }"
  stitle="${stitle//\\\"/\"}"
  printf '%s' "$stitle"
}

adapter_recent_sids() {
  if [ "${_CLIKAE_BOARD:-0}" = 1 ]; then
    # Snapshot first (board_generation keeps it fresh per-render on its own —
    # see board_stale). Only fall through to the live glob below when the
    # snapshot itself has nothing to say, never disable the glob outright:
    # 2026-09-12 round-1 fix review, P1-1 — a board with no snapshot at all
    # for THIS scope must still answer, and a live guess here is bounded by
    # this one directory's own file count, not by every transcript on disk.
    local _bout; _bout="$(board_recent claude "$@")"
    if [ -n "$_bout" ]; then printf '%s\n' "$_bout"; return 0; fi
  fi
  local dir="$1" limit="${2:-5}" proj mt f emitted=0
  proj="$dir/projects/$(_claude_project_slug "$PWD")"
  [ -d "$proj" ] || return 0
  # This-dir scope = $PWD's project glob; one sessions_by_mtime (shared kernel)
  # instead of ls -t + a stat per file. sid is the filename (claude names the
  # transcript by session id).
  # NB: plain `read -r mt f` (NOT `IFS= read`) so the "<mtime> <path>" line splits
  # into two fields; IFS= would shove the whole line into mt and leave f empty.
  # Subagent transcripts are skipped BEFORE the cut, not after, or a directory
  # whose newest N files are all `agent-*` hands the board an empty list while
  # real sessions sit just below the cut. The board's warm path (board_recent,
  # above) already excludes them — this is the cold path learning the same
  # rule. See adapter_transcript_is_resumable for why it is the basename.
  # The limit is enforced HERE, inside the loop, not by a trailing
  # `| head -n "$limit"`: once `head` has its fill and exits, the next `printf`
  # in this loop writes into a closed pipe and (being a bash builtin) reports
  # the EPIPE as a literal "Broken pipe" line on stderr instead of dying
  # silently — see adapter_list_sessions above, same failure shape.
  sessions_by_mtime "$proj"/*.jsonl | while read -r mt f; do
    [ -n "$f" ] || continue
    [ "$emitted" -lt "$limit" ] || break
    adapter_transcript_is_resumable "$f" || continue
    f="${f##*/}"
    printf '%s\037%s\n' "$mt" "${f%.jsonl}"
    emitted=$((emitted + 1))
  done
}

# --- resume a SPECIFIC past session by id (powers `clikae resume`) ----------
#
# `clikae relay`/`to` carry the CURRENT directory's live session forward. These
# three hooks answer a different question: "I have a bare session id (e.g. from
# `claude --resume <id>` failing because the session lives in a clikae tank, not
# ~/.claude) — which tank owns it, and how do I reopen it?" The resume command
# scans every tank for the id, so the lookup is NOT scoped to $PWD's project:
# we search across ALL projects under a config dir.

# Optional hook: does <config_dir> contain session <sid> (any project)? Prints
# its transcript path and returns 0 if found, else returns 1. A session id is
# globally unique, so the first match wins. Defining this hook is what makes an
# engine reachable by `clikae resume <id>`.
adapter_find_session() {
  local dir="$1" sid="$2" f
  [ -n "$sid" ] || return 1
  if [ "${_CLIKAE_BOARD:-0}" = 1 ]; then
    # Snapshot first; fall through to the all-projects glob when this sid is
    # simply not in the snapshot's sids index (2026-09-12 round-1 fix review,
    # P1-1(b): a sid outside $PWD's own project slug still needs an answer).
    f="$(board_find claude "$dir" "$sid" 2>/dev/null)" && [ -n "$f" ] && { printf '%s\n' "$f"; return 0; }
  fi
  for f in "$dir"/projects/*/"$sid".jsonl; do
    [ -f "$f" ] && { printf '%s\n' "$f"; return 0; }
  done
  return 1
}

# Optional hook: is this transcript a conversation a PERSON can reopen?
#
# 🔴 claude writes a subagent's transcript beside its parent session's, in the
# same project directory, as `agent-<id>.jsonl` (every line carries
# `"isSidechain":true`). Those are not sessions anyone resumes — verified by
# doing, not assumed: `claude --resume agent-<id>` answers "Provided value
# 'agent-…' is not a UUID and does not match any session title". They also
# outnumber real sessions badly on a working store, and their "title" is
# whatever brief the parent dispatched with ("Effort: high. Expected ~60 tool
# steps…"), so a list of them is noise that buries the one conversation you
# were looking for.
#
# The rule is the BASENAME, not a content read: lib/core/board_state.sh has
# skipped `agent-*` by basename since round 5 (its sid/scope resolution), so
# the board's warm path already agrees with this — what this hook does is give
# the COLD paths and the store-wide lists the same answer, from the adapter
# that owns the layout fact rather than from four `case` statements.
#
# 🔴 WHAT THIS MUST NOT NARROW: finding a session BY ID. adapter_find_session
# is deliberately not gated on this — paste a full `agent-<id>` and clikae
# still locates the tank and cd's there. Only the LISTS and the COUNTS use it.
# `clikae clean` does not use it either, on purpose: a subagent transcript is
# pure disk, exactly what a disk tool should still be able to reclaim.
adapter_transcript_is_resumable() {
  case "${1##*/}" in agent-*) return 1 ;; esac
  return 0
}

# Optional hook: EVERY transcript path under this profile dir — no cwd filter,
# no limit, no per-file reads (see codex.sh's and antigravity.sh's twins).
# This is what `clikae resume` enumerates the store with: its list is
# deliberately store-wide and directory-free, so it asks each adapter for
# everything it holds rather than keeping a glob per engine of its own (the
# list grok was never added to).
#
# For burn's before/after attribution this stays a no-op in practice on the
# claude path: claude is TOLD its session id (--session-id) before it runs, so
# burn records that proven id and never reaches the snapshot diff — the diff is
# only consulted when no transcript for the launched sid ever appeared.
#
# 🔴 -maxdepth 2, matching the pre-adapter glob this replaced
# (`projects/*/*.jsonl`: project-dir, then the transcript). A session's sibling
# `<sid>/` directory holds subagent/workflow transcripts of its own
# (`<sid>/subagents/*.jsonl` — see _clean_add_candidate's header in
# clean.sh), one level deeper; without the bound, `find` recurses into it and
# hands back that nested file as a SECOND, independent top-level transcript.
# `clean`'s batched `du -sk` then prices the sid dir AND that same file
# together in one invocation — harmless on BSD du (each argument's total is
# computed independently), but GNU du de-duplicates by inode ACROSS the whole
# argument list, so the directory total comes back 0 once its one file was
# already counted under its own argument. That silently dropped the sibling
# dir's bytes from the transcript's price on Linux only (CI: clean.bats
# "clean prices a claude transcript together with its sibling sid dir"),
# reproduced locally with GNU coreutils' `gdu`.
adapter_all_transcripts() {
  find "$1/projects" -maxdepth 2 -type f -name '*.jsonl' 2>/dev/null
}

# Optional hook: the working directory a transcript was recorded in. Claude Code
# stamps every line with {"cwd":"…"}; `clikae resume` cd's there before resuming
# so the engine resolves the session in its own project (the slug = that cwd).
# grep/sed only, first occurrence. Empty if the field is absent.
adapter_session_cwd() {
  local f="$1"
  [ -f "$f" ] || return 0
  head -n 50 "$f" 2>/dev/null | grep -o '"cwd"[[:space:]]*:[[:space:]]*"[^"]*"' 2>/dev/null | head -n 1 \
    | sed -E 's/^"cwd"[[:space:]]*:[[:space:]]*"//; s/"$//' || true
  return 0
}


adapter_relay() {
  local from_dir="$1" to_dir="$2"; shift 2

  # Optional: carry a SPECIFIC session (relay's session picker passes this);
  # without it, fall back to the current directory's newest transcript.
  local want_sid=""
  if [ "${1:-}" = "--session" ]; then want_sid="$2"; shift 2; fi

  local to_proj
  to_proj="$to_dir/projects/$(_claude_project_slug "$PWD")"

  # Most recently modified transcript = the conversation you were just in.
  local latest=""
  if [ -n "$want_sid" ]; then
    latest="$from_dir/projects/$(_claude_project_slug "$PWD")/$want_sid.jsonl"
    [ -f "$latest" ] || latest=""
  else
    latest="$(adapter_transcript_path "$from_dir" || true)"
  fi
  if [ -z "$latest" ]; then
    log_warn "No Claude transcript found for this directory under the source profile."
    log_dim "(looked under $from_dir/projects/$(_claude_project_slug "$PWD"))"
    return 1
  fi

  local sid
  sid="$(basename "$latest" .jsonl)"

  mkdir -p "$to_proj"
  if ! cp "$latest" "$to_proj/$sid.jsonl"; then
    log_warn "Couldn't copy the transcript into the target profile."
    return 1
  fi

  log_done "Carried session ${sid%%-*}… into the target profile."
  log_dim "Resuming on the new profile's quota; the original session is untouched."
  # 🔴 CARRY ONLY — DO NOT LAUNCH HERE. This used to end in
  # `CLAUDE_CONFIG_DIR="$to_dir" exec claude --resume "$sid"`, which made relay
  # (and the board's dry-tank "carry onward", which execs `clikae relay`) the one
  # carry path that started an engine with no tmux, no scrollback trap and no
  # wake watcher — over SSH the session died with the connection
  # (CVERInc/clikae-lab#1, 2026-10-07). The adapter knows the profile DIR, not
  # the tank name the launcher keys on, so it reports the carried sid and
  # cmd_relay hands it to the same launcher as `clikae claude <tank>`.
  # shellcheck disable=SC2034  # ADAPTER_RELAY_SID is an output slot, read by lib/commands/relay.sh.
  ADAPTER_RELAY_SID="$sid"
  return 0
}

# Optional hook: a human-readable label for whichever account is logged in to
# this profile, shown by `clikae list` / `status` so you don't have to remember
# what "a" vs "b" means. Claude stores the logged-in account in .claude.json as
# oauthAccount.emailAddress — pull it with awk (no jq/python dependency).
# Prints nothing if the profile hasn't been logged in yet.
#
# 🔴 Read the address INSIDE the oauthAccount object, never "the first
# emailAddress in the file". Claude Code also keeps `knownAccounts` — every
# account that has ever signed in to this config dir, each with its own
# emailAddress — and key order is not ours to rely on: once a tank is signed in
# to a second account, knownAccounts can sit above oauthAccount and the first
# match is the account the tank USED to be on. That mislabels the board and,
# worse, feeds account contagion (limit_tank_dry) the wrong account. Only when
# the file has no oauthAccount key at all do we fall back to the first match:
# a key that is there but null (signed out) means no account, and prints nothing.
adapter_account_label() {
  local f="$1/.claude.json"
  [ -f "$f" ] || return 0
  # Never let a no-match propagate failure up — under the caller's
  # `set -eo pipefail` that would abort `clikae list` / `status` instead of
  # just showing a dash.
  awk '
    function email(s,   v) {
      if (!match(s, /"emailAddress"[[:space:]]*:[[:space:]]*"[^"]*"/)) return ""
      v = substr(s, RSTART, RLENGTH)
      sub(/^"emailAddress"[[:space:]]*:[[:space:]]*"/, "", v); sub(/"$/, "", v)
      return v
    }
    # Walk s from the current brace depth; return the 1-based index just past
    # the brace that closes oauthAccount, or 0 if it is not closed in s.
    function walk(s,   i, n, c) {
      n = length(s)
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (instr) { if (c == "\\") i++; else if (c == "\"") instr = 0 }
        else if (c == "\"") instr = 1
        else if (c == "{") depth++
        else if (c == "}") { depth--; if (depth == 0) return i + 1 }
      }
      return 0
    }
    # state: 0 = oauthAccount key not seen, 1 = inside its object, 2 = done.
    # Only the object itself is ever held in memory or walked by character, so
    # a multi-megabyte .claude.json costs one regex pass per line.
    state == 0 {
      if (match($0, /"oauthAccount"[[:space:]]*:/)) {
        seen = 1
        rest = substr($0, RSTART + RLENGTH)
        sub(/^[[:space:]]*/, "", rest)
        if (rest == "") { pending = 1; next }      # value starts on a later line
        if (substr(rest, 1, 1) != "{") { state = 2; exit }   # null / not an object
        state = 1; depth = 0; instr = 0; obj = ""; $0 = rest
      } else if (pending) {
        rest = $0; sub(/^[[:space:]]*/, "", rest)
        if (rest == "") next
        pending = 0
        if (substr(rest, 1, 1) != "{") { state = 2; exit }
        state = 1; depth = 0; instr = 0; obj = ""; $0 = rest
      } else {
        if (first == "") first = email($0)
        next
      }
    }
    state == 1 {
      end = walk($0)
      if (end) { obj = obj substr($0, 1, end - 1); state = 2; exit }
      obj = obj $0 "\n"
    }
    END {
      # Truncated file: the object never closed, use what there is of it.
      if (seen) v = email(obj); else v = first
      if (v != "") print v
    }
  ' "$f" 2>/dev/null || true
  return 0
}

# --- macOS keychain login carry-over (optional migrate hook) ----------------
#
# On macOS, Claude Code stores its OAuth token in the login Keychain, NOT inside
# CLAUDE_CONFIG_DIR. The keychain service name is
#   "Claude Code-credentials-<suffix>"
# where <suffix> is the first 8 hex chars of sha256(<absolute CLAUDE_CONFIG_DIR>)
# (no trailing slash). So moving a config dir to a new
# path, as `clikae rename` does, changes the suffix and orphans the saved token — claude can't find it at
# the new path and asks you to log in again. Full write-up: docs/claude-on-macos.md.
#
# Map a config dir to its keychain service name (macOS sha256 via `shasum`).
_claude_keychain_service() {
  local dir="$1" hash
  hash="$(printf '%s' "$dir" | shasum -a 256 2>/dev/null | cut -c1-8)"
  [ -n "$hash" ] || return 1
  printf 'Claude Code-credentials-%s\n' "$hash"
}

# Optional adapter hook: `clikae rename` calls this after moving a
# profile's config dir, to carry the saved login from the old path's keychain
# slot to the new path's slot so the session survives the move.
#
# Returns: 0 = login copied; 1 = nothing to do (no old slot / new slot already
# present / not macOS); 2 = found a saved login but couldn't copy it.
# Never prints the secret.
adapter_migrate_credentials() {
  local old_dir="$1" new_dir="$2"
  case "$OSTYPE" in darwin*) ;; *) return 1 ;; esac
  command -v security >/dev/null 2>&1 || return 1

  local old_svc new_svc
  old_svc="$(_claude_keychain_service "$old_dir")" || return 1
  new_svc="$(_claude_keychain_service "$new_dir")" || return 1

  # Nothing saved at the old path → nothing to carry over.
  security find-generic-password -s "$old_svc" >/dev/null 2>&1 || return 1
  # Already present at the new path → don't clobber it.
  security find-generic-password -s "$new_svc" >/dev/null 2>&1 && return 1

  local acct secret
  acct="$(security find-generic-password -s "$old_svc" 2>/dev/null \
            | awk -F'"' '/^[[:space:]]*"acct"/{print $4}')"
  [ -n "$acct" ] || return 2
  secret="$(security find-generic-password -s "$old_svc" -w 2>/dev/null)" || return 2
  [ -n "$secret" ] || return 2

  security add-generic-password -a "$acct" -s "$new_svc" -l "$new_svc" \
    -w "$secret" -U >/dev/null 2>&1 || { secret=""; return 2; }
  secret=""
  return 0
}

# Optional usage hook. Secrets exist only in this subshell and curl's stdin.
#
# The darwin branch below mirrors adapter_migrate_credentials' own
# `command -v security` guard, and bounds the call (round-1 review, P2-7):
# burn's candidate loop no longer reaches this (P2-2), but `clikae usage`/
# `--fresh` still can, and a locked keychain or an ACL prompt with no one
# there to answer it must not hang a headless caller.
#
# P2-2 (round-2 review): this used to resolve its own two-arm bound
# (timeout, gtimeout, nothing else) right here, on the one platform this
# branch runs on (stock macOS), which ships NEITHER by default — so the 5s
# bound was silently empty on every install that had not gone out of its
# way to add one. lib/core/timeout_bin.sh's _burn_timeout_bin already has
# the correct three-arm resolver (timeout, gtimeout, perl, plus an honest
# warning when none exist); call that instead of re-rolling it narrower.
# P3-5 (round-6 review, a first step toward #107): when this returns
# non-zero it may print ONE line of JSON naming why, and nothing else —
# never a vendor body, never anything derived from one. lib/core/usage.sh
# reads at most `.reason`, through a closed enum, and discards the rest. See
# usage_unknown there for what the words are allowed to mean, and
# _claude_usage_call_failed below for which observation produces which (#107
# took the old `network` catch-all apart: an HTTP 401/403 is now observed,
# not inferred, and an unparseable body has its own word).
# adapter_usage_refresh <dir>: renew a lapsed access token with no model call and
# no quota. `claude auth status` refreshes as a side effect (measured on 2.1.312:
# a token 148 minutes past expiry came back valid for 10 hours). The CLI does the
# OAuth work and writes its own credentials, so the single-use refresh token stays
# its business. Only the next measurement decides whether it worked.
adapter_usage_refresh() {
  local dir="$1"
  command -v claude >/dev/null 2>&1 || return 127
  CLAUDE_CONFIG_DIR="$dir" _bounded_run 30 claude auth status --json >/dev/null 2>&1 </dev/null
}

_claude_usage_unreadable() {
  printf '{"source":"unknown","reason":"%s"}\n' "$1"
}

# #107: why a call that did not come back usable failed, from what is actually
# observable — curl's own exit status, the HTTP status curl wrote (see the
# `-w` below), and two facts the credentials themselves record: is there a
# refresh token, and has the access token's own expiry passed. Its own
# function so every failure exit below says the same thing for the same facts.
#   401/403, or an access token already past its own expiry:
#     refresh token present  -> expired-token. Only a session (or `clikae usage
#                               --wake`) refreshes it; nothing is wrong with
#                               the login, and an operator must not be told so.
#     no refresh token       -> no-credentials. Nothing here can renew it; it
#                               needs a login, which is what that word means.
#   curl rc 63 (body over the byte cap) -> unparseable.
#   HTTP 429 -> rate-limited (#136, below).
#   everything else (no connection, timeout, 5xx) -> network.
# "Expired by its own record" wins over a transport failure on purpose: that
# token would not have worked on a healthy network either — and a 429 IS a
# transport failure in that sentence's terms, so #136's new branch lands
# BELOW the expiry check, not beside the 401/403 one. An observed 401/403
# still wins over everything, unchanged.
#
# #136: 429 is pulled out of the `network` lump — it is the one failure the
# vendor tells you how long to wait for, and `clikae watch`'s usage poll
# (lib/commands/watch.sh) can only honour that hint if the hint survives to
# it. NOTE WHAT THIS DELIBERATELY DOES NOT DO: the issue proposed collapsing
# 401/403 into a single `reauth`, which would undo #107/#117 — that PR split
# the auth case into `expired-token` (a session fixes it; the board says
# `expired`, remedy in the footer / `?` page) and `no-credentials` (this one really
# does need a login), because an idle tank at 99% weekly used to read exactly
# like a tank with no login at all. Those two words ARE the auth class, finer
# than `reauth`; callers that want the class ask for "expired-token or
# no-credentials" (see `_watch_usage_poll_one`) rather than losing the split.
_claude_usage_call_failed() {
  local rc="${1:-}" code="${2:-}"
  case "$code" in
    401|403) _claude_usage_auth_failed; return 0 ;;
  esac
  if [ "${_claude_token_expired:-0}" = 1 ]; then _claude_usage_auth_failed; return 0; fi
  case "$code" in
    429) _claude_usage_rate_limited "${_claude_retry_after:-}"; return 0 ;;
  esac
  if [ "$rc" = 63 ]; then _claude_usage_unreadable unparseable; return 0; fi
  _claude_usage_unreadable network
}
_claude_usage_auth_failed() {
  # #179 (#177): the word is `needs-refresh`, not `expired` — the reader
  # (lib/core/usage.sh) refreshes before it measures, and only a refresh
  # that ran and still failed becomes `relogin-required`. This adapter only
  # ever reports the fact: the token is past its expiry, a refresh exists.
  if [ "${_claude_has_refresh:-0}" = 1 ]
  then _claude_usage_unreadable needs-refresh
  else _claude_usage_unreadable no-credentials
  fi
}

# _claude_keychain_secret <service> -> the item's secret on stdout; rc 0 when
# read, 44 when the item does not exist (`security`'s own errSecItemNotFound
# exit), any other non-zero when the READ WAS REFUSED — no ACL for this
# process, "user interaction is not allowed" (36, a tmux-hosted wake window
# on a Mac gets this), a locked keychain, or the 5s bound firing. The finding
# on #179: these two outcomes were one `|| no-credentials`, so a background
# reader that merely could not ask wrote "no login" over the last numbers.
# Bounded exactly as before (P2-2 round-2: _burn_timeout_bin's three arms).
_claude_keychain_secret() {
  local service="$1" _tbin=""
  declare -F _burn_timeout_bin >/dev/null && _tbin="$(_burn_timeout_bin)"
  if [ "$_tbin" = timeout ] || [ "$_tbin" = gtimeout ]; then
    "$_tbin" 5 security find-generic-password -s "$service" -w 2>/dev/null
  elif [ "$_tbin" = perl ]; then
    perl -e 'alarm shift; exec @ARGV or exit 127' 5 security find-generic-password -s "$service" -w 2>/dev/null
  else
    security find-generic-password -s "$service" -w 2>/dev/null
  fi
}
# #136: reason `rate-limited`, plus `retry_after` ONLY when the vendor's own
# `Retry-After` header was present AND is a delta-seconds integer in 1..86400.
# Everything else about that header is dropped on the floor and the caller
# falls back to its own backoff: the empty string (no header), a non-integer
# (`abc`), a negative (`-5`), a zero, an HTTP-date (RFC 9110 allows one; no
# vendor sends one here and parsing dates in bash 3.2 to honour a hint we
# already bound is not worth the surface), and anything over 86400 — which is
# also the digit bound, since `[ 99999999999999999999 -le 86400 ]` is an
# arithmetic overflow in bash, not a comparison (the same shape
# lib/core/usage.sh's `_USAGE_CACHE_PEEK_MAX_AGE_SEC` guard was given).
# 86400 = one day: longer than any ceiling clikae has, so a value past it is
# not a wait, it is a bug or a hostile server.
_claude_usage_rate_limited() {
  case "${1:-}" in
    ''|*[!0-9]*|??????*) ;;
    *)
      if [ "$1" -ge 1 ] && [ "$1" -le 86400 ]; then
        printf '{"source":"unknown","reason":"rate-limited","retry_after":%s}\n' "$1"
        return 0
      fi ;;
  esac
  printf '{"source":"unknown","reason":"rate-limited"}\n'
}

adapter_usage() (
  set +x
  set +a
  local dir="$1" service token response creds
  export -n token response creds
  # #107: one read yields three tab-separated facts — the access token, whether
  # a refresh token exists (1/0), and whether the access token's own recorded
  # expiry has passed (1/0) — so the Keychain path answers the same questions
  # the file path does (it used to be file-only for the expiry, and neither
  # path ever looked for a refresh token). The refresh token's VALUE never
  # leaves jq: only its presence does.
  local _claude_creds_jq='
    .claudeAiOauth | select(type == "object") |
    (.accessToken // empty) as $t |
    "\($t)\t\(if (.refreshToken|type) == "string" and .refreshToken != "" then 1 else 0 end)\t\(if (.expiresAt|type) == "number" and (.expiresAt / 1000) < $now then 1 else 0 end)"'
  local _claude_now
  _claude_now="$(date +%s)"
  # #179: the Keychain READ and the PARSE are two steps with two verdicts.
  # A read that was refused (any `security` exit but 0 and 44) is
  # `keychain-denied` — the reader keeps its last numbers. Only "no item"
  # (44), no `security` at all, or a secret that does not parse is
  # `no-credentials`. The secret stays inside this subshell: it goes from the
  # variable into jq's stdin and nowhere else, exactly as the pipe did.
  # P3-3 (round-3 review): _burn_timeout_bin's own honest warning (lib/core/
  # timeout_bin.sh) when all three arms are missing is still NOT suppressed —
  # a stock-macOS box with none of timeout/gtimeout/perl says so rather than
  # reading UNBOUNDED silently; burn.sh's call sites keep stderr the same way.
  local _claude_kc_rc=0
  if [ ! -f "$dir/.credentials.json" ] && [[ "${OSTYPE:-}" == darwin* ]]; then
    if command -v security >/dev/null 2>&1 && service="$(_claude_keychain_service "$dir")"; then
      creds="$(_claude_keychain_secret "$service")" || _claude_kc_rc=$?
      case "$_claude_kc_rc" in
        0|44) ;;
        *) creds=""; _claude_usage_unreadable keychain-denied; return 1 ;;
      esac
    fi
  fi
  creds="$(
    if [ -f "$dir/.credentials.json" ]; then
      jq -er --argjson now "$_claude_now" "$_claude_creds_jq" "$dir/.credentials.json" 2>/dev/null
    elif [ -n "$creds" ]; then
      printf '%s' "$creds" | jq -er --argjson now "$_claude_now" "$_claude_creds_jq" 2>/dev/null
    else
      exit 1
    fi
  )" || { creds=""; _claude_usage_unreadable no-credentials; return 1; }
  local _claude_has_refresh _claude_token_expired _claude_rest
  token="${creds%%$'\t'*}"
  _claude_rest="${creds#*$'\t'}"
  _claude_has_refresh="${_claude_rest%%$'\t'*}"
  _claude_token_expired="${_claude_rest#*$'\t'}"
  creds=""; _claude_rest=""
  [ "$_claude_has_refresh" = 1 ] || _claude_has_refresh=0
  [ "$_claude_token_expired" = 1 ] || _claude_token_expired=0
  # Restrict to bearer-token characters; reject curl-config injection.
  case "$token" in ''|*[!a-zA-Z0-9._~+/-]*) token=""; _claude_usage_unreadable no-credentials; return 1 ;; esac
  # #107: curl's `--fail` stays (a 4xx/5xx body is never read as a reading),
  # but it collapses every HTTP refusal into exit 22 — so the status itself is
  # written, and only the status, to a private temp file through `-w
  # '%{stderr}…'` (stderr carries nothing else: `-s` silences curl's own
  # messages). That is what makes a 401 observable instead of inferred. No
  # temp file (mktemp failed) just means no status: the failure falls back to
  # the pre-#107 inference from the credentials' own expiry.
  local _claude_code_file="" _claude_http_code=""
  _claude_code_file="$(mktemp "${TMPDIR:-/tmp}/clikae-usage-status.XXXXXX" 2>/dev/null)" || _claude_code_file=""
  # #136: the RESPONSE headers, for one field only — `Retry-After` on a 429.
  # Its own file, never the status file above: that file's contract is "one
  # line, the three-digit status, nothing else" (`IFS= read -r` takes the
  # FIRST line), and a header dump's first line is `HTTP/2 429`. Measured
  # (curl 8.5, a real 429): `--fail` suppresses the BODY but still writes the
  # header dump, so this costs the failure path nothing it did not already
  # have. `-D` is the portable spelling — curl's own `%header{name}` write-out
  # variable would be smaller but needs 7.84+, and ubuntu-22.04 ships 7.81.
  # A failed mktemp just means no header: the 429 falls back to plain backoff,
  # exactly as it did before this existed.
  local _claude_hdr_file="" _claude_retry_after=""
  _claude_hdr_file="$(mktemp "${TMPDIR:-/tmp}/clikae-usage-hdr.XXXXXX" 2>/dev/null)" || _claude_hdr_file=""
  # shellcheck disable=SC2064  # expand now: the paths are fixed for this subshell
  [ -z "$_claude_code_file" ] && [ -z "$_claude_hdr_file" ] ||
    trap "rm -f '$_claude_code_file' '$_claude_hdr_file'" EXIT
  # P3-2 (codex security review, round-5): the whole body used to land in
  # this variable, and jq's own parsing/copying work, with no upper bound —
  # neither curl's --max-time (bounds TRANSFER TIME, not bytes) nor the small
  # final cache shape protects against a faulty or hostile upstream sending
  # a huge body (measured: a 16MiB synthetic body was fully accepted and
  # normalized). `--max-filesize` is the line that actually does the work on
  # a modern curl: since 8.4 it applies DURING the transfer, so it aborts a
  # chunked/streamed body too, not only one whose Content-Length announces
  # itself too large (measured on curl 8.5: 65536 accepted, 65537 refused
  # with rc=63, identically across Content-Length / chunked / close-delimited
  # — round-6 review). The `head -c` below is the fallback for a curl old
  # enough to apply the flag only to an announced length.
  #
  # P3-3 (round-6 review): that fallback used to be nondeterministic. It read
  # exactly the cap and TRUNCATED, so an over-long body whose overflow was
  # trailing whitespace came back as a perfectly valid reading whenever curl
  # happened to finish before `head` closed the pipe, and as a failure
  # whenever head won the race (measured 6/20 accepted for one padding, 17/20
  # for another) — the same response accepted or refused by pipe scheduling.
  # Read exactly ONE byte more than the cap instead, and refuse outright if
  # that byte arrives: over-long is over-long whoever wins the race. (If head
  # closing the pipe kills curl first, PIPESTATUS[1] is non-zero and we
  # refuse on that instead — both roads lead to the same verdict now.) The
  # trailing `X` is a sentinel: `$( )` strips trailing newlines, and without
  # it a body that overflows by exactly a newline would measure as fitting.
  #
  # PIPESTATUS[1] carries curl's OWN exit status, since `head` closing early
  # would otherwise hide a real curl failure behind head's always-zero status.
  local _claude_usage_max_bytes=65536
  response="$(
    printf 'header = "Authorization: Bearer %s"\nheader = "anthropic-beta: oauth-2025-04-20"\n' "$token" |
      curl -q -s -K - --fail --connect-timeout 3 --max-time 8 \
        --max-filesize "$_claude_usage_max_bytes" -w '%{stderr}%{http_code}' \
        -D "${_claude_hdr_file:-/dev/null}" \
        https://api.anthropic.com/api/oauth/usage 2>"${_claude_code_file:-/dev/null}" |
      head -c "$(( _claude_usage_max_bytes + 1 ))"
    _claude_usage_curl_rc="${PIPESTATUS[1]}"
    printf 'X'
    exit "$_claude_usage_curl_rc"
  )" || {
    _claude_usage_curl_rc=$?
    token=""; response=""
    [ -z "$_claude_code_file" ] || IFS= read -r _claude_http_code < "$_claude_code_file" || true
    case "$_claude_http_code" in [0-9][0-9][0-9]) ;; *) _claude_http_code="" ;; esac
    # #136: the ONE header field this reads, and only on a 429 — never parsed
    # for any other status, so a healthy call pays nothing. `head -c` first:
    # --max-filesize bounds the BODY, nothing bounds a header block, and this
    # runs on whatever a faulty or hostile upstream sent. `tr -d '\r'` because
    # HTTP line endings are CRLF and a stray CR would fail the digit test
    # below in a way that looks like "no header". Name matched
    # case-insensitively by hand (RFC 9110: field names are case-insensitive;
    # BSD sed has no `I` flag), value taken from the FIRST occurrence — we
    # never follow redirects, so there is only ever one header block.
    if [ "$_claude_http_code" = 429 ] && [ -n "$_claude_hdr_file" ]; then
      _claude_retry_after="$(head -c 65536 "$_claude_hdr_file" 2>/dev/null | tr -d '\r' |
        sed -n 's/^[Rr][Ee][Tt][Rr][Yy]-[Aa][Ff][Tt][Ee][Rr][[:space:]]*:[[:space:]]*//p' |
        head -n 1)"
      _claude_retry_after="${_claude_retry_after%%[[:space:]]*}"
    fi
    _claude_usage_call_failed "$_claude_usage_curl_rc" "$_claude_http_code"; return 1
  }
  response="${response%X}"
  if [ "$(printf '%s' "$response" | wc -c | tr -d ' ')" -gt "$_claude_usage_max_bytes" ]; then
    token=""; response=""; _claude_usage_unreadable unparseable; return 1
  fi
  token=""
  # P3-1 (codex security review, round-5): a response holding MULTIPLE JSON
  # documents used to become multiple cached readings — burn's shell `read`
  # only ever consumes the first TSV line, silently discarding whichever
  # reading came later (measured: a two-document stub produced a second,
  # tank-less 99%/99% reading that nothing downstream ever looked at, but
  # that a different caller could). Slurp (`-s`) so exactly one JSON value —
  # a single object — is ever accepted; anything else (0, 2+, or a
  # non-object root) is `empty`, which `-e` turns into an honest failure
  # rather than a partial or duplicated reading.
  # #137: the per-model weekly quota the REPL's `/usage` shows as a second line
  # ("Current week (Fable) 11%" next to "Current week (all models) 14%") IS in
  # this response — #133's PR body said it was not, and that was measured off
  # the wrong part of the body. It is NOT a sibling of `five_hour`/`seven_day`
  # (the `seven_day_opus` / `seven_day_sonnet` keys next to them were null on
  # every tank probed, 2026-09-17) and it is NOT `seven_day_breakdown`, whose
  # rows are SURFACES (Claude Code / Chats / Cowork / Other), not models. It is
  # an entry in the `limits` array whose `kind` is `weekly_scoped`, carrying
  # the model under `scope.model.display_name` — and `scope.model.id` was null
  # there, so the display name is the only model identifier the vendor gives.
  #
  # Surfaced, not acted on. The board's dot deliberately keeps using the
  # all-models number: choosing the RELEVANT per-model quota needs to know
  # which model a tank runs, and clikae has no such fact — `--model` is a
  # pass-through argument on `burn`/`relay`, never a property of a tank. A dot
  # coloured by whichever per-model row happened to be first would be worse
  # than one that is honestly all-models. So these numbers reach `clikae
  # usage`'s output (and the cache) and stop there; see docs/usage.md.
  printf '%s' "$response" | jq -ce -s '
    if (length != 1) or ((.[0]|type) != "object") then empty else .[0] end |
    select((.five_hour.utilization|type) == "number" or (.seven_day.utilization|type) == "number") |
    . as $r |
    ([ (if ($r.limits|type) == "array" then $r.limits[] else empty end) |
       select(type == "object") | select(.kind == "weekly_scoped") |
       {name: .scope.model.display_name, pct: .percent, resets_at: .resets_at} |
       select((.name|type) == "string" and (.name|length) > 0 and (.name|length) <= 40) |
       select((.pct|type) == "number" and .pct >= 0 and .pct <= 100) |
       if (.resets_at|type) == "string" then . else .resets_at = null end
     ] | .[0:8]) as $models |
    {window_pct:$r.five_hour.utilization,weekly_pct:$r.seven_day.utilization,
     window_resets_at:$r.five_hour.resets_at,weekly_resets_at:$r.seven_day.resets_at,source:"vendor"} +
    (if $r.five_hour == null then {window_absent:true} else {} end) +
    (if $r.seven_day == null then {weekly_absent:true} else {} end) +
    (if ($models|length) > 0 then {models:$models} else {} end)' 2>/dev/null ||
    { _claude_usage_unreadable unparseable; return 1; }
)

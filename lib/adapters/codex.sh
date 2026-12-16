# shellcheck shell=bash
# lib/adapters/codex.sh — adapter for the OpenAI Codex CLI.
# Reference: https://developers.openai.com/codex/config-advanced (CODEX_HOME)
#
# Codex keeps all of its local state — config.toml, auth.json, session history —
# under CODEX_HOME (default ~/.codex). Pointing CODEX_HOME at a per-profile
# directory gives each profile its own login + settings, so this is a plain
# env-dir adapter (same shape as claude).

adapter_meta_name()        { echo "OpenAI Codex CLI"; }
adapter_meta_cli_binary()  { echo "codex"; }
adapter_meta_env_var()     { echo "CODEX_HOME"; }
adapter_meta_strategy()    { echo "env-dir"; }
adapter_meta_description() { echo "OpenAI Codex CLI (auth + config + history in CODEX_HOME)"; }
adapter_meta_permission_modes() { echo "acceptEdits bypassPermissions plan default"; }
# Optional: how to install the binary, shown when a switch finds it missing.
adapter_install_hint() { echo "npm install -g @openai/codex"; }

# Optional hook: where to drop a "your long-term memory (Soul) lives at <path>"
# pointer for `clikae memory share` (docs/memory.md). codex keeps its OWN memory
# in opaque sqlite, NOT a markdown dir we can symlink — but it reads `AGENTS.md`
# as instructions, and CODEX_HOME-scoped `$CODEX_HOME/AGENTS.md` is the global
# (per-tank, not per-repo) layer. So we point codex at the shared markdown Soul
# there. Defining THIS hook (instead of adapter_memory_dir) marks an engine as
# pointer-strategy: it reads/writes the shared Soul via the memory protocol
# rather than via a memory-dir symlink.
adapter_memory_pointer_path() {
  printf '%s\n' "$1/AGENTS.md"
}

# Nothing to seed — codex initialises CODEX_HOME on first run / login.
adapter_init() {
  local profile_dir="$1"
  : "$profile_dir"
}

# Optional hook (#61 round-1 P1-3): paths, relative to a tank dir, that CODEX
# ITSELF writes there — used ONLY to recognise a legacy tank (predates the
# `.clikae-tank` marker) worth adopting. `config.toml` exists as soon as
# anyone has run codex against this CODEX_HOME at all; `auth.json` exists
# once they've logged in — either is proof this dir is a real codex tank.
adapter_tank_fingerprint() {
  printf 'auth.json\nconfig.toml\n'
}

adapter_export_env() {
  local profile_dir="$1"
  printf 'CODEX_HOME=%s\n' "$profile_dir"
}

adapter_run() {
  local profile_dir="$1"; shift
  CODEX_HOME="$profile_dir" exec codex "$@"
}

# Optional hook: how to run codex HEADLESS-with-write for `clikae burn`'s
# convenience form (--prompt-file / --prompt). Codex's headless verb is `exec`,
# its working dir is `-C <dir>`, and `-s workspace-write` makes that dir writable.
# Codex takes a SINGLE working dir, so the FIRST --add-dir becomes -C (the rest
# are ignored — codex's writable root is the cwd under workspace-write). The
# prompt is the trailing positional. Items are NUL-separated so a multi-line
# prompt survives as ONE argv item (newline framing would shatter it).
adapter_burn_flags() {
  local prompt="$1"; shift
  printf 'exec\0'
  # #237: burn's --model / --effort, in codex's own words (contract and
  # sources below, at adapter_burn_knobs_check). Ahead of the prompt, which
  # stays the last argument.
  [ -z "${burn_model_flag:-}" ] || printf -- '-m\0%s\0' "$burn_model_flag"
  [ -z "${burn_effort_flag:-}" ] || printf -- '-c\0model_reasoning_effort="%s"\0' "$burn_effort_flag"
  [ $# -gt 0 ] && printf -- '-C\0%s\0' "$1"
  # Like Claude's burn_permission, permission_set and dir are cmd_burn locals
  # inherited through Bash dynamic scope. dir names the current tank, including
  # after rerouting; direct hook callers retain the historical default.
  local sandbox=workspace-write
  if [ "${permission_set:-0}" -eq 1 ]; then
    case "${burn_permission:-acceptEdits}" in
      acceptEdits) sandbox=workspace-write ;;
      bypassPermissions) sandbox=danger-full-access ;;
      plan|default) sandbox=read-only ;;
    esac
  elif [ -n "${dir:-}" ] && [ -f "$dir/config.toml" ] &&
       grep -Eq '^[[:space:]]*sandbox_mode[[:space:]]*=[[:space:]]*"[^"]+"[[:space:]]*(#.*)?$' "$dir/config.toml"; then
    # #129: the tank's ruling wins; omit -s so Codex reads its sandbox_mode.
    sandbox=""
  fi
  [ -z "$sandbox" ] || printf -- '-s\0%s\0' "$sandbox"
  printf '%s\0' "$prompt"
}

# --- #237: the model and effort a burn runs with ---------------------------
# Contract: lib/core/burn_knobs.sh. From `codex exec --help` (codex-cli
# 0.167.1): `-m, --model <MODEL>` names the model, and there is NO effort
# flag — effort is the config.toml key `model_reasoning_effort`, reached for
# one run through `-c, --config <key=value>`, which that help documents as
# overriding any value config.toml would load (the value is parsed as TOML,
# hence the quotes burn puts round it).
#
# The help lists no set of effort levels, so none is checked here: burn only
# requires one plain word, and an unknown one is codex's to reject.
adapter_burn_knobs_check() {
  : "$1" "$2"
  return 0
}

# The character sets this reader matches with, each SPELLED OUT. A named class
# or a range means whatever the C library and the locale say it means, and
# they do not agree: `[[:space:]]` holds U+00A0, U+2007 and U+202F on macOS
# and not on glibc; in a UTF-8 locale glibc's holds U+2003 and its `[[:cntrl:]]`
# holds U+0085; a range goes by collation order in bash 3.2. A list of ASCII
# characters matches those characters and nothing else, in every locale and
# every bash. (The functions here also set LC_ALL=C, so the match is by byte
# where the shell honours that; nothing depends on it.)
#   plain whitespace: space, tab, LF, VT, FF, CR
#   control:          0x01-0x1f and 0x7f
#   bare word:        ASCII letters, digits, `_`, `.`, `-`
_CODEX_NOT_WS=$'[! \t\n\013\014\r]'
_CODEX_CNTRL=$'[\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037\177]'
_CODEX_NOT_BARE='[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-]'

# _codex_trim <text> -> _CODEX_TRIMMED: the text without leading and trailing
# plain (ASCII) whitespace. Any other space — a no-break one, an em space — is
# not plain and stays, wherever this runs.
_codex_trim() {
  local LC_ALL=C v="$1"
  # The pattern variables are meant as patterns, so they are not quoted.
  # shellcheck disable=SC2295
  v="${v#"${v%%$_CODEX_NOT_WS*}"}"
  # shellcheck disable=SC2295
  v="${v%"${v##*$_CODEX_NOT_WS}"}"
  _CODEX_TRIMMED="$v"
}

# _codex_override_string <value of a `-c key=value`> -> the string codex ends
# up with, when that is certain; rc 1 when it is not. Codex trims the value,
# parses it as TOML, and falls back to the raw text (outer quotes stripped)
# when that fails (codex-rs/utils/cli/src/config_override.rs). Certain here
# means: one quoted string with no escape and no inner quote, or a bare word
# that is not a TOML literal. Anything else — an escape, a number, a boolean,
# a trailing comment — is left as "cannot tell".
_codex_override_string() {
  local LC_ALL=C v
  _codex_trim "$1"; v="$_CODEX_TRIMMED"
  case "$v" in
    \"*\") v="${v#\"}"; v="${v%\"}"; case "$v" in ''|*[\"\\]*|*$_CODEX_CNTRL*) return 1 ;; esac ;;
    \'*\') v="${v#\'}"; v="${v%\'}"; case "$v" in ''|*\'*|*$_CODEX_CNTRL*) return 1 ;; esac ;;
    ''|true|false|inf|nan) return 1 ;;
    *$_CODEX_NOT_BARE*) return 1 ;;
    [0123456789._-]*) return 1 ;;     # a bare word starts with a letter
  esac
  printf '%s' "$v"
}

# _codex_override_key <key of a `-c key=value`> -> the key, reduced to the
# characters a bare key can be made of: ASCII letters, digits, `_`, `.`, `-`.
# Everything else is dropped — ASCII and Unicode whitespace, quotes, anything
# — so there is one rule and no list of code points to keep in step with
# codex's own trimming (it trims the key with Rust's `trim()`, which knows
# U+00A0, U+2007, U+202F and the rest). The kept characters are a spelled-out
# list (above), so a multi-byte character goes whole whatever the caller's
# locale or bash. A key that comes out as `model` or `model_reasoning_effort`
# IS an override of that setting: erring that way refuses or reports
# `unknown`; erring the other way lets a second value through unseen.
_codex_override_key() {
  local LC_ALL=C k="$1"
  # shellcheck disable=SC2295  # a pattern, on purpose
  printf '%s' "${k//$_CODEX_NOT_BARE/}"
}

# What the argv names, read the way codex reads it — not a second parser of
# codex's whole grammar, only the two options that carry these values:
#   · `-m <v>`, `-m<v>`, `-m=<v>`, `--model <v>`, `--model=<v>`
#   · `-c <k=v>`, `-c<k=v>`, `-c=<k=v>`, `--config <k=v>`, `--config=<k=v>`;
#     the split is at the first `=`, and the key is compared through
#     _codex_override_key — however it is dressed, it is that setting
#   · `--` ends the options: what follows is the prompt
#   · precedence: an explicit model option beats any `-c model=…`
#     (`let model = model.or(cfg.model)`, codex-rs/core/src/config/mod.rs);
#     among `-c` overrides of one key the last is applied last, so it wins.
#   · `-p <n>`, `-p<n>`, `-p=<n>`, `--profile <n>`, `--profile=<n>` select a
#     profile (#239; the spellings codex-cli 0.167.1 parses — it takes no
#     abbreviated `--prof`, and refuses the option given twice). Each comes
#     out as `profile=<n>`, or `profile?` for a name that cannot be read with
#     certainty; so does a `-c` override of the `profile` key or of anything
#     under `profiles`, which changes the layering itself. What a selection
#     does to the two values is adapter_burn_knobs_declared's to work out.
# A value this cannot read with certainty comes out as `model?` / `effort?`
# rather than as a guess. The argv itself is never touched.
adapter_burn_knobs_from_args() {
  local LC_ALL=C a kv key bare v has_kv has_p m_opt="" m_cfg="" e_cfg=""
  while [ "$#" -gt 0 ]; do
    a="$1"; shift; kv=""; has_kv=0; has_p=0
    case "$a" in
      --) break ;;
      -p|--profile) [ "$#" -ge 1 ] || break; v="$1"; has_p=1; shift
                   case "$v" in -*) v="" ;; esac ;;
      --profile=*) v="${a#--profile=}"; has_p=1 ;;
      -p=*)        v="${a#-p=}"; has_p=1 ;;
      -p?*)        v="${a#-p}"; has_p=1 ;;
      -m|--model)  [ "$#" -ge 1 ] || break; v="$1"; shift
                   case "$v" in ''|-*|*$_CODEX_CNTRL*) m_opt="?" ;; *) m_opt="=$v" ;; esac ;;
      --model=*|-m=*|-m?*)
                   case "$a" in --model=*) v="${a#--model=}" ;; -m=*) v="${a#-m=}" ;; *) v="${a#-m}" ;; esac
                   case "$v" in ''|*$_CODEX_CNTRL*) m_opt="?" ;; *) m_opt="=$v" ;; esac ;;
      -c|--config) [ "$#" -ge 1 ] || break; kv="$1"; has_kv=1; shift ;;
      --config=*)  kv="${a#--config=}"; has_kv=1 ;;
      -c=*)        kv="${a#-c=}"; has_kv=1 ;;
      -c?*)        kv="${a#-c}"; has_kv=1 ;;
    esac
    if [ "$has_p" -eq 1 ]; then
      # The name is a file name (<name>.config.toml) and a table key.
      case "$v" in ''|*/*|*$_CODEX_CNTRL*) printf 'profile?\n' ;; *) printf 'profile=%s\n' "$v" ;; esac
      continue
    fi
    [ "$has_kv" -eq 1 ] || continue
    case "$kv" in *=*) ;; *) continue ;; esac     # no `=`: codex rejects it
    key="${kv%%=*}"
    bare="$(_codex_override_key "$key")"
    case "$bare" in
      model|model_reasoning_effort) ;;
      profile|profiles|profiles.*) printf 'profile?\n'; continue ;;
      *) continue ;;
    esac
    # It IS an override of that setting. Its value is reported only when the
    # key needed nothing but plain trimming: what codex makes of a key that
    # had to be cleaned further (a quoted one, one behind a no-break space)
    # is not for this reader to decide, so that one reads as "cannot tell".
    # Plain means ASCII whitespace, by list: `[[:space:]]` here once trimmed
    # a no-break space on macOS and not on Linux, so the same argv was
    # `unknown` on one and a declared value on the other.
    _codex_trim "$key"; key="$_CODEX_TRIMMED"
    if [ "$bare" = "$key" ] && v="$(_codex_override_string "${kv#*=}")"; then v="=$v"; else v="?"; fi
    if [ "$bare" = model ]; then m_cfg="$v"; else e_cfg="$v"; fi
  done
  [ -n "$m_opt" ] || m_opt="$m_cfg"
  case "$m_opt" in '') ;; '?') printf 'model?\n' ;; *) printf 'model=%s\n' "${m_opt#=}" ;; esac
  case "$e_cfg" in '') ;; '?') printf 'effort?\n' ;; *) printf 'effort=%s\n' "${e_cfg#=}" ;; esac
  return 0
}

# _codex_config_root <config.toml> [<selection>...] -> what the ROOT table of
# the file declares: `model<TAB><v>` and `effort<TAB><v>` for root members
# `model` and `model_reasoning_effort` that are one-line strings, or one
# `note<TAB><why>` line when the file could not be read as TOML. The same key
# under a table (`[profiles.x]`, `[tui]`) is a different setting; text inside
# a multi-line string is text.
#
# With a profile selected (#239) the root table is no longer the whole answer.
# A selection is a <selection> argument — `=<name>` for each profile option
# adapter_burn_knobs_from_args read in the argv, `?` for one it could not
# read — or a root `profile` key in the file. Two more lines can then come
# out: `unknown<TAB>model|effort` for a value that is set somewhere but not
# certain, and one `why<TAB><sentence>` saying why. What is established, and
# from where:
#   · `codex exec --help` (codex-cli 0.167.1): `-p, --profile` "Layer
#     $CODEX_HOME/<name>.config.toml on top of the base user config". A layer
#     on top wins where it sets a key and lets the base show through where it
#     does not.
#   · That help says nothing about a root `profile` key or `[profiles.<name>]`
#     tables — the layering earlier releases documented, where the option and
#     the key both selected such a table — nor about which wins when an
#     option and the key name different profiles.
# So a value is reported (source `profile`) only when every layer codex could
# be applying leads to it: the documented one — the argv profile's
# <name>.config.toml over the root table — with no other selected layer
# (`[profiles.<name>]` for either name, the root key's <name>.config.toml)
# setting that key to anything else. Otherwise `unknown`. Also `unknown`: a
# name that cannot be read, a profile option given twice, a selected name
# that exists as neither a table nor a file, a layer that is not valid TOML
# or carries profile settings of its own, and a value that is not a one-line
# string.
#
# TOML is read by a TOML parser — python3's tomllib (3.11+) — not by matching
# lines: a line scan takes `model = "…"` inside a multi-line string for a
# setting and misses a quoted key. clikae needs no python anywhere else, so
# its absence must not break a burn: the profile then reads as undeclared and
# the burn says why. Never a guess. (-I: no user site, no PYTHON* variables.)
#
# Which python: `python3` is not always the newest one. On macOS it is the
# system's 3.9 while Homebrew installs `python3.13` beside it under that name
# only, so asking `python3` alone reported every codex profile there as
# undeclared. _codex_python prints the first of python3, python3.14 … 3.11 on
# PATH that can import tomllib, or nothing.
_codex_python() {
  local c
  for c in python3 python3.14 python3.13 python3.12 python3.11; do
    command -v "$c" >/dev/null 2>&1 || continue
    if "$c" -I -c 'import tomllib' >/dev/null 2>&1; then printf '%s' "$c"; return 0; fi
  done
  return 0
}

_codex_config_root() {
  local f="$1" out="" rc=0 py=""
  shift
  # No file and nothing selected: nothing is declared. A profile option alone
  # still names a layer file to read.
  [ -f "$f" ] || [ "$#" -gt 0 ] || return 0
  py="$(_codex_python)"
  if [ -z "$py" ]; then rc=127
  else
    out="$("$py" -I -c '
import os
import sys
try:
    import tomllib
except ImportError:
    sys.exit(4)

KEYS = (("model", "model"), ("model_reasoning_effort", "effort"))


def plain(v):
    return isinstance(v, str) and bool(v) and not any(ord(c) < 32 or ord(c) == 127 for c in v)


def load(path):
    with open(path, "rb") as fh:
        return tomllib.load(fh)


path, sels = sys.argv[1], sys.argv[2:]
try:
    root = load(path) if os.path.isfile(path) else {}
except (OSError, ValueError):
    sys.exit(3)

has_key = "profile" in root
if not sels and not has_key:
    # No profile selected: the root table is the answer.
    for key, name in KEYS:
        v = root.get(key)
        if plain(v):
            print(name + "\t" + v)
    sys.exit(0)

how = []
if sels:
    how.append("a profile option in the arguments after --")
if has_key:
    how.append("the profile key in config.toml")
how = " and ".join(how)


def say(reason):
    print("why\tcodex profile layering is selected by " + how + ", and " + reason
          + ", so clikae reports it as unknown rather than guessing.")


def give_up(reason):
    for _, name in KEYS:
        print("unknown\t" + name)
    say(reason)
    sys.exit(0)


def name_ok(n):
    return plain(n) and "/" not in n


argv_names = [s[1:] for s in sels if s.startswith("=")]
if len(argv_names) != len(sels) or len(argv_names) > 1:
    give_up("the profile it names cannot be read with certainty")
if not all(name_ok(n) for n in argv_names) or (has_key and not name_ok(root["profile"])):
    give_up("the profile it names cannot be read with certainty")

argv_name = argv_names[0] if argv_names else None
names = [argv_name] if argv_name is not None else []
if has_key and root["profile"] != argv_name:
    names.append(root["profile"])

tables = root.get("profiles", {})
if not isinstance(tables, dict):
    give_up("the profiles setting in config.toml is not a table")

# top: the one layer the help documents, <argv name>.config.toml.
# others: every other layer a selected name could bring in.
top, others = None, []
for n in names:
    found = False
    if n in tables:
        if not isinstance(tables[n], dict):
            give_up("profiles." + n + " in config.toml is not a table")
        others.append(tables[n])
        found = True
    layer_file = os.path.join(os.path.dirname(path), n + ".config.toml")
    if os.path.isfile(layer_file):
        try:
            layer = load(layer_file)
        except (OSError, ValueError):
            give_up(n + ".config.toml is not valid TOML (or could not be opened)")
        if "profile" in layer or "profiles" in layer:
            give_up(n + ".config.toml carries profile settings of its own")
        found = True
        if n == argv_name:
            top = layer
        else:
            others.append(layer)
    if not found:
        give_up("profile \"" + n + "\" is neither a [profiles." + n + "] table in config.toml nor a "
                + n + ".config.toml file")

unsure = []
for key, name in KEYS:
    v = top[key] if top is not None and key in top else root.get(key)
    if (v is None or plain(v)) and all(layer[key] == v for layer in others if key in layer):
        if v is not None:
            print(name + "\t" + v)
    else:
        print("unknown\t" + name)
        unsure.append(name)
if unsure:
    say("the layers codex could apply do not lead to one plain value")
' "$f" "$@" 2>/dev/null)" || rc=$?
  fi
  case "$rc" in
    0) [ -z "$out" ] || printf '%s\n' "$out" ;;
    3) printf 'note\t%s\n' "config.toml is not valid TOML (or could not be opened), so it declares nothing here; codex will say what is wrong with it." ;;
    *) printf 'note\t%s\n' "config.toml was not read: that needs python 3.11 or newer (for its TOML parser), and neither python3 nor python3.11 to python3.14 on PATH is one. Whatever the file declares is reported as undeclared, not guessed. Pass --model / --effort to name them." ;;
  esac
  return 0
}

# adapter_burn_knobs_declared <tank-dir> <model-in-use> [<selection>...] — the
# selections are the profile options the argv carries: `=<name>`, or `?`.
adapter_burn_knobs_declared() {
  local dir="$1" model="$2" kind val
  shift 2
  while IFS=$'\t' read -r kind val; do
    case "$kind" in
      model)   [ -n "$model" ] || printf 'model\tprofile\t%s\n' "$val" ;;
      effort)  printf 'effort\tprofile\t%s\n' "$val" ;;
      unknown) if [ "$val" != model ] || [ -z "$model" ]; then printf '%s\tunknown\tunknown\n' "$val"; fi ;;
      why)     printf 'note\t%s\tunknown\n' "$val" ;;
      note)    printf 'note\t%s\tany\n' "$val" ;;
    esac
  done < <(_codex_config_root "$dir/config.toml" "$@")
  return 0
}

# Optional hook: start a session seeded with an initial prompt (for
# `clikae handoff --to codex/<profile>`). Codex takes a positional prompt.
adapter_start_with_prompt() {
  local profile_dir="$1" prompt="$2"; shift 2
  CODEX_HOME="$profile_dir" exec codex "$prompt" "$@"
}

# Optional hook: the logged-in account label, shown by `clikae list` / `status`
# and the dashboard. With ChatGPT auth, codex stores identity in auth.json's
# `id_token` — a JWT whose base64url payload carries the account email. Decode
# with grep/sed/tr + base64 (no jq); API-key logins have no id_token, so they
# just yield nothing. Never propagate a no-match under the caller's `set -eo
# pipefail` (it would abort list/status) — always end at return 0.
adapter_account_label() {
  local f="$1/auth.json" idt payload decoded
  [ -f "$f" ] || return 0
  idt="$(grep -oE '"id_token"[[:space:]]*:[[:space:]]*"[^"]*"' "$f" 2>/dev/null \
        | head -n 1 | sed -E 's/.*"id_token"[[:space:]]*:[[:space:]]*"//; s/"$//')"
  [ -n "$idt" ] || return 0
  # JWT = header.payload.signature; the payload is base64url (no padding).
  payload="$(printf '%s' "$idt" | cut -d. -f2 | tr '_-' '/+')"
  [ -n "$payload" ] || return 0
  case $(( ${#payload} % 4 )) in 2) payload="$payload==" ;; 3) payload="$payload=" ;; esac
  # base64 -d (GNU + recent macOS) with a -D fallback for older BSD.
  decoded="$(printf '%s' "$payload" | base64 -d 2>/dev/null || printf '%s' "$payload" | base64 -D 2>/dev/null || true)"
  [ -n "$decoded" ] || return 0
  printf '%s' "$decoded" \
    | grep -oE '"email"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | head -n 1 | sed -E 's/.*:[[:space:]]*"//; s/"$//' || true
  return 0
}

# --- session continuity: surface codex sessions in the board's "Continue" list -
# Codex stores each session as a rollout JSONL under
#   CODEX_HOME/sessions/YYYY/MM/DD/rollout-<ISO-ts>-<uuid>.jsonl
# whose FIRST line is a `session_meta` carrying payload.id (the session UUID) and
# payload.cwd (the dir it ran in). Unlike claude, codex does NOT slug $PWD into
# the path — so we match on the recorded cwd. Filenames embed a sortable ISO
# timestamp, so a lexical reverse sort is newest-first. We read only line 1 per
# file to decide, keeping the board cheap.

_codex_sessions_dir() { printf '%s\n' "$1/sessions"; }

# _codex_meta_field <file> <field> — pull a string field from the session_meta
# (first line). Never abort the caller under `set -eo pipefail`.
_codex_meta_field() {
  if declare -F reading_cache_run >/dev/null; then
    reading_cache_run "codex-meta-$2" "$1" _codex_meta_uncached "$@"
  else
    _codex_meta_uncached "$@"
  fi
}

_codex_meta_uncached() {
  local first_line=""
  read -r first_line < "$1" 2>/dev/null || true
  if [[ "$first_line" == *'"'"$2"'"'* ]]; then
    local part="${first_line#*\"$2\":\"}"
    printf '%s\n' "${part%%\"*}"
  fi
}

# _codex_find_rollout <dir> <sid> — the rollout file for a session id (the uuid is
# the filename suffix), or empty.
_codex_find_rollout() {
  if [ "${_CLIKAE_BOARD:-0}" = 1 ]; then
    local f; f="$(board_find codex "$1" "$2" 2>/dev/null)" && [ -n "$f" ] && { printf '%s\n' "$f"; return 0; }
  fi
  local sdir; sdir="$(_codex_sessions_dir "$1")"
  [ -d "$sdir" ] || return 0
  find "$sdir" -type f -name "rollout-*-$2.jsonl" 2>/dev/null | head -n 1
}

# _codex_rollouts_for_cwd <dir> — rollout files under <dir> whose recorded cwd is
# $PWD, newest first. The compare is trailing-slash-insensitive on BOTH sides: a
# rollout written from a path with a trailing slash (or a $PWD that carries one)
# must still match, or the session silently vanishes from the board / can't resume.
# Same normalisation `live_dir_users` already applies (`${dir%/}`).
_codex_rollouts_for_cwd() {
  local sdir f want; sdir="$(_codex_sessions_dir "$1")"
  [ -d "$sdir" ] || return 0
  want="${PWD%/}"
  find "$sdir" -type f -name 'rollout-*.jsonl' 2>/dev/null | sort -r | while IFS= read -r f; do
    local rec; rec="$(_codex_meta_field "$f" cwd)"
    # #61 round-3 P1-1 audit: `if`, not `cmd && printf` — same shape as
    # profile_store.sh's enumerator. `adapter_transcript_path` below assigns
    # this function's own output through `$(… | head -n 1)`, which DOES trip
    # `set -e` when the oldest rollout walked (the last one `sort -r`
    # produces) belongs to a different cwd than $want, even though `head`
    # already got the one line it needed from an earlier, matching file —
    # confirmed by direct repro. Every current CALLER of
    # adapter_transcript_path already wraps it in `|| true`, so this was not
    # reaching a live abort, but the fix belongs at the source, not at every
    # future call site.
    if [ "${rec%/}" = "$want" ]; then
      printf '%s\n' "$f"
    fi
  done
  return 0
}

# Resume a codex session by id: `codex resume <uuid>` (verified via codex --help).
# Gates (with adapter_recent_sids) whether the board offers a "resume" affordance.
adapter_resume_args() {
  local sid="$1"
  [ -n "$sid" ] || return 1
  printf 'resume\n%s\n' "$sid"
}

# Optional hook: the inverse of adapter_resume_args — see claude.sh's twin for
# why switch.sh needs this (it replaces the old CLIKAE_LAUNCH_SID environment
# variable, which leaked into every session a tmux server born under it later
# spawned).
#
# adapter_new_session_args is deliberately left undefined here. `codex exec`
# has a `--session_id`/fork option, but it names a session to FORK FROM — it
# requires that session to already exist, which is a different lifecycle from
# handing a brand-new interactive session a caller-chosen id before it starts.
# codex exposed nothing usable for that at the version checked (0.153.4;
# `codex --help` itself hung in this sandbox rather than a real terminal, so
# this was confirmed by inspecting the binary's own strings, not a live run —
# worth re-checking against a real `codex --help` before trusting it further).
# A bare `clikae codex <tank>` keeps the tank-scoped guess (DESIGN-tmux.md
# Rule 2: an engine with no equivalent flag degrades honestly rather than
# pretending to be exact).
adapter_sid_from_args() {
  local prev="" a
  for a in "$@"; do
    if [ "$prev" = "resume" ]; then printf '%s' "$a"; return 0; fi
    prev="$a"
  done
  return 1
}

# Optional hook: the cwd codex's OWN argv carries, read back out of "$@" for
# `clikae burn`'s raw '-- <cmd...>' mode (#74 round-3 P1-1). Unlike
# --prompt/--prompt-file mode, which composes -C itself from add_dirs[0]
# (adapter_burn_flags above), a raw command's cwd is entirely the caller's:
# `clikae burn codex T -- exec -C /tmp -s workspace-write '…'` — the --help
# example at burn.sh:118 is exactly this shape. Recognises `-C <dir>`, the
# attached `-C<dir>` (codex's own arg parser accepts both, same convention
# git -C does), and the long alias `--cd <dir>`. Returns empty (rc 1) when
# none appear — codex then runs in $PWD like every other engine, and the
# caller (burn.sh) treats that as "no override" rather than guessing $PWD
# itself (an unresolved raw launch must match nothing, not something).
#
# R4 review P3-1: real codex 0.154.0 (clap) also accepts the `=`-joined long
# and short forms, `--cd=<dir>` and `-C=<dir>` — measured against the actual
# binary, not inferred. Without these two cases, `--cd=<dir>` fell all the
# way through to `return 1` (empty launch cwd, which the burn.sh P2-1 fix
# now correctly treats as "unknown" rather than misattributing), and
# `-C=<dir>` matched the looser `-C?*` case below and returned "=<dir>"
# verbatim — a value that can never equal a real cwd, so it silently never
# matched anything either. Both are handled explicitly now, ahead of the
# looser glob.
#
# #105 item 5: two more edge shapes fell through this contract's own "empty
# (rc 1) means no override" promise. `-C -s workspace-write` (`-C`'s value
# omitted, followed by another flag) returned the literal string "-s" as the
# dir — codex itself has no such value and would use $PWD, so this adapter
# must say "unknown" too, exactly like adapter_sid_from_args' sibling `-*)
# no value given` case in claude.sh. And an explicit empty value (`-C ''`,
# `--cd=`, `-C=`) returned rc 0 with empty output — a directory that IS ""
# is not a real cwd either, so it must be rc 1, not a success with nothing
# in it.
adapter_cwd_from_args() {
  local prev="" a val
  for a in "$@"; do
    if [ "$prev" = "-C" ] || [ "$prev" = "--cd" ]; then
      case "$a" in
        -*) : ;;                            # next token is itself a flag: no value given
        *)  [ -n "$a" ] && { printf '%s' "$a"; return 0; }
            return 1 ;;                      # an explicit empty value is not a real dir
      esac
    fi
    case "$a" in
      --cd=*) val="${a#--cd=}"; [ -n "$val" ] && { printf '%s' "$val"; return 0; }; return 1 ;;
      -C=*)   val="${a#-C=}";   [ -n "$val" ] && { printf '%s' "$val"; return 0; }; return 1 ;;
      -C?*)   val="${a#-C}";    [ -n "$val" ] && { printf '%s' "$val"; return 0; }; return 1 ;;
    esac
    prev="$a"
  done
  return 1
}

# This dir's most recent rollout under <dir> (for relay / handoff).
adapter_transcript_path() {
  local f; f="$(_codex_rollouts_for_cwd "$1" | head -n 1)"
  [ -n "$f" ] || return 1
  printf '%s\n' "$f"
}

# _CODEX_USER_MESSAGE_TYPE_RE / _CODEX_AGENT_MESSAGE_TYPE_RE — the anchors
# for "this line records something the human/the model actually typed",
# shared by adapter_title_for_file (below) and adapter_handoff_extract's
# event_msg scan, so nothing in this file disagrees with itself about what a
# codex event looks like (round-1 review P2-2). Codex writes a human-typed
# turn as an event_msg whose payload.type is "user_message" and a model
# reply as an event_msg whose payload.type is "agent_message" — both carry
# the text in "message". _CODEX_AGENT_MESSAGE_TYPE_RE is the SAME anchor
# lib/core/limit.sh already uses for this exact shape (limit.sh:322, whose
# comment at :275-293 says "confirmed against a real rollout"). Before
# round-2 review P2-1, the assistant branch below had its own, UNCONFIRMED
# response_item-only anchor instead of sharing this one — the same "no
# sibling backing this guess" bug round-1 P1-1 found in the user branch,
# just on the other role: a rollout that (like every other codex scanner in
# this repo) records replies as event_msg/agent_message showed as EMPTY
# here while limit.sh read the same file fine.
#
# ` *` (a literal space, starred), not `[ \t]*`/`[[:space:]]*`: `lib/core/
# limit.sh`'s whole codex family (:281, :322, :1160, :1183, and
# tests/bats/limit-codex-status.bats:215's "confirmed against a real
# rollout" fixture) matches a SPACED `"type": "user_message"`, so ` *`
# tolerates that idiom too — the SAME whitespace convention as every other
# codex scanner in the repo, not a fourth one (round-1 review P1-1).
# Round-3 review: that confirmation was against an older/other rollout,
# NOT what this machine's real files look like — the two real 0.154.0
# `codex_exec` rollouts on this box are COMPACT JSON (zero `"type": "`
# occurrences, all `"type":"`, no space after the colon). ` *` matches
# both forms either way, so behaviour is unaffected; this comment used to
# overstate the evidence as "every codex event on this machine does".
_CODEX_USER_MESSAGE_TYPE_RE='"type": *"user_message"'
_CODEX_AGENT_MESSAGE_TYPE_RE='"type": *"agent_message"'

# Optional hook (#33; round-1 P1-1/P2-2/P3-1 and round-2 P2-1/P2-2/P3-2/P3-3
# review fixes folded in): the transcript SHAPE belongs to the adapter.
# Prints one line per MESSAGE of <role> ("user"/"assistant") — several text
# parts in one message join with a space onto one line, unlike claude.sh's
# twin, which prints one line per text BLOCK instead (round-1 review P3-1;
# docs/adding-an-adapter.md spells out the difference) — text only, newest
# last — used by `clikae handoff`'s digest (lib/core/handoff.sh,
# _handoff_extract).
#
# A codex rollout can record the SAME turn in two different ways depending
# on how the session ran, and this hook reads the UNION of both rather than
# betting on one (round-2 review P2-1 for the assistant side; the user side
# already did this in round-1, for the injected-context reason below):
#
#   Shape A — event_msg (the UI event stream; limit.sh's whole codex family
#   — :281, :322, :1160, :1183 — reads ONLY this shape, "confirmed against a
#   real rollout"):
#     {"type":"event_msg","payload":{"type":"user_message","message":"…"}}
#     {"type":"event_msg","payload":{"type":"agent_message","message":"…"}}
#
#   Shape B — response_item (the OpenAI Responses API conversation state):
#     {"type":"response_item","payload":{"type":"message","role":"assistant",
#       "content":[{"type":"output_text","text":"…"}]}}
#     {"type":"response_item","payload":{"type":"message","role":"user",
#       "content":[{"type":"input_text","text":"…"}]}}
#
# `content` in shape B is an ARRAY of typed parts, so the claude-shaped
# `"role":"…","content":"…"` string anchor matches neither role — that was
# the original #33 bug. Round-2 review P3-3: the value scan below only pulls
# a part's "text" when it is immediately preceded by ITS OWN "type" field
# naming the part kind this role writes ("output_text" for assistant,
# "input_text" for user) — matching the field order in the shape shown
# above, the only order this repo has ever seen (no real rollout was
# available to confirm another order exists; see "what we didn't verify"
# below). A bare `"text": *"` key scan also lights up on a DIFFERENT part in
# the same array that merely happens to carry its own "text" key (a
# reasoning part, an image part's alt text, …), which would leak non-reply
# content into a brief meant for another vendor.
#
# USER shape B ALSO carries MACHINE-INJECTED context, not just what the
# human typed, e.g.
#   {"type":"response_item","payload":{"type":"message","role":"user",
#     "content":[{"type":"input_text","text":"<environment_context>cwd=…
#     </environment_context>"}]}}
#   {"type":"response_item","payload":{"type":"message","role":"user",
#     "content":[{"type":"input_text","text":"<user_instructions>AGENTS.md
#     contents here</user_instructions>"}]}}
# so `<environment_context>` / `<user_instructions>` are stripped
# defensively below regardless of which shape produced the line (round-1
# review P2-2) — belt-and-suspenders, the same spirit as claude's own four
# filters for role:user noise.
#
# awk, ONE pass over the whole file. Round-2 review P2-2: the previous
# version built each matched value with a character-by-character
# `seg = seg c` loop — O(1) per character on gawk, but O(line length) PER
# CHARACTER on mawk (Debian/Ubuntu's DEFAULT `awk` on a base image) and
# busybox awk, i.e. O(n²) overall: measured 95.9s for one 1.6 MB line on
# mawk vs 0.33s on gawk for the same input (400 kB was already 4.3s on mawk,
# 48s on busybox awk). `match(rest, /^([^"\\]|\\.)*/)` finds the WHOLE value
# (escapes included) in ONE call — RLENGTH is the value's length, so
# `substr()` lifts it in one shot, leaving nothing for mawk's string-concat
# cost to multiply. This is the same "value body" idiom claude.sh's
# assistant branch already uses via `grep -aoE`, just expressed for awk's
# `match()`. The fixed anchor/key patterns (event_re, role_re, part_keyre)
# stay literal strings either side of a single, non-nested ` *`/`, *` — no
# ReDoS risk, and no need for the index()/substr()-without-regex workaround
# a nested-star `[[ =~ ]]` pattern would need (see adapter_title_for_file
# above for why THAT trap matters for bash's own regex engine).
#
# Round-4 review P3-3 (#110): the shape-B branch used to walk the parts of a
# message by matching the next part key and then RE-SLICING the remainder
# (`rest = substr(rest, RLENGTH + 2)`) — one fresh copy of everything still
# to come, per part. That is O(parts x line length): the value scan itself
# was already linear (above), but the walk around it was not. Measured on
# one 1 MB message of ~4,400 parts: gawk 5.2s, busybox awk 4.0s, BWK
# 20250116 12.1s (mawk was the exception at 0.27s, its substr being cheap
# enough to hide it). `split($0, parts, part_keyre)` cuts the line on the
# part key ONCE, in one linear pass the awk does in C, and each element then
# STARTS with its own value body, so the same `match(…, /^([^"\\]|\\.)*/)`
# lifts it with no remainder-copying at all. Element 1 is whatever came
# before the first key (the envelope), hence the loop from 2. The join that
# follows it was quadratic for a SECOND reason — see the note on the binary
# merge at the loop body below. Same input after both: gawk 0.22s, busybox
# 0.15s, BWK 0.18s, mawk 0.11s, and doubling the part count now doubles the
# time instead of quadrupling it (at 8,800 parts: 20.1s/16.0s/48.8s before,
# 0.44s/0.37s/0.39s after). Byte-identical output at every size, on every
# one of the four. Real messages have a few parts, so this was never a
# user-visible hang — it is the kind of quadratic that waits for one
# pathological transcript.
#
# Escapes: only \n \t \" \\ are unescaped — the SAME subset the claude path
# has always unescaped, never \uXXXX (parity first; see handoff.sh's own
# comment on this — a \uXXXX decoder is a follow-up, not a regression, since
# grep/sed/awk alone can't safely decode one without jq/python).
#
# Silent failure is not allowed (round-1 review P1-1) — but round-2 review
# P3-2: a role with genuinely no turns yet (a brand-new tank the model
# hasn't replied to) is NOT a shape mismatch, and firing the same stderr
# line for both trained a reader to ignore it. So the diagnostic now fires
# only when SCANNED (a line structurally shaped like this role's turn, by
# EITHER shape's anchor) is > 0 while MATCHED (a value actually pulled out
# of one) stays 0 — that combination can only mean the anchors are looking
# at the wrong keys, not "there's nothing here yet" — and it says how many
# lines it saw, so the reader isn't left guessing which. Zero scanned lines
# stays silent. handoff.sh's _handoff_extract no longer swallows a hook's
# stderr (see its own comment), so a real diagnostic still reaches the user.
adapter_handoff_extract() {
  local t="$1" role="$2"
  [ -n "$t" ] && [ -f "$t" ] || return 0
  case "$role" in user|assistant) ;; *) return 0 ;; esac
  local event_re part_type out
  if [ "$role" = user ]; then
    event_re="$_CODEX_USER_MESSAGE_TYPE_RE"; part_type="input_text"
  else
    event_re="$_CODEX_AGENT_MESSAGE_TYPE_RE"; part_type="output_text"
  fi
  out="$(awk -v role="$role" -v event_re="$event_re" -v part_type="$part_type" '
    BEGIN {
      role_re = "\"role\": *\"" role "\""
      part_keyre = "\"type\": *\"" part_type "\", *\"text\": *\""
      kinds_re = "\"content_item_kinds\": *\\[[^]]*\\]"
      scanned = 0; matched = 0; have_prev = 0; prev = ""; kinds_skipped = 0
    }
    $0 ~ event_re {
      scanned++
      rest = $0; keyre = "\"message\": *\""
      if (match(rest, keyre)) {
        rest = substr(rest, RSTART + RLENGTH)
        if (match(rest, /^([^"\\]|\\.)*/)) {
          seg = substr(rest, 1, RLENGTH)
          # round-3 review P3-3: finding the key AND its (possibly empty)
          # value body is a MATCH regardless of whether the value itself is
          # "" — a legitimately empty agent_message is a shape that worked,
          # not a mismatch, so it must not starve `matched` and trigger the
          # loud line below. Only an EMPTY-STRING value is skipped from
          # print+dedup (nothing to show, nothing to compare against).
          matched++
          if (seg != "" && (!have_prev || seg != prev)) {
            print seg; prev = seg; have_prev = 1
          }
        }
      }
      next
    }
    $0 ~ /"type": *"response_item"/ && $0 ~ role_re {
      # round-3 review P2-1, metadata first: a real 0.154.0 rollout tags
      # every response_item with content_item_kinds, and a human-typed turn
      # is the ONLY one with a kind that starts with "user." (machine-
      # injected context — AGENTS.md dumps, environment_context, plugin
      # recommendations — never does). A line carrying this field and no
      # "user."-prefixed kind is skipped WHOLE, before scanned/matched even
      # see it — same "recognized and filtered, not a mismatch" spirit as
      # round-2 P3-2 below, not "the anchors are looking at the wrong keys".
      #
      # round-4 review P2-1: `has_kinds` records whether THIS line carried
      # content_item_kinds at all. When it did, kinds is authoritative — a
      # part that survives to the per-part loop below already passed the
      # "user."-prefix check above, so the per-part prefix filter (which
      # exists only to guess at rollouts with no metadata) must not run on
      # it. Without this, a human prompt that itself opens with a bare tag
      # (`<div>`, `<template>`, `<script setup>`, a Markdown `# ` heading)
      # was silently dropped even though content_item_kinds said "user.text".
      has_kinds = 0
      if (match($0, kinds_re)) {
        kinds = substr($0, RSTART, RLENGTH)
        if (kinds !~ /"user\./) { kinds_skipped++; next }
        has_kinds = 1
      }
      scanned++
      res = ""; have_part = 0; top = 0
      # round-4 review P3-3 (#110): one linear split on the part key instead
      # of match-then-re-slice-the-remainder; see the P3-3 note in the
      # comment above this function. parts[1] is the envelope before the
      # first key, so the values start at 2; split() clears the array itself,
      # so there is nothing to reset between lines.
      nparts = split($0, parts, part_keyre)
      for (i = 2; i <= nparts; i++) {
        if (!match(parts[i], /^([^"\\]|\\.)*/)) continue
        seg = substr(parts[i], 1, RLENGTH)
        have_part = 1
        # round-3 review P2-1, per-part fallback: parts USED to be joined
        # into one line BEFORE the line-anchored `<environment_context>`
        # filter below ever saw them, so a real rollout whose first part is
        # `<recommended_plugins>` and second is `# AGENTS.md instructions`
        # produced a joined line starting with the FIRST tag only — the
        # filter matched, but everything after the first part (the rest of
        # the injected content, and any real text) rode along, unfiltered.
        # Filtering PER PART before joining, here (not after), is the fix,
        # and it also covers a shape with no content_item_kinds field at
        # all (older/other rollouts) — the case the metadata check above
        # has no way to decide.
        #
        # round-4 review P2-1: this fallback is a GUESS for the no-metadata
        # case only — `!has_kinds` skips it entirely when content_item_kinds
        # already answered the question above, since a human `user.text`
        # part is never filtered by prefix. And even in the no-metadata
        # case, the pattern is narrowed from "any bracketed lowercase tag"
        # (which swallowed a human prompt pasting `<div>`, `<template>`,
        # `<script setup>`, `<table>`, …) to the closed set of injected
        # shapes this file documents by name: `<recommended_plugins>`,
        # `<environment_context>`, `<user_instructions>`,
        # `<permissions instructions>`, and the `# AGENTS.md instructions`
        # heading.
        if (!has_kinds && (seg ~ /^<(recommended_plugins|environment_context|user_instructions|permissions instructions)>/ || seg ~ /^# AGENTS\.md instructions/)) continue
        # round-4 review P3-3 (#110), the OTHER half: `res = res " " seg` per
        # kept part is quadratic too, and once split() made the walk linear it
        # was ALL that was left — measured, it was 0.64s of the 0.65s gawk
        # spent in the loop at 4,400 parts, and doubling the part count still
        # quadrupled the time.
        # So parts are merged pairwise instead, in a binary counter: acc[k]
        # holds 2^k already-merged parts, and pushing one merges upward while
        # the level below is occupied — total bytes copied O(n log n) rather
        # than O(n^2), with no awk extension (no gensub, no length(array), no
        # asort) and no per-part array bookkeeping to reset, since the drain
        # loop below empties every level it used.
        #
        # The merge treats "" as the IDENTITY (an empty part contributes no
        # separator), which is what makes pairwise merging legal at all: the
        # old left-to-right `res == "" ? seg : res " " seg` is NOT associative
        # — an empty part in the MIDDLE produced a double space, and merging
        # the same parts in a different order would not reproduce it. The
        # identity form is associative, and the only output it changes is
        # that double space, which no caller wanted.
        lvl = 0
        while (used[lvl]) {
          seg = (acc[lvl] == "" ? seg : (seg == "" ? acc[lvl] : acc[lvl] " " seg))
          acc[lvl] = ""; used[lvl] = 0; lvl++
        }
        acc[lvl] = seg; used[lvl] = 1
        if (lvl > top) top = lvl
      }
      # Drain high level (earliest parts) to low (latest) — at most log2(n)
      # pieces, so this last left-to-right join is O(n log n) at worst.
      for (lvl = top; lvl >= 0; lvl--) {
        if (!used[lvl]) continue
        res = (res == "" ? acc[lvl] : (acc[lvl] == "" ? res : res " " acc[lvl]))
        acc[lvl] = ""; used[lvl] = 0
      }
      # round-3 review P2-2: the event_msg and response_item rules above are
      # a UNION with no dedup, so a turn recorded in both shapes (a prior
      # report called this a "fallback", but the code is an unconditional
      # union) printed every prompt/note twice. Adjacent dedup (compare
      # only to the immediately PRECEDING printed line, shared across both
      # rules via one `prev`) fixes shape B2 (same turn, both shapes, back
      # to back) and leaves shape B1 (different turns, each in its own
      # shape) alone; the one-sentence trade-off: two turns with
      # byte-identical text that really ARE consecutive (the user typing
      # "continue" twice in a row) collapse into one line too — accepted,
      # since a handoff brief cares about what was said, not how many times.
      if (res != "" && (!have_prev || res != prev)) {
        print res; matched++; prev = res; have_prev = 1
      } else if (res == "" && have_part) {
        # round-4 review P2-1: at least one part matched the shape anchor —
        # the extractor worked — but the injected-tag filter above removed
        # every part (a turn that really is ALL machine-injected context,
        # with no human text alongside it). That is the filter doing its
        # job, not the anchors looking at the wrong keys, so it must not
        # starve `matched` and trigger the loud line at the bottom of this
        # script — same reasoning as the round-3 P3-3 empty-value fix above.
        matched++
      }
    }
    END {
      if (scanned > 0 && matched == 0) {
        printf "handoff: codex extractor scanned %d %s lines, matched 0\n", scanned, role > "/dev/stderr"
      } else if (scanned == 0 && matched == 0 && kinds_skipped > 0) {
        # round-4 review P3-2: content_item_kinds present but naming no
        # "user."-prefixed kind (an empty kinds array, or a future rollout
        # that renames the kind) skips the WHOLE line before scanned++ ever
        # runs, so the diagnostic above never fires — a real shape mismatch
        # went completely silent — the exact thing the "Silent failure is
        # not allowed" comment at :294 above rules out. This fires only when
        # EVERY candidate line for this role was filtered by kinds and
        # nothing was extracted by either shape (matched stays the true
        # union total, including the event_msg branch own count).
        printf "handoff: codex extractor found %d %s response_item line(s) but content_item_kinds named no \"user.\"-prefixed kind on any of them\n", kinds_skipped, role > "/dev/stderr"
      }
    }
  ' "$t" \
    | sed 's/\\n/ /g; s/\\t/ /g; s/\\"/"/g; s/\\\\/\\/g' \
    | grep -avE '^[[:space:]]*<(environment_context|user_instructions)' \
    | grep -av '^[[:space:]]*$' || true)"
  [ -n "$out" ] && printf '%s\n' "$out"
  return 0
}

# CHEAP recent sessions for the home board: "<epoch-mtime>\037<sid>", newest
# first, capped at [limit] (default 5), for sessions whose cwd is $PWD.
adapter_recent_sids() {
  if [ "${_CLIKAE_BOARD:-0}" = 1 ]; then
    # Snapshot first, live content-scan fallback only on a genuine miss — see
    # claude.sh's twin comment (2026-09-12 round-1 fix review, P1-1).
    local _bout; _bout="$(board_recent codex "$@")"
    if [ -n "$_bout" ]; then printf '%s\n' "$_bout"; return 0; fi
  fi
  local dir="$1" limit="${2:-5}" f sid mt
  # codex's this-dir set is content-matched (a rollout records $PWD in its body,
  # not its path — see _codex_rollouts_for_cwd), so the FILE LIST comes from there;
  # sessions_by_mtime (shared kernel) then stats+sorts it. Read the list into an
  # array line-by-line, never via unquoted word-splitting: tank names are
  # validated (no spaces) but $CLIKAE_HOME rides on $HOME, which ISN'T — a space
  # anywhere in the home path used to shred every path into fragments and
  # silently drop all codex sessions from the board.
  local -a rfiles=()
  while IFS= read -r f; do
    [ -n "$f" ] && rfiles+=("$f")
  done <<EOF
$(_codex_rollouts_for_cwd "$dir")
EOF
  [ "${#rfiles[@]}" -gt 0 ] || return 0
  # plain `read -r mt f` (NOT `IFS= read`) so "<mtime> <path>" splits into two.
  # 🔴 #34 round-2 P3-1: this tail used to be `sid="$( _codex_meta_field "$f" id )"`
  # — a fork AND a file read PER ROW, after the cut. That made the board's ask
  # width a real cost here (measured: 10 -> 200 rows ≈ +85 ms on a 1,000-rollout
  # tank), while home.sh's comment claimed "the widened ask is free" on the
  # strength of agy, the one engine with no such tail. The sid is in the NAME:
  # `rollout-<ts>-<uuid>.jsonl`, the same fact _codex_find_rollout has always
  # used to go the other way (sid -> file), read here through the one function
  # that owns the rule. A name that does not end in a uuid is not a shape codex
  # writes, so it falls back to the body read rather than guessing.
  # 🔴 #113: "ends in a uuid" means HEX in the 8-4-4-4-12 shape
  # ($_CODEX_UUID_GLOB), not "dashes in the right columns" — the old
  # `????????-????-…` accepted `rollout-…-notauuid-zzzz-zzzz-zzzz-zzzzzzzzzzzz`
  # and handed the board a sid no session has. Pinned by a counter-specimen in
  # tests/bats/adapters/codex.bats.
  sessions_by_mtime "${rfiles[@]}" | head -n "$limit" | while read -r mt f; do
    [ -f "$f" ] || continue
    _codex_sid_from_path "$f"; sid="$_CODEX_SID"
    # shellcheck disable=SC2254  # the pattern IS the variable, unquoted on purpose
    case "$sid" in
      $_CODEX_UUID_GLOB) : ;;
      *) sid="$(_codex_meta_field "$f" id)" ;;
    esac
    [ -n "$sid" ] || continue
    printf '%s\037%s\n' "$mt" "$sid"
  done
}

# Optional hook (#153): interactive / headless / unknown — see
# antigravity.sh's twin for the contract. Everything read here is session_meta
# (the rollout's first line), never the conversation's text.
#
# 🔴 A SUBAGENT THREAD IS ASKED FIRST, AND ORIGINATOR CANNOT ANSWER IT. The
# TUI's own multi-agent feature writes each thread it spawns as a rollout of
# its own, in the same store, with the parent's cwd and the PARENT'S
# originator. Measured on a real tank (78 rollouts, codex 0.154–0.160,
# 2026-10-02):
#
#   originator   thread_source   source                    count
#   codex_exec   user            "exec"                       69
#   codex-tui    subagent        {"subagent":{…}}              8
#   codex-tui    user            "vscode"                      1
#
# Read by originator alone, those 8 were "interactive" and filled the Continue
# list with their parent's briefs. A thread is a subagent when EITHER holds,
# and both are checked — the same shape as agy's twin, so that a release which
# renames one of them is still caught by the other:
#   - `"thread_source":"subagent"`, or
#   - `source` is an OBJECT whose first key is `subagent` (a session a person
#     or `codex exec` started has a string there).
# `parent_thread_id` is on all 8 too and is deliberately NOT a signal: nothing
# measured says a person's own fork does not carry one, and hiding a
# conversation someone opened is the worse mistake.
#
# These are matched as bytes on the raw line, which is safe because the line is
# JSON: inside any string value (base_instructions is 22 KB of prose, and cwd
# is whatever the person named a directory) every quote is escaped, so
# `"thread_source":"subagent"` with bare quotes can only be structure. Pinned
# by a counter-specimen in tests/bats/adapters/codex.bats.
#
# Then "originator": "codex_exec" is `codex exec` — headless, what `clikae
# burn` runs — and "codex-tui" is the interactive TUI. Anything
# else, or no originator at all, is `unknown` and stays on the board.
adapter_session_mode() {
  local dir="$1" sid="$2" f
  f="$(_codex_find_rollout "$dir" "$sid")"
  if [ -z "$sid" ] || [ -z "$f" ] || [ ! -f "$f" ]; then printf 'unknown'; return 2; fi
  if declare -F reading_cache_run >/dev/null; then
    reading_cache_run codex-mode "$f" _codex_mode_uncached "$f"
  else
    _codex_mode_uncached "$f"
  fi
}

_codex_mode_uncached() {
  local LC_ALL=C
  local first_line="" o=""
  local sub_re='"thread_source": *"subagent"|"source": *\{ *"subagent" *:'
  local org_re='"originator": *"([^"]*)"'
  read -r first_line < "$1" 2>/dev/null || true
  if [[ "$first_line" =~ $sub_re ]]; then printf 'headless'; return 1; fi
  [[ "$first_line" =~ $org_re ]] && o="${BASH_REMATCH[1]}"
  case "$o" in
    codex_exec) printf 'headless';    return 1 ;;
    codex-tui)  printf 'interactive'; return 0 ;;
  esac
  printf 'unknown'; return 0
}

# A session's title for the board: codex records the user's prompt as an event_msg
# with payload.type "user_message" carrying "message". Take the first, flatten
# escapes/whitespace (no jq). Empty → the board shows the age instead.
adapter_session_title() {
  local dir="$1" sid="$2" f
  [ -n "$sid" ] || return 0
  f="$(_codex_find_rollout "$dir" "$sid")"
  adapter_title_for_file "$f"
}

# Optional hook: title straight from a rollout FILE (see claude.sh's twin for
# why: cross-project listings can't derive the path from $PWD). Escape-aware
# =~ extraction — the old ${line%%\"*} surgery truncated at an internal \".
# No customTitle-equivalent here: codex's rollout format has no user-rename
# event to prefer (checked 2026-07-12 alongside claude.sh's customTitle fix;
# nothing invented — first user_message stays the only title source).
#
# Anchors on _CODEX_USER_MESSAGE_TYPE_RE, the SAME regex
# adapter_handoff_extract's "user" branch uses above — one model of "what a
# codex human prompt looks like" shared by both (round-1 review P2-2), not
# two independent guesses. Bounded to the first 100 lines, so the
# `[[ =~ ]]` nested-star risk that pushed the whole-file extractor onto
# awk/index()/substr() doesn't apply here.
adapter_title_for_file() {
  if declare -F reading_cache_run >/dev/null; then
    reading_cache_run codex-title "$1" _codex_title_uncached "$@"
  else
    _codex_title_uncached "$@"
  fi
}

_codex_title_uncached() {
  local f="$1"
  [ -n "$f" ] && [ -f "$f" ] || return 0

  local re_msg='"message"[[:space:]]*:[[:space:]]*"(([^"\]|\\.)*)"'
  local line_in idx_in=0 max_lines_in=100 title_in=""
  while IFS= read -r line_in; do
    idx_in=$((idx_in + 1))
    [ "$idx_in" -gt "$max_lines_in" ] && break
    if [[ "$line_in" =~ $_CODEX_USER_MESSAGE_TYPE_RE ]] && [[ $line_in =~ $re_msg ]]; then
      title_in="${BASH_REMATCH[1]}"
      break
    fi
  done < "$f" 2>/dev/null

  [ -n "$title_in" ] || title_in="(no preview)"
  title_in="${title_in//\\n/ }"
  title_in="${title_in//\\t/ }"
  title_in="${title_in//\\\"/\"}"
  printf '%s' "$title_in"
}

adapter_find_session() {
  _codex_find_rollout "$1" "$2"
}

adapter_session_cwd() {
  _codex_meta_field "$1" cwd
}

# Optional hook: the canonical session id for a rollout PATH — see claude.sh's
# twin for why this exists (#74 round-1 P1-1). codex's filename is
# `rollout-<ISO-ts-with-dashes-for-colons>-<uuid>.jsonl`: a v4 uuid embeds
# hyphens of its own (8-4-4-4-12), so a naive "everything after the last
# hyphen" (the picker's old shape, resume.sh's `_resume_session_fields`) kept
# only the UUID'S OWN LAST SEGMENT, not the whole id — it never matched what
# burn actually recorded (which reads payload.id from the file body, the
# correct value). A codex uuid is always exactly 36 characters;
# `_clean_session_is_live` (clean.sh) already trusted exactly this fact for
# its live-session guard ("ps only ever shows the bare uuid... keep only its
# trailing 36") — same fact, now the one place every caller reads it from,
# string-only (no file read) so this stays cheap in a per-session scan.
adapter_sid_canonical() {
  _codex_sid_from_path "$1"
  printf '%s' "$_CODEX_SID"
}

# _codex_sid_from_path <rollout-path> -> sets $_CODEX_SID. The same rule as
# adapter_sid_canonical above, in its no-subshell form: adapter_recent_sids runs
# it once per row and a `$( … )` there is a fork per row. `return 0` is not
# decoration — the last command is a test, so without it this function would
# hand its caller rc=1 whenever the name is exactly 36 characters, and THAT is
# the shape `set -e` actually kills (a failing test as a function's last
# command), not the `[ … ] && cmd` an earlier comment blamed.
# A uuid, as a `case` glob: 8-4-4-4-12 HEX digits. Explicit digit lists, not
# `[0-9a-f]` ranges, so no locale's collation order can widen it.
_CODEX_HX='[0123456789abcdefABCDEF]'
_CODEX_UUID_GLOB="$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX-$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX-$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX-$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX-$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX$_CODEX_HX"

_codex_sid_from_path() {
  _CODEX_SID="${1##*/}"; _CODEX_SID="${_CODEX_SID%.jsonl}"
  if [ "${#_CODEX_SID}" -gt 36 ]; then
    _CODEX_SID="${_CODEX_SID:$(( ${#_CODEX_SID} - 36 ))}"
  fi
  return 0
}

# Optional hook: EVERY transcript path under this profile dir — no cwd
# filter, no limit, no per-file reads. Used by `clikae burn`'s before/after
# snapshot (#74 P1-2): the session THIS run produced is whichever rollout
# exists after launch that did not exist before — a proven attribution, unlike
# the old "newest transcript with mtime >= attempt start" heuristic, which
# happily picked up a HUMAN's concurrent session in the same tank (R1-P1-2).
adapter_all_transcripts() {
  find "$1/sessions" -type f -name 'rollout-*.jsonl' 2>/dev/null
}

# Same raw two-window status evidence used by limit_codex_status — scanning
# rollouts modified in the last 7 days (`_limit_codex_rate_limits`'s
# `-mmin -10080`; see docs/DESIGN-board-fuel-dots.md's Vendor usage cache
# section). P2-4 (round-1 review): this is NOT a live vendor call — no
# `codex` process runs here, ever — so it is honestly `source:"transcript"`,
# never `"vendor"` (the old code claimed vendor regardless, and #72's own
# acceptance criteria named "transcript" as a real, reachable value that
# nothing in the repo ever produced). `cached_at` is set from the winning
# event's OWN timestamp (the 7th field _limit_codex_rate_limits now
# returns), not "now" — usage_read only falls back to "now" when a reading
# carries no usable event time of its own, so a week-old rollout is never
# stamped as freshly read.
# Shared by rollout and app-server readings. Input: an array of
# {rl: <rate_limits>, at: <event epoch or null>}, oldest first (the probe
# passes one). A side is classified by its own duration only: up to 360
# minutes is the 5-hour slot, anything longer the weekly slot (a free plan's
# single 30-day window reads as weekly). A slot whose length is not the usual
# 300 or 10080 minutes also reports it (`window_window_minutes` /
# `weekly_window_minutes`, e.g. 43200). A missing, zero, negative or
# nonnumeric duration is unreadable, never positional, and an event made
# only of such sides never wins.
#
# Each slot comes from the newest event in the look-back that has that
# window with a readable percentage (codex sometimes writes one event that
# omits a window the plan has, then a complete one seconds later). Only
# events with the newest event's limit_id and plan_type count, so a plan
# change is not mixed with the plan before it. `*_absent: true` is claimed
# only when no event in the look-back has that window at all, at least one
# of them is complete (both sides present and each null or classified), and
# the plan is not plus, which always has both. `event_epoch` is the oldest
# event a reported number came from, so the age never flatters a number.
_CODEX_USAGE_WINDOWS_JQ='
  def windows($duration; $used; $reset):
    def class:
      if type != "object" then null
      elif (.[$duration]|type) != "number" then null
      elif .[$duration] <= 0 then null
      elif .[$duration] <= 360 then "window" else "weekly" end;
    def pct: if type == "number" and . >= 0 and . <= 100 then . else null end;
    def stamp: if type == "number" then (try todateiso8601 catch null) else null end;
    def complete: type == "object" and has("primary") and has("secondary") and
      ([.primary,.secondary] | all(. == null or class != null));
    (map(select((.rl|type) == "object"))) as $all |
    ($all[-1].rl // {}) as $last |
    [ $all[] | select(.rl.limit_id == $last.limit_id and .rl.plan_type == $last.plan_type) ] as $evs |
    [ $evs[] | .at as $at | .rl | [.primary,.secondary][] | select(class != null) |
      {c:class, m:.[$duration], pct:(.[$used]|pct), reset:(.[$reset]|stamp), at:$at} ] as $sides |
    def pick($c): [ $sides[] | select(.c == $c and .pct != null) ] | last;
    def seen($c): any($sides[]; .c == $c);
    pick("window") as $w | pick("weekly") as $k |
    (($w != null or $k != null) and ($last.plan_type != "plus") and
      any($evs[]; .rl | complete)) as $may_absent |
    {window_pct:$w.pct, weekly_pct:$k.pct,
     window_resets_at:$w.reset, weekly_resets_at:$k.reset}
    + (if $w != null and $w.m != 300 then {window_window_minutes:$w.m} else {} end)
    + (if $k != null and $k.m != 10080 then {weekly_window_minutes:$k.m} else {} end)
    + (if $may_absent and (seen("window")|not) then {window_absent:true} else {} end)
    + (if $may_absent and (seen("weekly")|not) then {weekly_absent:true} else {} end)
    + {event_epoch:([$w.at, $k.at] | map(numbers) | min)};
'

# A rollout with no readable window (every side unreadable or zero-length)
# falls through to the app-server probe, as a rollout with no event does.
adapter_usage() {
  local events reading
  if events="$(_limit_codex_rate_limits "$1" --event 2>/dev/null)" &&
     reading="$(printf '%s\n' "$events" | jq -sc "$_CODEX_USAGE_WINDOWS_JQ"'
       map({rl:.payload.rate_limits, at:(.timestamp |
         if type == "string" then (sub("\\.[0-9]+"; "") | sub("[+-]00:00$"; "Z") | try fromdateiso8601 catch null) else null end)}) |
       windows("window_minutes"; "used_percent"; "resets_at") |
       select(.window_pct != null or .weekly_pct != null) |
       . + {source:"transcript"}' 2>/dev/null)" && [ -n "$reading" ]; then
    printf '%s\n' "$reading"; return 0
  fi
  _codex_usage_probe "$1"
}

# #149: the per-tank LIVE reading codex itself exposes. `codex app-server`
# (0.154, experimental) answers the JSON-RPC request `account/rateLimits/read`
# with the same primary/secondary windows a rollout's `rate_limits` carries,
# for the login under CODEX_HOME — no turn is spent, no model is called.
# Consulted only when the rollout store holds no reading (a tank idle for 7
# days), so a busy tank still pays nothing. Bounded twice: the stdin writer
# gives up after ~10s, and the process itself is capped by
# _CODEX_USAGE_PROBE_SEC. stdin has to stay open until the answer is written
# — app-server exits without replying the moment stdin closes (measured).
# CLIKAE_CODEX_USAGE_PROBE=0 turns it off (the test suite's default: no test
# may reach a vendor). Each window lands in the slot its own duration names
# (_CODEX_USAGE_WINDOWS_JQ above): up to 6h is the session window, anything
# longer is the weekly slot (a free plan's single 30-day window reads as
# weekly, with window_pct null and weekly_window_minutes 43200).
# Nothing from the response but four numbers is ever printed; on any failure
# the caller sees rc=1 and a fixed reason word, never the process's output.
_CODEX_USAGE_PROBE_SEC=15
_codex_usage_probe() {
  local dir="$1" out tbin="" rc=0
  [ "${CLIKAE_CODEX_USAGE_PROBE:-1}" != 0 ] || return 1
  command -v codex >/dev/null 2>&1 || return 1
  [ -d "$dir" ] || return 1
  out="$(mktemp "${TMPDIR:-/tmp}/clikae-codex-usage.XXXXXX")" || return 1
  declare -F _burn_timeout_bin >/dev/null && tbin="$(_burn_timeout_bin 2>/dev/null)"
  {
    printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"clikae","version":"0"}}}' \
      '{"jsonrpc":"2.0","method":"initialized"}' \
      '{"jsonrpc":"2.0","id":2,"method":"account/rateLimits/read"}'
    local i=0
    while [ "$i" -lt 100 ] && ! grep -q '"id":2' "$out" 2>/dev/null; do sleep 0.1; i=$((i + 1)); done
  } | case "$tbin" in
        timeout|gtimeout) CODEX_HOME="$dir" "$tbin" "$_CODEX_USAGE_PROBE_SEC" codex app-server ;;
        perl) CODEX_HOME="$dir" perl -e 'alarm shift; exec @ARGV or exit 127' "$_CODEX_USAGE_PROBE_SEC" codex app-server ;;
        *) CODEX_HOME="$dir" codex app-server ;;
      esac > "$out" 2>/dev/null || rc=$?
  : "$rc"
  local reading
  reading="$(jq -c "$_CODEX_USAGE_WINDOWS_JQ"'
    select(type == "object" and .id == 2) | .result.rateLimits // empty |
    [{rl:., at:null}] | windows("windowDurationMins"; "usedPercent"; "resetsAt") |
    select(.window_pct != null or .weekly_pct != null) |
    del(.event_epoch) | . + {source:"vendor"}' "$out" 2>/dev/null | head -n 1)"
  local answered=0
  grep -q '"id":2' "$out" 2>/dev/null && answered=1
  rm -f "$out"
  if [ -n "$reading" ]; then printf '%s\n' "$reading"; return 0; fi
  if [ "$answered" = 1 ]; then printf '%s\n' '{"reason":"unparseable"}'
  else printf '%s\n' '{"reason":"network"}'; fi
  return 1
}

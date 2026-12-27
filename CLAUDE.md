# CLAUDE.md

Guidance for Claude Code when working in this repository.

## Overview

CC CleanLine is a Bash-based status line for Claude Code. It reads the
statusline JSON Claude Code pipes on stdin, formats a 2- to 5-line
status line, and prints it to stdout. The whole thing is plain shell —
no Node, no Python, no daemon.

Two design choices drive the rest:

1. **Consume native JSON fields directly.** Anything Claude Code already
   exposes (`context_window.*`, `cost.total_cost_usd`,
   `rate_limits.five_hour.*`, `worktree.*`, `output_style.name`,
   `vim.mode`, `pr.*`, `effort.level`) is read straight from stdin —
   never recomputed from the `.jsonl` transcript or third-party tools.
2. **Adaptive output.** Lines 1–2 are always rendered. Lines 3 (5h limit
   / cost), 4 (worktree) and 5 (style / vim / PR) appear only when the
   underlying fields are populated, so the status line stays quiet when
   there's nothing to say. Line 4 and the PR in line 5 are opt-in. Absent fields reach the modules as empty
   strings, never as `0` — a missing `rate_limits` must not read "Low".

## Commands

```bash
./cc-cleanline.sh < tests/fixtures/opus-5-6-basic.json   # smoke test
bats --recursive tests/                                  # full bats suite
bats tests/unit/model-detection.bats                     # one suite
BATS_UPDATE_SNAPSHOTS=1 bats tests/integration/          # refresh snapshots
shellcheck $(git ls-files '*.sh' '*.bash')               # static analysis
./happy-mode-tools.sh test                               # happy-mode bats wrapper
./happy-mode-tools.sh enable | disable                   # toggle easter eggs
```

For deterministic testing the script honours two env vars:

- `CC_CLEANLINE_MOCK_NOW=<unix-epoch>` — pins `date +%s` for the
  reset-countdown math.
- `CC_CLEANLINE_MOCK_HHMM=<HHMM>` — pins the wall-clock used by
  happy-mode time triggers.

## Architecture

```
cc-cleanline.sh            # orchestration: jq once, dispatch, print
cc-cleanline.config.sh     # defaults (overridable via .local file)

lib/                       # display modules
  git-status.sh            # branch / detached HEAD + change counts
  model-detection.sh       # model.id pattern → display/icon/color
  context-display.sh       # token count + window %
  usage-tracking.sh        # cost + 5h / weekly limit + reset countdown
  extras-display.sh        # worktree / output style / vim / PR
  cache-display.sh         # hint when the prompt cache has expired
  display-formatter.sh     # adaptive 2-5 line composer
  happy-mode-integration.sh# bridge: caller-globals → engine ctx

happy-mode/                # easter eggs (opt-in)
  engine.sh                # cooldown, triggers, achievements
  rainbow.sh               # rainbow_text utility (also used by git-status)
  content/                 # *.txt files — editable without code changes

tests/                     # bats + fixtures + snapshots
  fixtures/*.json
  unit/*.bats
  happy-mode/*.bats
  integration/end-to-end.bats
  snapshots/*.txt
  helpers.bash
```

## Module contract

Every `lib/*.sh` formatter follows the same convention:

- Stateless function call with explicit arguments.
- Returns a single string of the form `text|color` on stdout. A blank
  string means "this segment has no data — skip it."
- No direct JSON parsing inside modules. `cc-cleanline.sh` parses once
  (one `jq` call into 25 line-based shell variables) and passes the
  values in.

`output_status_line` in `lib/display-formatter.sh` takes the rendered
segments in a fixed positional order and drops empty ones — that's the
whole adaptive-layout logic.

## Key implementation notes

- **Model-ID matching uses end-anchored case patterns** (`*opus-5`,
  not `*opus-5*`) after stripping `[1m]` and date suffixes (`-YYYYMMDD`,
  Vertex AI `@YYYYMMDD`). This keeps `opus-5-5` and `fable-5-1` out of
  the legacy major-only entries (`*opus-5`, `*fable-5`) and stops a
  hypothetical `opus-5-50` from matching `*opus-5-5` — so entry order
  within a family never decides the match. See `lib/model-detection.sh`
  and its regression guards in `tests/unit/model-detection.bats`.
- **`[1m]` is a context-window suffix, not a separate model.** Strip
  it, set `is_1m`, render the `¹ᴹ` badge — but otherwise treat the
  model identically (same colour, same legacy status).
- **The context percentage is `context_window.used_percentage`.** Since
  Claude Code 2.1.336 it counts against the auto-compact window (400k by
  default on current 1M models), not the full window. Only when the field
  is missing or `null` do we compute it from `context_window_size`.
- **`jq` output is line-based, not TSV.** `IFS=$'\t' read -r` collapses
  consecutive tabs and silently shifts fields when one is empty
  (classic Bash gotcha). We use a `while IFS= read -r line; do
  fields+=("$line"); done` loop to preserve empty values.
- **`prompt_cache.warm` is only read when `caching_observed` is true.**
  Without caching, `warm` is always `false` and the hint would never go
  away. jq's `//` also treats `false` as missing, hence the `if`.
- **`HAPPY_MODE` and friends use `${VAR:-default}` in
  `cc-cleanline.config.sh`** so env vars take precedence — important
  for tests, CI, and ad-hoc debugging.
- **The weekly limit stays hidden below `WEEKLY_LIMIT_THRESHOLD`**
  (75 %). Below it, the segment is empty by design, not missing data.
- **macOS ships Bash 3.2** for licence reasons; the codebase avoids
  `mapfile`/`readarray` and other Bash-4-only features.

## Happy Mode

Off by default. When `HAPPY_MODE=true` (or `=test` for high-probability
debugging mode), `lib/happy-mode-integration.sh` collects caller globals
(`worktree_name`, `effort_level`, `exceeds_200k`, `rate_limit_5h_pct`,
`output_style_name`) and exports them as `HAPPY_CTX_*` env vars; the
engine matches them against achievement conditions defined declaratively
in `happy-mode/content/achievements.txt`.

State lives under `$XDG_CACHE_HOME/cc-cleanline/`:
- `cooldown` — Unix epoch of the last surprise (15-min default cooldown).
- `achievements` — list of earned achievement IDs (idempotent).

Adding new content does **not** require code changes:

- New quote → append a line to `happy-mode/content/matrix.txt` or
  `fortunes.txt`.
- New time trigger → append `HHMM|Message` to `time-triggers.txt`.
- New achievement → append `id|condition|message` to
  `achievements.txt`. Conditions handled today: `always`, `night_owl`,
  `in_worktree`, `effort_max`, `context_1m`, `long_session`,
  `plan_mode`. New conditions go in `_happy_check_condition` in
  `happy-mode/engine.sh`.

## Test-fixture conventions

Fixtures in `tests/fixtures/` use `MOCK_NOW = 1748269800`
(2025-05-26 14:30:00 UTC) as their "now"; `resets_at` values are
chosen relative to that timestamp so countdown tests are stable.

End-to-end snapshot tests run the script in an empty tmpdir (no git
repo) so the git segment renders the static "no git repository" string
and snapshots stay deterministic.

## Known limitations

- Bedrock InvokeModel IDs with a version suffix
  (`anthropic.claude-haiku-4-5-20251001-v1:0`) are not normalised. They
  fall through to the unknown-model case and render with
  `model.display_name`. Dateless Bedrock IDs (`anthropic.claude-opus-5-5`,
  also behind `us.` / `global.` prefixes) and Vertex AI IDs — including
  dated ones like `claude-haiku-4-5@20251001` — are recognised.
- Tags / branch-prefixed worktrees from non-Claude tooling aren't
  treated specially — they get the 🌿 marker in line 1 (through
  `workspace.git_worktree`), but the opt-in worktree line only renders
  when `worktree.name` is populated by Claude Code.
- Happy Mode's `git log --since='30 seconds ago'` commit detector
  requires that the cwd is inside a git repo at status-line execution
  time. In bare directories the trigger silently downgrades to the
  generic `status` context.

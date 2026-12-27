<p align="center">
  <img src="assets/cover.webp" alt="CC CleanLine: the status line for Claude Code, shown below a terminal prompt with git branch, model, context usage, 5h limit and session cost" width="100%">
</p>

```
   ____ ____    ____ _                 _     _
  / ___/ ___|  / ___| | ___  __ _ _ __ | |   (_)_ __   ___
 | |  | |     | |   | |/ _ \/ _` | '_ \| |   | | '_ \ / _ \
 | |__| |___  | |___| |  __/ (_| | | | | |___| | | | |  __/
  \____\____|  \____|_|\___|\__,_|_| |_|_____|_|_| |_|\___|
```

# CC CleanLine: the status line for Claude Code

CC CleanLine shows what you need while you work: git branch, model,
context usage, 5-hour limit and session cost. Output style and Vim mode
get their own line, and only when there is something to show. Worktree
details and PR status can be switched on.

It is a set of small Bash modules, with no Node, no Python and no
background process, built to read Claude Code's native statusline JSON
directly (`context_window.*`, `cost.*`, `rate_limits.*`, `worktree.*`,
`output_style.*`, `vim.*`, `pr.*`, `effort.level`) and to recognise the
current model line-up: **Fable 5.2**, **Opus 5.6** (incl. `[1m]` context),
**Sonnet 5.6**, **Haiku 5.5**, plus legacy markers for everything older
and a dark-grey tint for deprecated models.

## What the status line looks like

Lines 1 and 2 are always there; line 3 and the optional lines 4 and 5
appear only when the underlying data is present.

```
● git branch main (+15/-3) ▶ ./cc-cleanline
★ Opus 5.6 ¹ᴹ ★★★★ 142.3k · 36% ⏱ Reset 2h 43m
  ● 5h Limit: Medium · $1.23 session
⚙ style: Explanatory · vim: INSERT
```

The brackets in line 1 hold staged, unstaged and new files
(`+15/-3, 2 new`). Outside a branch, e.g. during a rebase, the line reads
`git detached @ 1a2b3c4`.

- **Line 1** — git status + cwd
- **Line 2** — model (icon, name, `¹ᴹ` if 1M context, 4-star effort meter) + token usage + reset countdown.
  The percentage is Claude Code's own and counts against the auto-compact
  window, as `/context` does: orange from 80 %, red from 90 %
- **Line 3** — 5h rate-limit bucket + session cost; each part is left out
  while Claude Code reports no data for it, and the weekly limit joins in
  only from 75 % on: `Week: 82% (2d 4h)` (`rate_limits` exists only for
  claude.ai subscribers, after the first API response)
- **Line 4** *(off by default)* — worktree name + branch when inside a Claude
  Code worktree. Without it, a 🌿 behind the branch in line 1 marks any
  linked worktree
- **Line 5** *(optional)* — output style + Vim mode, in any combination. The PR
  number and state are off by default, because Claude Code's footer already
  links the pull request

After a long break line 2 can add `❄ cache cold`: the prompt cache has
expired, so your next message re-processes the whole conversation. Starting
fresh with `/clear` may be cheaper than carrying on. The hint needs Claude
Code 2.1.251 or later and shows from 50k tokens on.

## Install

Requires `bash`, `jq`, and (optionally) `git`. macOS + Linux supported.

```bash
git clone https://github.com/<your-fork>/cc-cleanline.git ~/.cc-cleanline
chmod +x ~/.cc-cleanline/cc-cleanline.sh
```

Then point Claude Code at it in `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.cc-cleanline/cc-cleanline.sh",
    "padding": 1,
    "refreshInterval": 5
  }
}
```

Restart Claude Code (or `/exit`) and the status line will appear.

## Model support

| Pattern (`model.id`)           | Display       | Marker  | Notes                                  |
| ------------------------------ | ------------- | ------- | -------------------------------------- |
| `claude-fable-5-2`             | `✦ Fable 5.2` |         | current top tier; lavender             |
| `claude-fable-5-1`             | `✦ Fable 5.1` | legacy  | dimmed lavender                        |
| `claude-fable-5`               | `✦ Fable 5`   | legacy  |                                        |
| `claude-opus-5-6`              | `★ Opus 5.6`  |         | current                                |
| `claude-opus-5-6[1m]`          | `★ Opus 5.6 ¹ᴹ` | `¹ᴹ`  | 1M context window                      |
| `claude-opus-5-5`              | `★ Opus 5.5`  | legacy  | dimmed colour                          |
| `claude-opus-5`                | `★ Opus 5`    | legacy  |                                        |
| `claude-opus-4-8`              | `★ Opus 4.8`  | legacy  |                                        |
| `claude-opus-4-7`              | `★ Opus 4.7`  | legacy  |                                        |
| `claude-opus-4-6`              | `★ Opus 4.6`  | legacy  |                                        |
| `claude-opus-4-5-…`            | `★ Opus 4.5`  | legacy  | deprecated: dark grey; retires 2027-01-22 |
| `claude-sonnet-5-6`            | `☆ Sonnet 5.6`|         | current                                |
| `claude-sonnet-5-5`            | `☆ Sonnet 5.5`| legacy  | dimmed colour                          |
| `claude-sonnet-5`              | `☆ Sonnet 5`  | legacy  |                                        |
| `claude-sonnet-4-6`            | `☆ Sonnet 4.6`| legacy  |                                        |
| `claude-haiku-5-5`             | `✧ Haiku 5.5` |         | current; sky-blue                      |
| `claude-haiku-4-5-…`           | `✧ Haiku 4.5` | legacy  | dimmed colour; date-suffixed IDs auto-normalised |
| anything else                  | `● <name>`    |         | falls back to `model.display_name`     |

The `¹ᴹ` badge is model-agnostic: any `…[1m]` ID renders it, current or
legacy. Deprecated models — still served, but with an announced
retirement date — keep their row and the `⚠legacy` marker but render in
dark grey (`COLOR_DEPRECATED`) until they retire; currently that is
Opus 4.5, retiring 2027-01-22. Models Anthropic has retired entirely
(Haiku 3.5, retired 2026-02-19; Opus 4 and Sonnet 4, retired 2026-06-15;
Opus 4.1, retired 2026-08-05; Sonnet 4.5, retired 2026-11-30) are
dropped from the table and render via the fallback row. The Mythos IDs
(`claude-mythos-5-2` and older) are deliberately unmapped — Mythos is a
limited-availability model and falls through to the fallback too.

Provider IDs are normalised as well: date suffixes — first-party
`-YYYYMMDD` and Vertex AI `@YYYYMMDD` — are stripped before matching,
and dateless Bedrock IDs such as `anthropic.claude-opus-5-5` hit the
same end-anchored patterns. Bedrock InvokeModel IDs with a `-v1:0`
suffix fall back to `model.display_name`.

Lifecycle states follow Anthropic's
[model deprecations](https://platform.claude.com/docs/en/about-claude/model-deprecations)
page (last checked 2026-12-27).

The effort badge appended to the model name is a 4-star meter
(constant width, filled stars = level — scannable without counting):

| `effort.level` | Badge      |
| -------------- | ---------- |
| `low`          | `☆☆☆☆`     |
| `medium`       | `★☆☆☆`     |
| `high`         | `★★☆☆`     |
| `xhigh`        | `★★★☆`     |
| `max`          | `★★★★`     |

## Configuration

Two files:
- `cc-cleanline.config.sh` — defaults, tracked in git.
- `cc-cleanline.config.local` — your personal overrides, git-ignored.
  Copy `cc-cleanline.config.example` to get started.

Toggles most users care about:

| Variable                       | Default | Effect                                              |
| ------------------------------ | ------- | --------------------------------------------------- |
| `SHOW_FULL_PATH`               | `false` | `false` → `./dirname`, `true` → full absolute path  |
| `SHOW_UNTRACKED`               | `true`  | `3 new` in line 1 for files not yet added to git    |
| `SHOW_TOKEN_ABSOLUTE`          | `true`  | `50.0k` in the context segment                      |
| `SHOW_TOKEN_PERCENT_TOTAL`     | `true`  | `36%` in the context segment                        |
| `SHOW_CONTEXT_WARNING`         | `true`  | Context turns orange from 80 %, red from 90 %       |
| `SHOW_COST_INFO`               | `true`  | `$1.23 session` in line 3                           |
| `SHOW_WEEKLY_LIMIT`            | `true`  | `Week: 82% (2d 4h)` in line 3, once it gets tight   |
| `WEEKLY_LIMIT_THRESHOLD`       | `75`    | Percentage from which the weekly limit shows        |
| `SHOW_EFFORT_BADGE`            | `true`  | Append the 4-star effort meter (`☆☆☆☆`…`★★★★`)      |
| `SHOW_1M_BADGE`                | `true`  | Append `¹ᴹ` for `[1m]` variants                     |
| `SHOW_CACHE_COLD`              | `true`  | `❄ cache cold` in line 2 once the cache has expired |
| `CACHE_COLD_MIN_TOKENS`        | `50000` | Fewer tokens to re-cache show no hint               |
| `SHOW_LEGACY_MARKER`           | `true`  | Append `⚠legacy` for legacy and deprecated models   |
| `SHOW_WORKTREE_MARKER`         | `true`  | 🌿 behind the branch in line 1 inside a worktree    |
| `SHOW_WORKTREE_LINE`           | `false` | Render line 4 when in a Claude Code worktree        |
| `SHOW_EXTRAS_LINE`             | `true`  | Render line 5 (style / vim / PR)                    |
| `SHOW_PR`                      | `false` | Include the pull request in line 5                  |
| `SHOW_VERSION`                 | `false` | Append `v2.1.150` to line 5                         |
| `HAPPY_MODE`                   | `false` | `true`/`test` — see Happy Mode below                |

## Happy Mode

Optional easter eggs (Matrix references, fortune cookies, time-based
surprises, achievements). Off by default. To enable interactively:

```bash
./happy-mode-tools.sh enable
./happy-mode-tools.sh test       # run the bats suite
./happy-mode-tools.sh disable
```

Triggers, cooldown, and content live under `happy-mode/`:

- `happy-mode/engine.sh` — float-safe `hits_chance`, cooldown (under
  `$XDG_CACHE_HOME/cc-cleanline/cooldown`), trigger registry.
- `happy-mode/rainbow.sh` — isolated `rainbow_text` utility.
- `happy-mode/content/*.txt` — quotes, time triggers, achievements.
  Drop your own lines into any of these files; lines starting with `#`
  and blank lines are ignored.

Cooldown defaults to 15 minutes between surprises so they stay subtle.

## Testing & development

```bash
brew install bats-core shellcheck jq      # macOS
sudo apt install bats shellcheck jq       # Debian/Ubuntu

bats --recursive tests/                   # full suite
shellcheck $(git ls-files '*.sh' '*.bash')  # static analysis
```

Snapshot updates after intentional formatting changes:

```bash
BATS_UPDATE_SNAPSHOTS=1 bats tests/integration/
```

The CI workflow (`.github/workflows/ci.yml`) runs shellcheck on Ubuntu
and the bats suite on both Ubuntu and macOS for every push to `main`
and every PR.

## Architecture

```
cc-cleanline.sh                  # orchestration: parse JSON once, render
cc-cleanline.config.sh           # defaults
cc-cleanline.config.local        # your overrides (gitignored)
lib/
  git-status.sh                  # git branch / detached HEAD + change counts
  model-detection.sh             # model.id pattern matching
  context-display.sh             # token count + window %
  usage-tracking.sh              # cost + 5h / weekly limit + reset countdown
  extras-display.sh              # worktree / style / vim / PR
  cache-display.sh               # hint when the prompt cache has expired
  display-formatter.sh           # adaptive 2-5 line composer
  happy-mode-integration.sh      # bridge to happy-mode engine
happy-mode/
  engine.sh                      # core: cooldown, triggers, achievements
  rainbow.sh                     # ANSI rainbow utility
  content/                       # *.txt content files
tests/
  fixtures/*.json                # realistic Claude Code stdin samples
  unit/*.bats                    # per-module unit tests
  happy-mode/*.bats              # engine/integration/achievements
  integration/end-to-end.bats    # full-pipeline snapshots
  snapshots/*.txt                # rendered output baselines
  helpers.bash                   # shared assertions + snapshot infra
```

Each `lib/*.sh` module returns `text|color` on stdout; the formatter
stitches them together. No external commands beyond `jq`, `git`, `awk`,
`sed`, `date` — and only what's already on every developer machine.

## Migration from the pre-2026 version

If you used a previous version of cc-cleanline:

- `lib/context-metrics.sh` and `lib/cost-tracking.sh` are **gone**.
  The data they computed via JSONL parsing and `ccusage` is now read
  straight from the statusline JSON.
- Your `cc-cleanline.config.local` may reference variables that no
  longer exist (`SHOW_TOKEN_PERCENT_USABLE`, `SHOW_API_COSTS`,
  `SHOW_API_COSTS_WHEN_INCLUDED`, `CONTEXT_METRICS_CACHE_TTL`,
  `SHOW_MODEL_NAME`). They're harmless — just unused. To hide the
  session cost, set `SHOW_COST_INFO=false`.
- Model names display correctly now (the old version showed every
  Opus as "Opus 4.1" and every Sonnet as "Sonnet 4").
- `ccusage` is no longer required.
- Happy Mode state moved from `/tmp/.cc-happy-*` to
  `$XDG_CACHE_HOME/cc-cleanline/`.

## License

MIT — see `LICENSE`.

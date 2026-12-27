#!/usr/bin/env bats
# End-to-end snapshot tests for cc-cleanline.sh.
# Each fixture is piped through the real script; the output (ANSI-stripped)
# is compared against tests/snapshots/<fixture>.txt.
#
# Re-generate snapshots after intentional formatting changes:
#   BATS_UPDATE_SNAPSHOTS=1 bats tests/integration/
#
# To keep snapshots deterministic:
#   • HAPPY_MODE is forced off (otherwise easter eggs randomise output).
#   • The script runs in a fresh tmpdir without a git repo, so the git
#     status segment renders the static "no git repository" string.
#   • CC_CLEANLINE_MOCK_NOW pins the clock so resets_at math is stable.

load '../helpers.bash'

setup() {
    SNAPSHOT_TMPDIR="$(mktemp -d)"
    export SNAPSHOT_TMPDIR
}

teardown() {
    [[ -n "$SNAPSHOT_TMPDIR" && -d "$SNAPSHOT_TMPDIR" ]] && rm -rf "$SNAPSHOT_TMPDIR"
    unset SNAPSHOT_TMPDIR
}

# Run the main script against a fixture, in an isolated cwd (no git repo),
# strip ANSI escapes, and trim trailing whitespace so snapshots stay tidy.
_run_for_snapshot() {
    local fixture="$1"
    (
        cd "$SNAPSHOT_TMPDIR" || exit 1
        CC_CLEANLINE_MOCK_NOW=1748269800 \
        HAPPY_MODE=false \
            "${REPO_ROOT}/cc-cleanline.sh" < "${FIXTURES_DIR}/${fixture}.json"
    ) | sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g'
}

run_snapshot() {
    local name="$1"
    local actual
    actual=$(_run_for_snapshot "$name")
    assert_snapshot "$name" "$actual"
}

@test "snapshot: opus-5-6-basic" {
    require_jq
    run_snapshot opus-5-6-basic
}

@test "snapshot: opus-5-6-1m-context" {
    require_jq
    run_snapshot opus-5-6-1m-context
}

@test "snapshot: sonnet-5-6" {
    require_jq
    run_snapshot sonnet-5-6
}

@test "snapshot: fable-5-2" {
    require_jq
    run_snapshot fable-5-2
}

@test "snapshot: haiku-5-5" {
    require_jq
    run_snapshot haiku-5-5
}

@test "snapshot: opus-5-5-basic" {
    require_jq
    run_snapshot opus-5-5-basic
}

@test "snapshot: opus-5-5-1m-context" {
    require_jq
    run_snapshot opus-5-5-1m-context
}

@test "snapshot: sonnet-5-5" {
    require_jq
    run_snapshot sonnet-5-5
}

@test "snapshot: opus-5-basic" {
    require_jq
    run_snapshot opus-5-basic
}

@test "snapshot: opus-5-1m-context" {
    require_jq
    run_snapshot opus-5-1m-context
}

@test "snapshot: fable-5-1" {
    require_jq
    run_snapshot fable-5-1
}

@test "snapshot: fable-5" {
    require_jq
    run_snapshot fable-5
}

@test "snapshot: opus-4-8-basic" {
    require_jq
    run_snapshot opus-4-8-basic
}

@test "snapshot: opus-4-8-1m-context" {
    require_jq
    run_snapshot opus-4-8-1m-context
}

@test "snapshot: sonnet-5" {
    require_jq
    run_snapshot sonnet-5
}

@test "snapshot: opus-4-7-basic" {
    require_jq
    run_snapshot opus-4-7-basic
}

@test "snapshot: opus-4-7-1m-context" {
    require_jq
    run_snapshot opus-4-7-1m-context
}

@test "snapshot: sonnet-4-6" {
    require_jq
    run_snapshot sonnet-4-6
}

@test "snapshot: haiku-4-5" {
    require_jq
    run_snapshot haiku-4-5
}

@test "snapshot: legacy-opus-4-5" {
    require_jq
    run_snapshot legacy-opus-4-5
}

@test "snapshot: with-worktree" {
    require_jq
    run_snapshot with-worktree
}

@test "snapshot: with-vim-mode" {
    require_jq
    run_snapshot with-vim-mode
}

@test "snapshot: with-output-style" {
    require_jq
    run_snapshot with-output-style
}

# Compared by substring: only the hint belongs to this feature.
@test "cache-cold: line 2 shows the hint before the reset countdown" {
    require_jq
    result=$(_run_for_snapshot cache-cold | sed -n 2p)
    assert_contains "$result" '❄ cache cold ⏱ Reset'
}

@test "cache-cold: no hint while warm or when caching was never observed" {
    require_jq
    local change
    for change in '.prompt_cache.warm = true' \
        '.prompt_cache.caching_observed = false' 'del(.prompt_cache)'; do
        result=$(cd "$SNAPSHOT_TMPDIR" && jq "$change" "${FIXTURES_DIR}/cache-cold.json" \
            | HAPPY_MODE=false "${REPO_ROOT}/cc-cleanline.sh")
        assert_contains "$result" 'Opus 5.6'
        assert_not_contains "$result" 'cache cold'
    done
}

@test "snapshot: with-pr-context" {
    require_jq
    run_snapshot with-pr-context
}

@test "snapshot: max-effort" {
    require_jq
    run_snapshot max-effort
}

@test "snapshot: no-rate-limits" {
    # rate_limits is absent for API-key users and before the first API
    # response: no 5h segment and no reset countdown, never "Low".
    require_jq
    run_snapshot no-rate-limits
}

@test "snapshot: high-rate-limit" {
    require_jq
    run_snapshot high-rate-limit
}

# Compared line by line: only line 3 belongs to this feature.
@test "high-weekly-limit: the weekly limit joins line 3 between 5h and cost" {
    require_jq
    result=$(_run_for_snapshot high-weekly-limit | sed -n 3p)
    [ "$result" = '  ● 5h Limit: Low · Week: 82% (2d 4h) · $6.18 session' ]
}

# --- .local overrides ---------------------------------------------------------

# Run a copy of the script with the given .local content, so a real
# cc-cleanline.config.local in the checkout is neither used nor touched.
_run_with_local_config() {
    local fixture="$1" local_config="$2"
    local copy="${SNAPSHOT_TMPDIR}/copy"
    mkdir -p "$copy"
    cp -R "${REPO_ROOT}/cc-cleanline.sh" "${REPO_ROOT}/cc-cleanline.config.sh" \
        "${REPO_ROOT}/lib" "${REPO_ROOT}/happy-mode" "$copy/"
    printf '%s\n' "$local_config" > "${copy}/cc-cleanline.config.local"
    (
        cd "$SNAPSHOT_TMPDIR" || exit 1
        CC_CLEANLINE_MOCK_NOW=1748269800 HAPPY_MODE=false \
            "${copy}/cc-cleanline.sh" < "${FIXTURES_DIR}/${fixture}.json"
    )
}

@test "SHOW_COST_INFO=false in .local hides the cost, keeps the 5h limit" {
    require_jq
    result=$(_run_with_local_config high-rate-limit 'SHOW_COST_INFO=false')
    assert_contains "$result" '5h Limit: High 93%'
    assert_not_contains "$result" 'session'
    # No dangling separator behind the limit.
    assert_not_contains "$(printf '%s\n' "$result" | sed -n 3p)" '·'
}

@test "SHOW_COST_INFO=false without rate limits drops line 3 entirely" {
    require_jq
    result=$(_run_with_local_config no-rate-limits 'SHOW_COST_INFO=false')
    [ "$(printf '%s\n' "$result" | wc -l)" -eq 2 ]
}

@test "SHOW_WORKTREE_LINE=true and SHOW_PR=true in .local bring both lines back" {
    require_jq
    result=$(_run_with_local_config with-worktree 'SHOW_WORKTREE_LINE=true')
    assert_contains "$result" '🌿 worktree: curious-feature-abc123'
    result=$(_run_with_local_config with-pr-context 'SHOW_PR=true')
    assert_contains "$result" 'PR #42 ⚠ changes_requested'
}

@test "worktree marker: follows the branch in line 1, never without a repository" {
    require_jq
    result=$(_run_for_snapshot with-worktree | sed -n 1p)
    assert_not_contains "$result" '🌿'
    git init -q "$SNAPSHOT_TMPDIR"
    git -C "$SNAPSHOT_TMPDIR" symbolic-ref HEAD refs/heads/main
    result=$(_run_for_snapshot with-worktree | sed -n 1p)
    [ "$result" = '● git branch main 🌿 ▶ ./curious-feature-abc123' ]
}

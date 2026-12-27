#!/bin/bash
# Git status module for CC CleanLine
# Handles git branch detection, change tracking, and status formatting

# Read branch, commit and untracked-file count in one git call.
# Prints three lines: branch ("(detached)" outside a branch), commit id
# ("(initial)" before the first commit), number of untracked entries.
# A new directory counts as one entry. Prints nothing outside a work tree.
_read_git_state() {
    local untracked_arg='--untracked-files=normal'
    if [[ "${SHOW_UNTRACKED:-true}" != true ]]; then
        untracked_arg='--untracked-files=no'
    fi
    # --no-optional-locks: never block a git command running in parallel.
    git --no-optional-locks status --porcelain=v2 --branch "$untracked_arg" 2>/dev/null | awk '
        /^# branch.head / { head = substr($0, 15) }
        /^# branch.oid /  { oid = $3 }
        /^\? /            { untracked++ }
        END { if (head != "") printf "%s\n%s\n%d\n", head, oid, untracked }
    '
}

# Sum up `git diff --numstat` as "+added/-removed".
_sum_numstat() {
    awk '{ add += $1; rem += $2 } END { printf "+%d/-%d", add, rem }'
}

# Function to get git status information
get_git_status() {
    local branch="" oid="" untracked=""
    {
        IFS= read -r branch
        IFS= read -r oid
        IFS= read -r untracked
    } < <(_read_git_state)

    # `git status` needs a work tree; bare repositories still have a branch.
    if [[ -z "$branch" ]]; then
        branch=$(git branch --show-current 2>/dev/null)
    fi
    if [[ -z "$branch" ]]; then
        printf '%s|%s\n' "${ICON_INACTIVE} no git repository" "$COLOR_INACTIVE_STATUS"
        return
    fi

    local label
    if [[ "$branch" == "(detached)" ]]; then
        label="git detached @ ${oid:0:7}"
    else
        # Apply rainbow effect to branch name if Happy Mode is enabled
        local display_branch="$branch"
        if [[ "$HAPPY_MODE" == "true" || "$HAPPY_MODE" == "test" ]] && command -v generate_rainbow_branch >/dev/null 2>&1; then
            # Higher chance in test mode, rare in normal mode
            local branch_rainbow_chance=200
            if [[ "$HAPPY_MODE" == "test" ]]; then
                branch_rainbow_chance=10
            fi
            if [[ $((RANDOM % branch_rainbow_chance)) -eq 0 ]]; then
                display_branch=$(generate_rainbow_branch "$branch")
            fi
        fi
        label="git branch ${display_branch}"
    fi

    # Collect changes: staged, unstaged, untracked. Empty parts are dropped.
    local staged unstaged changes=""
    staged=$(git diff --cached --numstat 2>/dev/null | _sum_numstat)
    unstaged=$(git diff --numstat 2>/dev/null | _sum_numstat)
    if [[ "$staged" != "+0/-0" ]]; then
        changes="$staged"
    fi
    if [[ "$unstaged" != "+0/-0" ]]; then
        changes="${changes:+${changes}, }${unstaged}"
    fi
    if [[ "${untracked:-0}" -gt 0 ]]; then
        changes="${changes:+${changes}, }${untracked} new"
    fi

    printf '%s|%s\n' "${ICON_ACTIVE} ${label}${changes:+ (${changes})}" "$COLOR_ACTIVE_STATUS"
}

# Export function for use by main script
export -f get_git_status 2>/dev/null || true
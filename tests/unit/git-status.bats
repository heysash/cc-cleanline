#!/usr/bin/env bats
# Unit tests for lib/git-status.sh — run against throwaway repositories.

load '../helpers.bash'

setup() {
    source_module "lib/git-status.sh"
    HAPPY_MODE=false
    # Ignore the developer's own git config (signing, hooks, status.*).
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
    REPO_TMPDIR="$(mktemp -d)"
    cd "$REPO_TMPDIR" || return 1
}

teardown() {
    cd "$REPO_ROOT" || return 1
    [[ -n "$REPO_TMPDIR" && -d "$REPO_TMPDIR" ]] && rm -rf "$REPO_TMPDIR"
    unset GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
}

_init_repo() {
    git init -q
    git symbolic-ref HEAD refs/heads/main
    git config user.name test
    git config user.email test@example.com
    printf 'one\n' > tracked.txt
    git add tracked.txt
    git commit -q -m init
}

_status_text() {
    local result
    result=$(get_git_status)
    printf '%s' "${result%|*}"
}

@test "git status: outside a repository" {
    [ "$(_status_text)" = "${ICON_INACTIVE} no git repository" ]
}

@test "git status: clean branch shows no brackets" {
    _init_repo
    [ "$(_status_text)" = "${ICON_ACTIVE} git branch main" ]
}

@test "git status: repository without commits still shows its branch" {
    git init -q
    git symbolic-ref HEAD refs/heads/main
    [ "$(_status_text)" = "${ICON_ACTIVE} git branch main" ]
}

@test "git status: bare repository still shows its branch" {
    git init -q --bare
    git symbolic-ref HEAD refs/heads/main
    [ "$(_status_text)" = "${ICON_ACTIVE} git branch main" ]
}

@test "git status: detached HEAD shows the short commit id" {
    _init_repo
    git checkout -q --detach
    local oid
    oid=$(git rev-parse HEAD)
    [ "$(_status_text)" = "${ICON_ACTIVE} git detached @ ${oid:0:7}" ]
    [ "$(get_git_status | sed 's/.*|//')" = "$COLOR_ACTIVE_STATUS" ]
}

@test "git status: new files are counted, a new directory once" {
    _init_repo
    touch 'new file.txt'
    mkdir newdir
    touch newdir/a newdir/b
    [ "$(_status_text)" = "${ICON_ACTIVE} git branch main (2 new)" ]
}

@test "git status: SHOW_UNTRACKED=false hides new files" {
    _init_repo
    touch new.txt
    SHOW_UNTRACKED=false
    [ "$(_status_text)" = "${ICON_ACTIVE} git branch main" ]
}

@test "git status: staged, unstaged and new are listed in this order" {
    _init_repo
    printf 'two\n' >> tracked.txt
    git add tracked.txt
    printf 'three\nfour\n' >> tracked.txt
    touch new.txt
    [ "$(_status_text)" = "${ICON_ACTIVE} git branch main (+1/-0, +2/-0, 1 new)" ]
}

#!/usr/bin/env bats
# Unit tests for lib/cache-display.sh — hint for an expired prompt cache.

load '../helpers.bash'

setup() {
    source_module "lib/cache-display.sh"
}

@test "cache hint: cold with a long conversation → shown" {
    [ "$(format_cache_hint false 142300)" = '❄ cache cold' ]
}

@test "cache hint: warm → empty" {
    [ -z "$(format_cache_hint true 142300)" ]
}

@test "cache hint: no cache data → empty" {
    [ -z "$(format_cache_hint '' '')" ]
    [ -z "$(format_cache_hint null null)" ]
}

@test "cache hint: cold but token count unknown → empty" {
    [ -z "$(format_cache_hint false '')" ]
}

@test "cache hint: shown from exactly 50k tokens" {
    [ -z "$(format_cache_hint false 49999)" ]
    [ -n "$(format_cache_hint false 50000)" ]
}

@test "cache hint: CACHE_COLD_MIN_TOKENS moves the threshold" {
    CACHE_COLD_MIN_TOKENS=100000
    [ -z "$(format_cache_hint false 99999)" ]
}

@test "cache hint: SHOW_CACHE_COLD=false → empty" {
    SHOW_CACHE_COLD=false
    [ -z "$(format_cache_hint false 142300)" ]
}

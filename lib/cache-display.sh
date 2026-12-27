#!/bin/bash
# Prompt-cache module for CC CleanLine.
# Consumes prompt_cache.* from the Claude Code statusline JSON (Claude Code
# 2.1.251 or later) and warns when the next message has to re-process a long
# conversation because its cache has expired.

# format_cache_hint <warm> <recache_tokens>
#   warm            "true" / "false"; empty when no cache was ever observed
#   recache_tokens  tokens the next request has to cache again
# Outputs: "❄ cache cold". Unlike other formatters it returns no color,
# because the hint is appended to the context segment.
# Empty string while the cache is warm, when input is missing, below
# CACHE_COLD_MIN_TOKENS, or with SHOW_CACHE_COLD=false.
format_cache_hint() {
    local warm="$1"
    local recache_tokens="$2"

    if [[ "${SHOW_CACHE_COLD:-true}" != true ]] || [[ "$warm" != "false" ]]; then
        return
    fi
    if ! [[ "$recache_tokens" =~ ^[0-9]+$ ]]; then
        return
    fi
    if [[ "$recache_tokens" -lt "${CACHE_COLD_MIN_TOKENS:-50000}" ]]; then
        return
    fi
    printf '❄ cache cold'
}

export -f format_cache_hint 2>/dev/null || true

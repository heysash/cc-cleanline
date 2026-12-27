#!/bin/bash
# Context-window display module for CC CleanLine.
# Consumes native fields from the Claude Code statusline JSON
# (context_window.total_input_tokens, .used_percentage, .context_window_size)
# and renders a compact "<tokens> · <percent>" string.
#
# Replaces the legacy JSONL-transcript parser — no file IO, no caching needed.

# Format a token count with k / M suffixes.
# 0..999       → "123"
# 1000..999999 → "12.3k"
# >= 1_000_000 → "1.2M"
format_tokens() {
    local count="$1"
    if [[ -z "$count" ]] || ! [[ "$count" =~ ^[0-9]+$ ]]; then
        printf '0'
        return
    fi
    if [[ "$count" -ge 1000000 ]]; then
        awk -v n="$count" 'BEGIN { printf "%.1fM", n / 1000000 }'
    elif [[ "$count" -ge 1000 ]]; then
        awk -v n="$count" 'BEGIN { printf "%.1fk", n / 1000 }'
    else
        printf '%s' "$count"
    fi
}

# Format percentage with one decimal place, clamped to [0, 100].
format_percent() {
    local used="$1"
    local total="$2"
    if [[ -z "$total" ]] || [[ "$total" -le 0 ]]; then
        printf '0.0'
        return
    fi
    awk -v u="$used" -v t="$total" 'BEGIN {
        p = (u / t) * 100
        if (p > 100) p = 100
        if (p < 0) p = 0
        printf "%.1f", p
    }'
}

# Pick the segment color: the model color while there is room, orange from
# 80 %, red from 90 %. SHOW_CONTEXT_WARNING=false keeps the model color.
_context_color() {
    local pct_int="${1%%.*}"
    local model_color="$2"
    if [[ "${SHOW_CONTEXT_WARNING:-true}" != true ]]; then
        printf '%s' "$model_color"
    elif [[ "$pct_int" -ge 90 ]]; then
        printf '%s' "$COLOR_RED"
    elif [[ "$pct_int" -ge 80 ]]; then
        printf '%s' "$COLOR_ORANGE"
    else
        printf '%s' "$model_color"
    fi
}

# get_context_display <input_tokens> <context_window_size> <model_color> [used_pct]
# used_pct is Claude Code's own percentage. It counts against the auto-compact
# window (since Claude Code 2.1.336), so it says how close compaction is.
# Without it, the percentage is computed against the full context window.
# Outputs: "<formatted>|<color>" where <formatted> is e.g.
#   "320.0k · 80%"           (used_pct given)
#   "59.0k · 29.5%"          (fallback, 200k window)
#   "320.0k · 32.0% (1M)"    (fallback, 1M window)
# Empty string (and no color) when input is missing / unparseable.
get_context_display() {
    local input_tokens="${1:-0}"
    local window_size="${2:-200000}"
    local model_color="${3:-}"
    local used_pct="${4:-}"

    # Default to 200k if window_size missing / null.
    if [[ -z "$window_size" ]] || [[ "$window_size" = "null" ]] || [[ "$window_size" -le 0 ]]; then
        window_size=200000
    fi

    # No data → no output.
    if [[ -z "$input_tokens" ]] || [[ "$input_tokens" = "null" ]] || [[ "$input_tokens" -le 0 ]]; then
        printf ''
        return
    fi

    local pct pct_label
    if [[ "$used_pct" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        pct=$(awk -v p="$used_pct" 'BEGIN { printf "%d", p + 0.5 }')
        pct_label="${pct}%"
    else
        pct=$(format_percent "$input_tokens" "$window_size")
        pct_label="${pct}%"
        if [[ "$window_size" -ge 1000000 ]]; then
            pct_label="${pct_label} (1M)"
        fi
    fi

    local parts=()
    if [[ "${SHOW_TOKEN_ABSOLUTE:-true}" == true ]]; then
        parts+=("$(format_tokens "$input_tokens")")
    fi
    if [[ "${SHOW_TOKEN_PERCENT_TOTAL:-true}" == true ]]; then
        parts+=("$pct_label")
    fi

    if [[ ${#parts[@]} -eq 0 ]]; then
        printf ''
        return
    fi

    local joined="${parts[0]}"
    local i
    for (( i = 1; i < ${#parts[@]}; i++ )); do
        joined="${joined} · ${parts[$i]}"
    done

    printf '%s|%s' "$joined" "$(_context_color "$pct" "$model_color")"
}

export -f format_tokens 2>/dev/null || true
export -f format_percent 2>/dev/null || true
export -f _context_color 2>/dev/null || true
export -f get_context_display 2>/dev/null || true

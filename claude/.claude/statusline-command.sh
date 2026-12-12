#!/usr/bin/env bash
input=$(cat)
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd')
model=$(echo "$input" | jq -r '.model.display_name // empty')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')
used=$([ -n "$remaining" ] && printf '%.0f' "$(echo "100 - $remaining" | bc)" || echo "")
session_used=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
session_reset=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')

user=$(whoami)
host=$(hostname -s)
dir=$(basename "$cwd")

# Virtualenv prefix
if [ -n "$VIRTUAL_ENV" ]; then
    venv="($(basename "$VIRTUAL_ENV")) "
else
    venv=""
fi

# Colors
CYAN="\033[38;5;14m"
GREEN="\033[38;5;2m"
MINT="\033[38;5;85m"
BLUE="\033[38;5;4m"
MAGENTA="\033[38;5;13m"
RESET="\033[0m"

# Account badge (work vs personal), based on CLAUDE_CONFIG_DIR
ORANGE_FG="\033[38;5;208m"
GREEN_FG="\033[38;5;2m"
case "$CLAUDE_CONFIG_DIR" in
    *claude-work*) printf "${ORANGE_FG}[work]${RESET} " ;;
    *)             printf "${GREEN_FG}[me]${RESET} " ;;
esac

if [ -n "$CONTAINER_ID" ]; then
    printf "${venv}${MAGENTA}%s${RESET}${MINT} ${RESET}${BLUE}%s${RESET}" "$CONTAINER_ID" "$dir"
else
    printf "${venv}${BLUE}%s${RESET}" "$dir"
fi

# Append model and context info
if [ -n "$model" ]; then
    printf " ${MINT}-${RESET} ${MINT}%s${RESET}" "$model"
fi
if [ -n "$used" ]; then
    printf " ${BLUE}ctx:%s%%${RESET}" "$used"
fi
if [ -n "$session_used" ]; then
    printf " ${MAGENTA}sess:%s%%${RESET}" "$(printf '%.0f' "$session_used")"
    if [ -n "$session_reset" ]; then
        secs=$(( session_reset - $(date +%s) ))
        if [ "$secs" -gt 0 ]; then
            h=$(( secs / 3600 ))
            m=$(( (secs % 3600) / 60 ))
            if [ "$h" -gt 0 ]; then
                printf " ${MAGENTA}(%dh%02dm)${RESET}" "$h" "$m"
            else
                printf " ${MAGENTA}(%dm)${RESET}" "$m"
            fi
        fi
    fi
fi
printf "\n"

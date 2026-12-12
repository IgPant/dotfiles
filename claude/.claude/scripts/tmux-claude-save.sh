#!/usr/bin/env bash
# Hook do tmux-resurrect (post-save-all): anota, para cada pane com o Claude Code rodando,
# qual conta e qual sessão estão nele. O tmux-claude-restore.sh lê esse mapa ao restaurar.
#
# Formato (TSV): <sessão tmux>:<janela>.<pane>  <CLAUDE_CONFIG_DIR>  <id da sessão | new>
# "new" = sessão ainda sem nenhuma mensagem sua: ao restaurar, abre um claude em branco na mesma
# conta, em vez de retomar uma sessão vazia.
set -uo pipefail

MAP="${XDG_DATA_HOME:-$HOME/.local/share}/tmux/resurrect/claude-panes.tsv"
CONFIGS=("$HOME/.claude" "$HOME/.claude-work")

descendants() {  # todos os descendentes de um pid
    local c
    for c in $(pgrep -P "$1"); do echo "$c"; descendants "$c"; done
}

has_user_message() {  # $1 = arquivo .jsonl da sessão
    [ -s "$1" ] && jq -e 'select(.type=="user" and (.isMeta|not))' "$1" >/dev/null 2>&1
}

tmp=$(mktemp)
tmux list-panes -a -F '#{session_name}:#{window_index}.#{pane_index} #{pane_pid}' |
while read -r key pane_pid; do
    for pid in $(descendants "$pane_pid"); do
        for cfg in "${CONFIGS[@]}"; do
            reg="$cfg/sessions/$pid.json"
            [ -f "$reg" ] || continue
            sid=$(jq -r '.sessionId // empty' "$reg")
            cwd=$(jq -r '.cwd // empty' "$reg")
            [ -n "$sid" ] || continue
            jsonl="$cfg/projects/$(printf '%s' "$cwd" | sed 's/[^a-zA-Z0-9]/-/g')/$sid.jsonl"
            has_user_message "$jsonl" || sid=new
            printf '%s\t%s\t%s\n' "$key" "$cfg" "$sid"
            continue 3   # um Claude por pane
        done
    done
done > "$tmp"

mkdir -p "$(dirname "$MAP")"
mv "$tmp" "$MAP"

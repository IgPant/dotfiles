#!/usr/bin/env bash
# Chamado pelo tmux-resurrect em cada pane que tinha o Claude Code rodando.
# Consulta o mapa gravado pelo tmux-claude-save.sh e reabre a mesma sessão, na mesma conta.
MAP="${XDG_DATA_HOME:-$HOME/.local/share}/tmux/resurrect/claude-panes.tsv"

key=$(tmux display-message -p -t "${TMUX_PANE:-}" '#{session_name}:#{window_index}.#{pane_index}' 2>/dev/null)
line=$(awk -F'\t' -v k="$key" '$1==k {print; exit}' "$MAP" 2>/dev/null)

if [ -z "$line" ]; then
    unset CLAUDE_CONFIG_DIR
    exec claude -c          # sem anotação: continua a última sessão pessoal desta pasta
fi

cfg=$(cut -f2 <<<"$line")
sid=$(cut -f3 <<<"$line")
# A conta pessoal usa o padrão (sem a variável): definir CLAUDE_CONFIG_DIR=~/.claude faria o Claude
# procurar o estado em ~/.claude/.claude.json em vez de ~/.claude.json.
if [ "$cfg" = "$HOME/.claude" ]; then
    unset CLAUDE_CONFIG_DIR
else
    export CLAUDE_CONFIG_DIR="$cfg"
fi

if [ "$sid" = "new" ]; then
    exec claude             # estava em branco: abre em branco, na mesma conta
else
    exec claude --resume "$sid"
fi

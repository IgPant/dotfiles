#!/usr/bin/env bash
# Migra uma sessão do Claude Code (conta pessoal) para uma sessão nova do Matryoshka.
# A conversa vira o card raiz da sessão (texto do usuário e do Claude; chamadas de
# ferramenta viram uma linha "> [ferramenta …]"), e o matryoshka abre nela (-c).
# Uso: claude-to-matryoshka            -> lista as sessões da pasta atual e pergunta qual
#      claude-to-matryoshka <id>       -> usa a sessão com esse id (ou prefixo do id)
#      claude-to-matryoshka -n <id>    -> só cria a sessão, sem abrir o matryoshka
set -euo pipefail

CLAUDE="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/matryoshka"

no_launch=0
if [ "${1:-}" = "-n" ]; then no_launch=1; shift; fi

proj_dir="$CLAUDE/projects/$(pwd | sed 's/[^a-zA-Z0-9]/-/g')"
if [ ! -d "$proj_dir" ]; then
    echo "Nenhuma sessão do Claude Code encontrada para $(pwd)" >&2; exit 1
fi

# Título: o nome dado com /rename (custom-title) tem prioridade sobre o gerado pela IA (ai-title).
title_of() {
    local t
    t=$(jq -r 'select(.type=="custom-title") | .customTitle // empty' "$1" 2>/dev/null | tail -1)
    [ -n "$t" ] || t=$(jq -r 'select(.type=="ai-title") | .aiTitle // empty' "$1" 2>/dev/null | tail -1)
    printf '%s' "$t"
}

if [ -n "${1:-}" ]; then
    matches=("$proj_dir/$1"*.jsonl)
    [ -e "${matches[0]}" ] || { echo "Sessão '$1' não encontrada em $proj_dir" >&2; exit 1; }
    file="${matches[0]}"
else
    mapfile -t files < <(ls -t "$proj_dir"/*.jsonl 2>/dev/null | head -15)
    [ "${#files[@]}" -gt 0 ] || { echo "Nenhuma sessão do Claude Code nesta pasta." >&2; exit 1; }
    echo "Sessões do Claude Code em $(pwd):"
    for i in "${!files[@]}"; do
        f="${files[$i]}"
        t=$(title_of "$f"); [ -n "$t" ] || t="(sem título)"
        printf "  %2d) %s  %s  %s\n" "$((i+1))" "$(date -r "$f" '+%d/%m %H:%M')" "$(basename "$f" .jsonl | cut -c1-8)" "$t"
    done
    read -rp "Número da sessão: " n
    [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le "${#files[@]}" ] || { echo "Opção inválida." >&2; exit 1; }
    file="${files[$((n-1))]}"
fi

# O matryoshka guarda as sessões por projeto: a raiz git da pasta atual (ou a própria pasta).
project=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
slug=$(printf '%s' "$project" | sed 's/[^a-zA-Z0-9]/-/g')
out_dir="$DATA/projects/$slug"
now=$(date +%s%3N)
title=$(title_of "$file")
mkdir -p "$out_dir"
out="$out_dir/$now.json"

jq -s --arg id "$now" --arg project "$project" --arg title "$title" --argjson now "$now" '
  [ .[]
    | select((.type=="user" or .type=="assistant") and (.isSidechain|not) and (.isMeta|not))
    | .type as $t
    | (.message.content) as $c
    | if ($c|type)=="string" then
        (if ($c|test("^\\s*<(command-|local-command|system-reminder)")) then empty
         else {role: $t, content: $c} end)
      else
        [ $c[]
          | if .type=="text" then .text
            elif .type=="tool_use" then
              "> [ferramenta " + .name + "] " +
              ((.input.description // .input.command // .input.file_path // .input.query // "") | tostring | .[:200])
            else empty end
        ] as $parts
        | if ($parts|length)==0 then empty else {role: $t, content: ($parts|join("\n\n"))} end
      end
  ]
  # Mensagens seguidas do mesmo papel viram uma só (o Claude Code grava um bloco por linha).
  | reduce .[] as $m ([];
      if length > 0 and .[-1].role == $m.role
      then .[-1].content += "\n\n" + $m.content
      else . + [$m] end)
  | {
      id: $id, project: $project, updated: $now,
      cards: [ {
        id: 0, parent: null, anchor: null, mode: "full", seed: [], excerpt: null,
        messages: ., children: [], tokens: 0
      } + (if $title != "" then {title: $title} else {} end) ]
    }
' "$file" > "$out.tmp"
mv "$out.tmp" "$out"

count=$(jq '.cards[0].messages | length' "$out")
echo "Sessão migrada: $out ($count mensagens, $(wc -c < "$out" | numfmt --to=iec))"

if [ "$no_launch" -eq 0 ]; then
    exec matryoshka -c
fi

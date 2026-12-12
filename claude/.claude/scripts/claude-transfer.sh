#!/usr/bin/env bash
# Leva o conteúdo de uma sessão de uma conta do Claude Code para uma sessão NOVA na outra conta.
# A sessão de origem só é lida, e cada transferência gera um arquivo próprio (nada é sobrescrito).
#
# Uso: claude-transfer.sh <to-work|to-me> [-n] [origem]
#   origem: id ou prefixo do id; omitida, o script lista as sessões da pasta atual e pergunta.
#   -n: só gera o arquivo da transcrição, sem abrir a sessão nova.
set -euo pipefail

case "${1:-}" in
    to-work) SRC="$HOME/.claude";      DST="$HOME/.claude-work"; SRC_NAME="pessoal"; DST_NAME="work" ;;
    to-me)   SRC="$HOME/.claude-work"; DST="$HOME/.claude";      SRC_NAME="work";    DST_NAME="pessoal" ;;
    *) echo "Uso: $0 <to-work|to-me> [-n] [origem]" >&2; exit 1 ;;
esac
shift

no_launch=0
if [ "${1:-}" = "-n" ]; then no_launch=1; shift; fi

slug=$(pwd | sed 's/[^a-zA-Z0-9]/-/g')
# Título: o nome dado com /rename (custom-title) tem prioridade sobre o gerado pela IA (ai-title).
title_of() {
    local t
    t=$(jq -r 'select(.type=="custom-title") | .customTitle // empty' "$1" 2>/dev/null | tail -1)
    [ -n "$t" ] || t=$(jq -r 'select(.type=="ai-title") | .aiTitle // empty' "$1" 2>/dev/null | tail -1)
    printf '%s' "$t"
}

# pick <dir do projeto> <rótulo> <id opcional> -> imprime o caminho do .jsonl escolhido
pick() {
    local dir="$1" label="$2" want="${3:-}" files f t n i
    [ -d "$dir" ] || { echo "Nenhuma sessão $label encontrada para $(pwd)" >&2; return 1; }
    if [ -n "$want" ]; then
        local matches=("$dir/$want"*.jsonl)
        [ -e "${matches[0]}" ] || { echo "Sessão $label '$want' não encontrada." >&2; return 1; }
        echo "${matches[0]}"; return
    fi
    mapfile -t files < <(ls -t "$dir"/*.jsonl 2>/dev/null | head -15)
    [ "${#files[@]}" -gt 0 ] || { echo "Nenhuma sessão $label nesta pasta." >&2; return 1; }
    echo "Sessões $label em $(pwd):" >&2
    for i in "${!files[@]}"; do
        f="${files[$i]}"; t=$(title_of "$f"); [ -n "$t" ] || t="(sem título)"
        printf "  %2d) %s  %s  %s\n" "$((i+1))" "$(date -r "$f" '+%d/%m %H:%M')" "$(basename "$f" .jsonl | cut -c1-8)" "$t" >&2
    done
    read -rp "Número da sessão $label [1]: " n </dev/tty; n="${n:-1}"
    [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le "${#files[@]}" ] || { echo "Opção inválida." >&2; return 1; }
    echo "${files[$((n-1))]}"
}

src_file=$(pick "$SRC/projects/$slug" "$SRC_NAME (origem)" "${1:-}")
src_id=$(basename "$src_file" .jsonl)
title=$(title_of "$src_file")

out_dir="$DST/transfers"
mkdir -p "$out_dir"
out="$out_dir/$src_id-$(date '+%Y%m%d-%H%M%S').md"   # um arquivo por transferência: nunca sobrescreve

{
    echo "# Sessão $SRC_NAME transferida${title:+: $title}"
    echo
    echo "- Pasta: $(pwd)"
    echo "- Sessão original ($SRC_NAME): $src_id"
    echo "- Exportada em: $(date '+%Y-%m-%d %H:%M')"
    echo
    jq -r '
      select((.type=="user" or .type=="assistant") and (.isSidechain|not) and (.isMeta|not))
      | .type as $t
      | (.message.content) as $c
      | if ($c|type)=="string" then
          (if ($c|test("^\\s*<(command-|local-command|system-reminder)")) then empty
           else "## Usuário\n\n" + $c + "\n" end)
        else
          [ $c[]
            | if .type=="text" then .text
              elif .type=="tool_use" then
                "> [ferramenta " + .name + "] " +
                ((.input.description // .input.command // .input.file_path // .input.query // "") | tostring | .[:200])
              else empty end
          ] as $parts
          | if ($parts|length)==0 then empty
            else (if $t=="user" then "## Usuário\n\n" else "## Claude\n\n" end) + ($parts|join("\n\n")) + "\n"
            end
        end
    ' "$src_file"
} > "$out"

echo "Transcrição salva em: $out ($(wc -c < "$out" | numfmt --to=iec))"
[ "$no_launch" -eq 1 ] && exit 0

# A conta pessoal usa o padrão (sem a variável): CLAUDE_CONFIG_DIR=~/.claude faria o Claude procurar o
# estado em ~/.claude/.claude.json em vez de ~/.claude.json, e a sessão abriria com outra configuração.
if [ "$DST" = "$HOME/.claude" ]; then
    unset CLAUDE_CONFIG_DIR
else
    export CLAUDE_CONFIG_DIR="$DST"
fi
exec claude \
    "Esta é a continuação de uma sessão anterior feita na conta $SRC_NAME. Leia a transcrição em $out para pegar o contexto (o que foi pedido, decidido e feito) e me diga em poucas linhas onde paramos. Depois aguarde minha próxima instrução."

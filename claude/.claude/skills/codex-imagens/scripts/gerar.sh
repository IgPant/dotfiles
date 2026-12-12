#!/usr/bin/env bash
# Chama o Codex para gerar/editar uma imagem a partir de um briefing em arquivo.
#
#   gerar.sh <brief.txt> <raiz-do-projeto> [ref1.png ref2.png ...]
#
# O prompt vai por stdin com `-` no final: `-i/--image` é multivalor e engoliria o
# prompt posicional. Repete até 3× porque o sandbox do Codex falha de vez em quando
# com "bwrap: loopback: Failed RTM_NEWADDR" — é intermitente e passa na retentativa.
set -uo pipefail

if [ $# -lt 2 ]; then
    sed -n '2,8p' "$0" >&2
    exit 2
fi

brief="$1"
raiz="$2"
shift 2

[ -f "$brief" ] || { echo "briefing não encontrado: $brief" >&2; exit 2; }
[ -d "$raiz" ]  || { echo "raiz não encontrada: $raiz" >&2; exit 2; }

refs=()
for r in "$@"; do
    if [ -f "$r" ]; then
        refs+=(-i "$r")
    else
        echo "referência ignorada (não existe): $r" >&2
    fi
done

for tentativa in 1 2 3; do
    saida=$(cat "$brief" | timeout 900 codex exec \
        -C "$raiz" -s workspace-write --skip-git-repo-check \
        "${refs[@]}" - 2>&1)
    status=$?

    # Só o código de saída decide. O aviso RTM_NEWADDR aparece no meio de execuções
    # que terminam bem e entregam a imagem — repetir por causa dele joga fora uma
    # geração boa de vários minutos e ainda arrisca sobrescrevê-la com outra pior.
    if [ $status -eq 0 ]; then
        echo "$saida" | tail -20
        exit 0
    fi

    echo "$saida" >&2
    if ! echo "$saida" | grep -q "RTM_NEWADDR"; then
        echo "--- falhou com status $status e não é o erro de sandbox; " \
             "não vou repetir (revise o briefing) ---" >&2
        exit $status
    fi
    echo "--- tentativa $tentativa caiu no sandbox (RTM_NEWADDR); repetindo ---" >&2
    sleep 3
done

echo "as 3 tentativas falharam" >&2
exit 1

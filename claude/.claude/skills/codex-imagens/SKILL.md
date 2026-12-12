---
name: codex-imagens
description: Gerar, editar e avaliar ilustrações chamando o Codex CLI (codex exec) a partir do Claude Code — para decks, diagramas, ícones e cenas técnicas. Use quando o pedido envolver criar/refazer/corrigir uma imagem, manter consistência visual entre várias imagens, ou recortar fundo para aplicar sobre fundo escuro. Também para "gere uma imagem", "refaça essa ilustração", "troca o X da imagem por Y".
---

# Gerar imagens com o Codex

O Codex CLI tem gerador/editor de imagem integrado. Daqui, o fluxo é sempre o mesmo:
**escrever o briefing em arquivo → chamar `codex exec` → abrir o PNG e avaliar → iterar.**

O ganho de tempo está em não repetir os erros catalogados abaixo. Leia a seção
"Armadilhas" antes da primeira chamada.

## Chamada

```bash
~/.claude/skills/codex-imagens/scripts/gerar.sh brief.txt /raiz/do/projeto ref1.png ref2.png
```

O wrapper já cuida do essencial. Se for chamar na mão:

```bash
cat brief.txt | timeout 900 codex exec -C /raiz/do/projeto -s workspace-write \
    --skip-git-repo-check -i ref1.png -i ref2.png -
```

- **O prompt vai por stdin, com `-` no final.** `-i/--image` é multivalor e engole o prompt
  posicional — passar o texto como argumento dá "No prompt provided".
- `-C` define a raiz de escrita; `-s workspace-write` deixa o Codex salvar o arquivo.
- Cada `codex exec` abre **sessão nova e curta**. Não existe histórico acumulando, não há o
  que compactar. Não tente `resume`.
- Custo/cota: sai pelo plano ChatGPT do usuário, não pela API.

## O briefing

Use `assets/modelo-brief.md` como esqueleto. Escreva em arquivo (nunca inline no shell —
aspas e acentos quebram) e **em português**, exceto o bloco de estilo.

Ordem que funciona:

1. **Caminho absoluto de saída, na primeira linha.** "Gere UMA imagem e salve o PNG em: /…".
   Sem isso o arquivo cai em `~/.codex/generated_images/<sessão>/` e você tem de caçar.
2. **Proporção e resolução.**
3. **O que desenhar** — cena, elementos, posições relativas, direção da luz.
4. **Trava de forma canônica** — veja abaixo.
5. **O que NÃO pode mudar** — só em edições.
6. **Regras de saída** — fundo, margens, "sem texto, sem rótulo, sem logotipo".
7. **Bloco de estilo, literal**, igual em todas as imagens da mesma família.

### Trava de forma canônica

Consistência entre imagens é o modo de falha mais comum: o mesmo objeto sai diferente em
cada geração. Resolve-se **nomeando um arquivo existente como referência canônica** e
anexando-o com `-i`:

> A primeira imagem anexada (`ff_hero.png`) é a **referência canônica**: copie a silhueta e
> as cores exatamente. Casco achatado e largo, corpo amarelo `#F2B705`, calota de proa
> vermelha com câmeras estéreo… **Sem** skid, **sem** rodas, **sem** umbilical.

Descreva **linguagem de forma** ("casco achatado, quinas chanfradas, superfícies
esculpidas"), não lista de atributos. Atributos soltos produzem uma caixa com adesivos.
E diga o que **não** existe: os negativos pegam mais do que os positivos.

## Edições locais

Para trocar um elemento de uma imagem aprovada, o briefing precisa de duas coisas que o
modelo não infere:

- **Cláusula de apagar.** "Apague a embarcação por completo — casco, mastro, reflexo e
  esteira" — senão ele **pinta o novo por cima** e o antigo continua aparecendo atrás.
- **Lista explícita do que fica intacto**, item por item.

Depois **sempre confira com diff de pixels** antes de aceitar:

```bash
python3 ~/.claude/skills/codex-imagens/scripts/diff.py original.png editada.png
```

Ele imprime a fração alterada e a bounding box. Edição local honesta muda 1–4% dentro de
uma bbox compacta. Se vier 8% espalhado pela imagem inteira, o Codex re-renderizou a cena —
rejeite e reconstrua aceitando só a região pretendida (o `diff.py` tem `--aplicar` para isso).

## Avaliação — a parte que economiza mais tempo

- **Abra o PNG e olhe.** O resumo que o Codex escreve não é confiável: ele já afirmou "sem
  sombra, fundo puro" entregando halo, e "edição precisa" tendo re-renderizado tudo.
- **Dê zoom no assunto crítico.** Miniatura esconde defeito. Recorte a região do objeto
  principal em resolução cheia antes de aprovar.
- **Seja exigente na primeira rodada.** Aprovar por cansaço custa mais caro depois: toda
  imagem posterior herda a forma errada e a correção vira mutirão.
- **Duas tentativas no mesmo defeito, no máximo.** Se não resolveu, o problema é o briefing
  ou o próprio raster — mude a abordagem (regerar com restrição diferente), não o adjetivo.

## Imagens que vão para fundo escuro

Se a ilustração vai ser recortada e aplicada sobre fundo escuro, isso tem de entrar **no
briefing da geração**, não no pós-processamento:

- **"Fundo `#FFFFFF` chapado e uniforme. Nenhum glow, vinheta, halo, sombra difusa ou
  gradiente."** Renders "bonitos" vêm com um brilho difuso em volta da cena que nenhum
  limiar separa do desenho — vira um borrão branco no slide escuro.
- **Facho de luz, brilho e névoa têm de ser objetos sólidos**, de borda reta e cor saturada,
  encostando na fonte. Feixe desenhado como clareamento do branco **não existe** fora do
  branco: qualquer recorte o dilacera e o descola do emissor.
- Peça sem sombra de contato. Sombra cinza-clara sobrevive ao recorte e polui.

Verifique com `--modo branco` do seu recortador ou:

```bash
python3 -c "
import numpy as np; from PIL import Image
L=np.asarray(Image.open('img.png').convert('RGB')).astype(int).min(axis=2)
print('255:',(L==255).mean(),'| 225-254:',((L>=225)&(L<255)).mean())"
```

Fundo chapado dá algo como 60% em 255 e ~0% na faixa 225–254. Se a faixa intermediária
passar de 2%, tem glow — mande refazer em vez de tentar salvar no recorte.

## Preservar canal alpha

Ao editar uma imagem RGBA (capa com recorte curvo, por exemplo): entregue ao Codex a versão
achatada sobre branco, e depois **recopie o alpha original** em vez de re-chavear.

```python
orig = Image.open("original_rgba.png"); nova = Image.open("editada.png").convert("RGB")
out = nova.convert("RGBA"); out.putalpha(orig.split()[3]); out.save("final.png")
```

Re-chavear faz a borda derivar alguns pixels e o recorte deixa de encaixar no layout.

## Armadilhas

| Sintoma | Causa | Saída |
|---|---|---|
| `No prompt provided` | `-i` engoliu o prompt posicional | prompt por stdin + `-` no fim |
| `bwrap: loopback: Failed RTM_NEWADDR` | aviso intermitente do sandbox | ignorar se o `codex exec` saiu com 0 — a imagem veio; só repetir quando o status for diferente de zero |
| Objeto antigo visível atrás do novo | edição sem cláusula de apagar | reescrever o briefing com "apague por completo: …" |
| Mesmo objeto diferente a cada imagem | sem referência canônica | anexar o arquivo canônico e mandar copiar a silhueta |
| Borrão branco no slide escuro | glow assado no render | regerar com fundo chapado, não tentar limiar |
| Faixa branca esfarrapada colada no contorno de baixo | sombra projetada assada em cinza claro | não subir a tolerância (come as peças brancas do desenho antes da sombra) — zerar só a faixa clara e neutra junto ao contorno inferior |
| Feixe/luz picotado após recorte | feixe é clareamento, não objeto | regerar pedindo cunha sólida de borda reta |
| Diff acusa 8%+ espalhado | Codex re-renderizou em vez de editar | aceitar só a região pretendida via `diff.py --aplicar` |

## Onde os arquivos caem

Além do caminho que você pedir, o Codex guarda cópia em
`~/.codex/generated_images/<session-id>/`. Útil quando uma iteração seguinte estraga o
resultado e você não fez backup — antes de sobrescrever um arquivo aprovado, copie para
`_orig/`.

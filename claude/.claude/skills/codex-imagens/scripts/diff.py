#!/usr/bin/env python3
"""Compara duas versões de uma ilustração e diz se a edição foi mesmo local.

    diff.py original.png editada.png
        imprime a fração de pixels alterados e a bounding box da alteração.
        Edição local honesta: 1–4% numa bbox compacta.
        8%+ espalhado pela imagem inteira = o Codex re-renderizou a cena.

    diff.py original.png editada.png --aplicar saida.png --regiao x0,y0,x1,y1
        reconstrói a imagem aceitando as alterações **apenas** dentro da região
        indicada e mantendo o original em todo o resto. Serve para salvar a parte
        boa de uma edição que estragou outra área.
"""
import sys

import numpy as np
from PIL import Image

TOL = 8


def main(argv):
    if len(argv) < 2:
        print(__doc__, file=sys.stderr)
        return 2

    a = np.asarray(Image.open(argv[0]).convert("RGB")).astype(int)
    b = np.asarray(Image.open(argv[1]).convert("RGB")).astype(int)
    if a.shape != b.shape:
        print(f"tamanhos diferentes: {a.shape[1]}x{a.shape[0]} vs "
              f"{b.shape[1]}x{b.shape[0]} — o Codex recompôs o quadro",
              file=sys.stderr)
        return 1

    mudou = np.abs(a - b).max(axis=2) > TOL
    ys, xs = np.where(mudou)
    frac = mudou.mean()
    if not len(xs):
        print("nenhuma diferença acima do limiar")
        return 0

    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    area_bbox = (x1 - x0 + 1) * (y1 - y0 + 1) / mudou.size
    print(f"alterado: {frac:.2%} dos pixels")
    print(f"bbox: x {x0}–{x1}  y {y0}–{y1}  ({area_bbox:.1%} da imagem)")
    print("densidade dentro da bbox:", f"{frac / area_bbox:.0%}")
    if frac > 0.06 and area_bbox > 0.5:
        print("→ alteração ampla e difusa: provavelmente re-renderizou, não editou")

    if "--aplicar" in argv:
        saida = argv[argv.index("--aplicar") + 1]
        if "--regiao" in argv:
            rx0, ry0, rx1, ry1 = map(int, argv[argv.index("--regiao") + 1].split(","))
        else:
            rx0, ry0, rx1, ry1 = x0, y0, x1, y1
        aceita = np.zeros_like(mudou)
        aceita[ry0:ry1 + 1, rx0:rx1 + 1] = True
        aceita &= mudou
        out = a.copy()
        out[aceita] = b[aceita]
        Image.fromarray(out.astype(np.uint8)).save(saida)
        print(f"gravado {saida} — aceitos {aceita.mean():.2%} dos pixels")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

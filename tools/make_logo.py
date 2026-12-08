#!/usr/bin/env python3
"""Gera a marca original do Carmenitas em SVG e, opcionalmente, PNG.

A marca e original: um globo/rota dentro de uma lupa, tipografia de pixels e
paleta preto/vermelho. Nao usa arte, fonte ou texto dos jogos estudados.
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
from pathlib import Path

WIDTH = 1200
HEIGHT = 400
BLACK = "#08080b"
INK = "#f2e9dc"
RED = "#e02a35"
DARK_RED = "#3a0b10"
GRID = "#16090c"

FONT = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01110", "10001", "10000", "10000", "10000", "10001", "01110"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01110", "10001", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("11111", "00100", "00100", "00100", "00100", "00100", "11111"),
    "J": ("00111", "00010", "00010", "00010", "00010", "10010", "01100"),
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10101", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "Q": ("01110", "10001", "10001", "10001", "10101", "10010", "01101"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10101", "10101", "11011", "10001"),
    "X": ("10001", "10001", "01010", "00100", "01010", "10001", "10001"),
    "Y": ("10001", "10001", "01010", "00100", "00100", "00100", "00100"),
    "Z": ("11111", "00001", "00010", "00100", "01000", "10000", "11111"),
    "0": ("01110", "10001", "10011", "10101", "11001", "10001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "2": ("01110", "10001", "00001", "00010", "00100", "01000", "11111"),
    "3": ("11110", "00001", "00001", "01110", "00001", "00001", "11110"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "5": ("11111", "10000", "11110", "00001", "00001", "10001", "01110"),
    "6": ("01110", "10000", "10000", "11110", "10001", "10001", "01110"),
    "7": ("11111", "00001", "00010", "00100", "01000", "01000", "01000"),
    "8": ("01110", "10001", "10001", "01110", "10001", "10001", "01110"),
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    ".": ("00000", "00000", "00000", "00000", "00000", "01100", "01100"),
    ":": ("00000", "01100", "01100", "00000", "01100", "01100", "00000"),
    "/": ("00001", "00010", "00010", "00100", "01000", "01000", "10000"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}
GLYPH_W = 5
GLYPH_H = 7
ADVANCE = 6


def _text(
    text: str, x: int, y: int, scale: int, color: str, first_color: str | None = None
) -> list[str]:
    """Desenha texto com a fonte 5x7; devolve os retangulos SVG."""
    parts: list[str] = []
    for index, char in enumerate(text.upper()):
        glyph = FONT.get(char, FONT[" "])
        ink = first_color if index == 0 and first_color else color
        left = x + index * ADVANCE * scale
        for row, bits in enumerate(glyph):
            top = y + row * scale
            run_start = None
            for col in range(GLYPH_W + 1):
                on = col < GLYPH_W and bits[col] == "1"
                if on and run_start is None:
                    run_start = col
                elif not on and run_start is not None:
                    parts.append(
                        f'<rect x="{left + run_start * scale}" y="{top}" '
                        f'width="{(col - run_start) * scale}" height="{scale}" fill="{ink}"/>'
                    )
                    run_start = None
    return parts


def _pixel_ring(cx: int, cy: int, inner: int, outer: int, cell: int, color: str) -> list[str]:
    """Anel pixelado: cobre as celulas cujo centro cai entre dois raios."""
    parts: list[str] = []
    start = -outer - cell
    steps = range(start, outer + cell, cell)
    for y in steps:
        for x in steps:
            px = cx + x + cell // 2
            py = cy + y + cell // 2
            distance = ((px - cx) ** 2 + (py - cy) ** 2) ** 0.5
            if inner <= distance <= outer:
                parts.append(
                    f'<rect x="{cx + x}" y="{cy + y}" width="{cell}" height="{cell}" fill="{color}"/>'
                )
    return parts


def _route(x: int, y: int, length: int, step: int, color: str) -> list[str]:
    """Rota pontilhada horizontal com um ponto maior a cada trecho."""
    parts: list[str] = []
    for index in range(length):
        dot = 6 if index % 5 == 0 else 3
        parts.append(
            f'<rect x="{x + index * step}" y="{y - dot // 2}" width="{dot}" height="{dot}" '
            f'fill="{color}"/>'
        )
    return parts


def build_svg() -> str:
    parts: list[str] = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" '
        f'viewBox="0 0 {WIDTH} {HEIGHT}" role="img" aria-labelledby="title desc">',
        "<title id=\"title\">Carmenitas</title>",
        "<desc id=\"desc\">Marca original: lupa com rota, tipografia de pixels, "
        "preto e vermelho.</desc>",
        f'<rect width="{WIDTH}" height="{HEIGHT}" fill="{BLACK}"/>',
    ]

    # Grade sutil de terminal DOS.
    for x in range(40, WIDTH - 40, 40):
        parts.append(f'<rect x="{x}" y="24" width="1" height="{HEIGHT - 48}" fill="{GRID}"/>')
    for y in range(40, HEIGHT - 24, 40):
        parts.append(f'<rect x="24" y="{y}" width="{WIDTH - 48}" height="1" fill="{GRID}"/>')

    # Moldura e cantos.
    parts.append(
        f'<rect x="18" y="18" width="{WIDTH - 36}" height="{HEIGHT - 36}" fill="none" '
        f'stroke="{RED}" stroke-width="3"/>'
    )
    for x in (18, WIDTH - 58):
        for y in (18, HEIGHT - 58):
            parts.append(f'<rect x="{x}" y="{y}" width="40" height="40" fill="{RED}"/>')
            parts.append(f'<rect x="{x + 8}" y="{y + 8}" width="24" height="24" fill="{BLACK}"/>')

    # Lupa: anel pixelado, lente escura e rota dentro.
    cx, cy = 170, 190
    parts.append(f'<circle cx="{cx}" cy="{cy}" r="78" fill="{DARK_RED}"/>')
    parts.append(
        f'<circle cx="{cx}" cy="{cy}" r="86" fill="none" stroke="{DARK_RED}" stroke-width="2"/>'
    )
    parts.extend(_pixel_ring(cx, cy, 78, 92, 8, RED))
    parts.extend(_route(cx - 58, cy - 28, 13, 10, INK))
    parts.extend(_route(cx - 38, cy + 4, 10, 10, RED))
    parts.extend(_route(cx - 58, cy + 34, 12, 10, INK))
    # Ponto de partida e de chegada.
    parts.append(f'<rect x="{cx - 64}" y="{cy - 34}" width="10" height="10" fill="{INK}"/>')
    parts.append(f'<rect x="{cx + 44}" y="{cy + 62}" width="12" height="12" fill="{RED}"/>')
    # Cabo da lupa, diagonal em blocos.
    for index in range(9):
        side = 22 - index
        parts.append(
            f'<rect x="{cx + 62 + index * 13}" y="{cy + 62 + index * 13}" '
            f'width="{side}" height="{side}" fill="{RED}"/>'
        )

    # Wordmark.
    parts.extend(_text("CARMENITAS", 336, 96, 10, INK, RED))
    parts.extend(_text("UM ESTUDO DE PRESERVACAO", 340, 194, 3, RED))
    parts.extend(_text("1986  1990  1992", 340, 228, 3, INK))
    parts.extend(_text("PROJETO EDUCATIVO SEM FINS LUCRATIVOS", 340, 292, 2, "#9a8f86"))

    # Linha de conexao entre a lupa e a marca.
    parts.extend(_route(292, 190, 3, 14, RED))

    parts.append("</svg>")
    return "\n".join(parts) + "\n"


def write_outputs(out_dir: Path, render: bool) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    svg_path = out_dir / "logo.svg"
    svg_path.write_text(build_svg(), encoding="utf-8")
    written = [svg_path]

    if render:
        renderer = shutil.which("rsvg-convert")
        if renderer is None:
            raise SystemExit("rsvg-convert nao encontrado; instale librsvg ou use --no-render")
        png_path = out_dir / "logo.png"
        subprocess.run(
            [renderer, "-w", str(WIDTH), "-h", str(HEIGHT), "-o", str(png_path), str(svg_path)],
            check=True,
        )
        written.append(png_path)
    return written


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out-dir", type=Path, default=Path("docs/brand"))
    parser.add_argument("--no-render", action="store_true", help="grava so o SVG")
    args = parser.parse_args(argv)
    for path in write_outputs(args.out_dir, render=not args.no_render):
        print(path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

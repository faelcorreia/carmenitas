#!/usr/bin/env python3
"""Gera uma copia legivel do pseudocodigo do Ghidra com nomes de funcoes.

O pseudocodigo original em assets/extracted/1986/ghidra-unpacked/ nao e o codigo-fonte
original e nao deve ser publicado. Este script apenas troca os identificadores
FUN_1000_xxxx por nomes descritivos e adiciona uma linha de papel da funcao.

Uso:
    python3 -I tools/rename_decompiled.py

Entrada:
    assets/extracted/1986/function-names.json
    assets/extracted/1986/ghidra-unpacked/functions/*.c

Saida:
    assets/extracted/1986/ghidra-named/functions/*.c
    assets/extracted/1986/ghidra-named/index.json
    assets/extracted/1986/ghidra-named/FUNCTIONS.md
"""
from __future__ import annotations

import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "extracted" / "1986" / "ghidra-unpacked"
DST = ROOT / "assets" / "extracted" / "1986" / "ghidra-named"
NAMES = ROOT / "assets" / "extracted" / "1986" / "function-names.json"


def main() -> None:
    data = json.loads(NAMES.read_text(encoding="utf-8"))
    # Ghidra batiza as funcoes pelo offset dentro do segmento base 0x10000:
    # 0x100d0 -> FUN_1000_00d0, 0x11e4e -> FUN_1000_1e4e.
    by_short: dict[str, dict] = {}
    by_addr: dict[int, dict] = {}
    for addr_s, info in data.items():
        addr = int(addr_s, 16)
        short = f"{addr - 0x10000:04x}"
        by_short[short] = {**info, "address": addr_s}
        by_addr[addr] = {**info, "address": addr_s}

    def replace(text: str) -> str:
        def sub(m: re.Match[str]) -> str:
            info = by_short.get(m.group(1))
            return info["name"] if info else m.group(0)

        return re.sub(r"FUN_1000_([0-9a-f]{4})", sub, text)

    if DST.exists():
        shutil.rmtree(DST)
    out_funcs = DST / "functions"
    out_funcs.mkdir(parents=True)

    index = []
    rows = []
    src_funcs = sorted(SRC.glob("functions/*.c"))
    for path in src_funcs:
        text = path.read_text(encoding="utf-8")
        m = re.search(r"// address: (0x[0-9a-f]+)", text)
        if not m:
            continue
        addr = int(m.group(1), 16)
        info = by_addr.get(addr)
        new_text = replace(text)
        if info:
            new_text = new_text.replace(
                f"// address: {m.group(1)}",
                f"// address: {m.group(1)}\n// role: {info['desc']}",
                1,
            )
        (out_funcs / path.name).write_text(new_text, encoding="utf-8")
        index.append(
            {
                "address": m.group(1),
                "file": f"functions/{path.name}",
                "name": info["name"] if info else path.stem,
                "description": info["desc"] if info else "",
            }
        )
        rows.append(index[-1])

    (DST / "index.json").write_text(
        json.dumps({"functions": index}, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    lines = [
        "# Mapa de funções — Carmen Sandiego (DOS)",
        "",
        "Nomes descritivos derivados da análise estática. Endereços são lineares",
        "na imagem descompactada; `FUN_1000_xxxx` é o offset dentro do segmento",
        "de código (base 0x10000).",
        "",
        "| Endereço | Função | Papel |",
        "|---|---|---|",
    ]
    for r in rows:
        lines.append(
            f"| `{r['address']}` | `{r['name']}` | {r['description']} |"
        )
    (DST / "FUNCTIONS.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"renomeadas: {len(rows)} funções -> {DST}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Build a human-readable reference tree from REA's decompile-all output.

Input : assets/extracted/1986/carmen-dos-decompiled/{decompile-index.json,functions/*.c}
Output: assets/extracted/1986/derived/{INDEX.md,CARMEN_decompiled.c,callgraph.json}

This is an internal research artifact. It contains Ghidra decompiler
pseudocode, not original Broderbund source code.
"""
from __future__ import annotations

import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DECOMP = ROOT / "assets" / "extracted" / "1986" / "carmen-dos-decompiled"
DERIVED = ROOT / "assets" / "extracted" / "1986" / "derived"

HEADER_RE = re.compile(r"^//\s*(name|address|range|body|non_contiguous):\s*(.*)$")
CALL_RE = re.compile(r"\bFUN_1000_([0-9a-fA-F]{4})\b")
ENTRY_ADDR = 0x16672  # MZ header: CS=0x0666, IP=0x0012, load segment 0x1000


def parse_function(path: Path) -> dict:
    text = path.read_text(errors="replace")
    lines = text.splitlines()
    meta: dict[str, str] = {}
    body_start = 0
    for i, line in enumerate(lines):
        m = HEADER_RE.match(line)
        if m:
            meta[m.group(1)] = m.group(2)
        if line.startswith("// pseudocode:"):
            body_start = i + 1
            break
    body = "\n".join(lines[body_start:]).strip("\n")
    if not body:
        body = "\n".join(lines).strip("\n")
    return {"meta": meta, "body": body, "raw_lines": len(lines),
            "body_lines": len(body.splitlines())}


def main() -> None:
    index = json.loads((DECOMP / "decompile-index.json").read_text())
    DERIVED.mkdir(parents=True, exist_ok=True)

    funcs = []
    for entry in index["functions"]:
        path = DECOMP / entry["relative_path"]
        parsed = parse_function(path)
        ranges = entry.get("body", {}).get("ranges", [])
        size = sum(int(r["end"], 16) - int(r["start"], 16) + 1 for r in ranges)
        funcs.append({
            "address": int(entry["address"], 16),
            "address_hex": entry["address"],
            "name": entry["name"],
            "file": entry["relative_path"],
            "size": size,
            "body_lines": parsed["body_lines"],
            "body": parsed["body"],
            "status": entry["status"],
        })
    funcs.sort(key=lambda f: f["address"])

    by_name = {f["name"]: f for f in funcs}
    out_edges: dict[str, set[str]] = defaultdict(set)
    in_edges: dict[str, set[str]] = defaultdict(set)
    for f in funcs:
        for hexpart in CALL_RE.findall(f["body"]):
            callee = f"FUN_1000_{hexpart.lower()}"
            if callee in by_name and callee != f["name"]:
                out_edges[f["name"]].add(callee)
                in_edges[callee].add(f["name"])

    # --- combined source -------------------------------------------------
    combined = [
        "/*",
        " * CARMEN.EXE - DOS 1986 - Ghidra decompiler pseudocode (REA 6.8.0)",
        " * INTERNAL REFERENCE ONLY - not original source, do not redistribute.",
        " * Target SHA-256: " + index["target_sha256"],
        " * Entry point (MZ CS:IP 0666:0012, load seg 1000h): 0x16672",
        " * Addresses are Ghidra linear coordinates (load segment 0x1000).",
        " */",
        "",
    ]
    for f in funcs:
        marker = "  <-- MZ entry" if f["address"] == ENTRY_ADDR else ""
        combined.append(f"/* ===== {f['address_hex']}  {f['name']}  "
                        f"({f['size']} bytes, {f['body_lines']} lines){marker} ===== */")
        combined.append(f["body"])
        combined.append("")
    (DERIVED / "CARMEN_decompiled.c").write_text("\n".join(combined))

    # --- index -----------------------------------------------------------
    lines = [
        "# CARMEN.EXE - índice de funções decompiladas",
        "",
        f"- Alvo: `assets/originals/1986/CARMEN.EXE` (SHA-256 `{index['target_sha256']}`)",
        "- Formato: DOS MZ, x86 16-bit real mode (Ghidra load segment `0x1000`)",
        "- Provider: Ghidra 12.1.2 via REA 6.8.0",
        f"- Funções: {len(funcs)} ({sum(f['body_lines'] for f in funcs)} linhas de pseudocódigo)",
        "",
        "> Pseudocódigo do decompilador, não o código-fonte original. Uso interno.",
        "",
        "Endereços são coordenadas lineares do Ghidra; em DOS um mesmo byte pode ter",
        "vários aliases `segmento:offset`. A entrada do programa MZ (`0666:0012`) é",
        "`0x16672`.",
        "",
        "| Endereço | Função | Bytes | Linhas | Chamadas p/ fora | Chamadores | Arquivo |",
        "|---|---|---:|---:|---:|---:|---|",
    ]
    for f in funcs:
        note = " **MZ entry**" if f["address"] == ENTRY_ADDR else ""
        lines.append(
            f"| `{f['address_hex']}` | `{f['name']}`{note} | {f['size']} | "
            f"{f['body_lines']} | {len(out_edges.get(f['name'], ()))} | "
            f"{len(in_edges.get(f['name'], ()))} | `{f['file']}` |"
        )
    top_in = sorted(funcs, key=lambda f: len(in_edges.get(f["name"], ())), reverse=True)[:15]
    lines += ["", "## Funções mais chamadas", "", "| Função | Chamadores |", "|---|---:|"]
    for f in top_in:
        lines.append(f"| `{f['name']}` (`{f['address_hex']}`) | {len(in_edges.get(f['name'], ()))} |")
    (DERIVED / "INDEX.md").write_text("\n".join(lines) + "\n")

    # --- call graph ------------------------------------------------------
    entry_fn = next((f["name"] for f in funcs if f["address"] == ENTRY_ADDR), None)
    graph = {
        "target_sha256": index["target_sha256"],
        "entry": entry_fn,
        "nodes": [{"name": f["name"], "address": f["address_hex"],
                   "size": f["size"], "file": f["file"]} for f in funcs],
        "edges": sorted(
            ({"from": src, "to": dst} for src, dsts in out_edges.items() for dst in dsts),
            key=lambda e: (e["from"], e["to"]),
        ),
    }
    (DERIVED / "callgraph.json").write_text(json.dumps(graph, indent=2) + "\n")

    print(f"functions={len(funcs)} edges={len(graph['edges'])} "
          f"entry={graph['entry']} output={DERIVED}")


if __name__ == "__main__":
    main()

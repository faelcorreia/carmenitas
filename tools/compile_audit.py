#!/usr/bin/env python3
"""Auditoria de compilacao do pseudocodigo do Ghidra.

O pseudocodigo NAO e o codigo-fonte original e NAO e executavel fora do DOS:
ele contem acessos a enderecos absolutos de DS, argumentos que o decompilador
perdeu nos registradores (in_AX/in_BX/...), chamadas INT 21h/INT 10h e portas
de hardware.  Mesmo assim, e util provar que cada funcao e C sintaticamente
valido e que o compilador a consegue transformar em codigo objeto.

Este script gera, para cada funcao:

  build/compile-audit/src/<endereco>.c
      a funcao original + um shim de compatibilidade + declaracoes dos
      simbolos pseudo-Ghidra (s_..., DAT_..., uRam...).

Depois compila cada arquivo com `gcc -std=gnu89 -c` e escreve um relatorio em
build/compile-audit/REPORT.md.

O resultado "compila" aqui significa: sintaxe e tipos aceitos pelo GCC no
Linux.  Nao significa que o binario resultante rode ou reproduza o jogo; para
isso e preciso reimplementar/religar a camada DOS (ver REPORT.md).

Uso:
    python3 -I tools/compile_audit.py [--cc gcc] [--syntax-only]
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "extracted" / "1986" / "ghidra-named" / "functions"
OUT = ROOT / "build" / "compile-audit"

SHIM = r"""
#ifndef GHIDRA_COMPAT_H
#define GHIDRA_COMPAT_H
/* Shim apenas para auditoria sintatica. Nao emula DOS. */
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

typedef uint8_t  undefined;
typedef uint8_t  undefined1;
typedef uint16_t undefined2;
typedef uint32_t undefined4;
typedef uint8_t  byte;
typedef uint16_t word;
typedef uint32_t dword;
typedef unsigned int uint;
typedef uint32_t ulong;
typedef int int16;
typedef unsigned short ushort;

#define __cdecl16near
#define __stdcall16near
#define __cdecl16far
#define __stdcall16far

/* O Ghidra chama ponteiros de codigo como `code`.  Assinatura antiga
 * (sem prototipo) para aceitar zero ou mais argumentos, como no DOS. */
typedef int (*code)();

#define CONCAT11(a,b) ((uint16_t)((((uint16_t)(uint8_t)(a))<<8)|(uint8_t)(b)))
#define CONCAT12(a,b) ((uint32_t)((((uint32_t)(uint8_t)(a))<<16)|(uint16_t)(b)))
#define CONCAT21(a,b) CONCAT12(a,b)
#define CONCAT22(a,b) ((uint32_t)((((uint32_t)(uint16_t)(a))<<16)|(uint16_t)(b)))
#define CONCAT31(a,b) ((uint32_t)((((uint32_t)(uint8_t)(a))<<24)|(uint32_t)(b)))
#define CONCAT44(a,b) ((uint64_t)((((uint64_t)(uint32_t)(a))<<32)|(uint32_t)(b)))
#define SUB41(x,n) ((uint8_t)((uint32_t)(x)>>((n)*8)))
#define SUB42(x,n) ((uint16_t)((uint32_t)(x)>>((n)*8)))
#define CARRY2(a,b) ((uint32_t)(a)+(uint32_t)(b) > 0xffffu)
#define CARRY4(a,b) ((uint64_t)(a)+(uint64_t)(b) > 0xffffffffu)
#define SBORROW2(a,b) 0
#define SBORROW4(a,b) 0
#define LOCK()
#define UNLOCK()

/* Interrupcoes/portas viram stubs.  So existem para o compilador aceitar. */
static inline int  swi(int n) { (void)n; return 0; }
static inline int  in(int p) { (void)p; return 0; }
static inline void out(int p, int v) { (void)p; (void)v; }
#endif
"""

SYMBOL_RE = re.compile(r"\b[A-Za-z_][A-Za-z0-9_]*\b")


def pseudo_symbols(all_text: str) -> list[str]:
    """Declara os simbolos que o Ghidra inventa para dados nao tipados."""
    decls: list[str] = []
    for n in sorted(set(SYMBOL_RE.findall(all_text))):
        if n == "s_limps_0000_040c":
            # O decompilador acessa este simbolo como se fosse um struct.
            decls.append(
                "static struct { undefined _pad[4]; undefined2 _4_2_; } "
                f"{n};"
            )
        elif n.startswith("s_"):
            decls.append(f"static unsigned char {n}[512];")
        elif re.fullmatch(r"uRam[0-9a-fA-F]+", n):
            decls.append(f"static uint32_t {n};")
        elif re.fullmatch(r"puRam[0-9a-fA-F]+", n):
            decls.append(f"static void *{n};")
        elif re.fullmatch(r"register0x[0-9a-fA-F]+", n):
            decls.append(f"static unsigned char {n}[65536];")
        elif re.fullmatch(r"DAT_[A-Za-z0-9_]+", n):
            decls.append(f"static unsigned char {n}[512];")
        elif n == "stack0xffee":
            decls.append("static unsigned char stack0xffee[2];")
    return decls


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cc", default="gcc")
    ap.add_argument("--syntax-only", action="store_true")
    args = ap.parse_args()

    files = sorted(SRC.glob("*.c"), key=lambda p: int(p.stem, 16))
    if not files:
        print(f"nada em {SRC}; rode tools/rename_decompiled.py primeiro",
              file=sys.stderr)
        return 2

    fn_names = {
        m.group(1)
        for p in files
        if (m := re.search(r"// name: (\w+)", p.read_text(encoding="utf-8")))
    }
    all_text = "\n".join(p.read_text(encoding="utf-8") for p in files)
    decls = "\n".join(pseudo_symbols(all_text))

    if OUT.exists():
        shutil.rmtree(OUT)
    src_dir = OUT / "src"
    src_dir.mkdir(parents=True)
    (OUT / "shim.h").write_text(SHIM.lstrip(), encoding="utf-8")

    results = []
    for path in files:
        text = path.read_text(encoding="utf-8")
        own = (re.search(r"// name: (\w+)", text) or [None, None])[1]
        calls = set(re.findall(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*\(", text))
        protos = "\n".join(
            f"int {c}();" for c in sorted(calls & fn_names) if c != own
        )
        header = (
            "/* Gerado por tools/compile_audit.py. Artefato de auditoria:\n"
            " * NAO representa o codigo-fonte original e NAO e executavel. */\n"
            '#include "../shim.h"\n'
            + decls
            + "\n"
            + protos
            + "\n"
        )
        dst = src_dir / f"{path.stem}.c"
        dst.write_text(header + text, encoding="utf-8")

        obj = OUT / f"{path.stem}.o"
        if args.syntax_only:
            cmd = [args.cc, "-std=gnu89", "-w", "-fsyntax-only", str(dst)]
        else:
            cmd = [args.cc, "-std=gnu89", "-w", "-c", str(dst), "-o", str(obj)]
        cp = subprocess.run(cmd, capture_output=True, text=True)
        results.append((path.stem, cp.returncode, cp.stderr))

    ok = sum(1 for _, rc, _ in results if rc == 0)
    bad = [(a, e) for a, rc, e in results if rc != 0]
    report = [
        "# Auditoria de compilação do pseudocódigo",
        "",
        f"- Funções: **{len(results)}**",
        f"- Compiladas: **{ok}**",
        f"- Falhas: **{len(bad)}**",
        f"- Compilador: `{args.cc}` (`-std=gnu89`"
        + (", `-fsyntax-only`" if args.syntax_only else ", `-c`") + ")",
        "",
        "## O que foi verificado",
        "",
        "Cada função foi colocada em uma unidade de tradução própria, com:",
        "",
        "- typedefs do Ghidra (`undefined*`, `uint`, `ulong`, ...);",
        "- macros vazias para `LOCK`/`UNLOCK` e convenções de chamada;",
        "- stubs para `swi`/`in`/`out`;",
        "- declarações dos símbolos pseudo-Ghidra (`s_*`, `DAT_*`, `uRam*`);",
        "- protótipos antigos (`int f();`) para chamadas entre funções.",
        "",
        "Isso prova que o pseudocódigo é C sintaticamente válido e que o GCC",
        "gera código objeto para ele no Linux. **Não** prova que ele executa:",
        "os acessos `*(int *)0x1aa` são endereços absolutos de DS, os",
        "argumentos em `in_AX`/`in_BX`/... não foram recuperados, e as",
        "chamadas `INT 10h`/`INT 21h`/portas são stubs. Para rodar a lógica",
        "no Linux é necessário reimplementar a camada DOS (memória DS de 64 KiB",
        "e serviços de arquivo/vídeo) ou reescrever o núcleo em C/GDScript.",
        "",
        "## Falhas",
        "",
    ]
    if bad:
        for addr, err in bad:
            report += [f"### `{addr}`", "", "```", err.strip()[:4000], "```", ""]
    else:
        report.append("Nenhuma.")
        report.append("")
    (OUT / "REPORT.md").write_text("\n".join(report) + "\n", encoding="utf-8")
    print(f"funções={len(results)} compiladas={ok} falhas={len(bad)}")
    print(f"relatório: {OUT / 'REPORT.md'}")
    return 0 if not bad else 1


if __name__ == "__main__":
    raise SystemExit(main())

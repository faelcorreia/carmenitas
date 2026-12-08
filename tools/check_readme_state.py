#!/usr/bin/env python3
"""Guarda da regra do README: a secao `## Estado atual` existe e foi atualizada.

A regra do repositorio e atualizar a secao de estado atual do `README.md` a
cada avanco. Este script tem duas checagens independentes:

* `README.md` existe e contem o titulo de nivel 2 `## Estado atual`;
* a mudanca atual (staged ou contra uma referencia) inclui `README.md`.

Uso:

    python3 -I tools/check_readme_state.py
    python3 -I tools/check_readme_state.py --staged
    python3 -I tools/check_readme_state.py --base origin/main

O codigo de saida e 0 quando tudo passa e 1 quando alguma checagem falha.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath
from typing import Iterable, Sequence

STATE_HEADING = "## Estado atual"
STATE_HEADING_RE = re.compile(r"^##\s+Estado atual\s*$", re.MULTILINE)
README_NAME = "README.md"


def has_state_section(text: str) -> bool:
    """Retorna True se o texto tem a secao `## Estado atual`."""
    return STATE_HEADING_RE.search(text) is not None


def normalize_repo_path(path: str) -> str:
    """Normaliza um caminho relativo do git para a forma POSIX."""
    return PurePosixPath(path.replace("\\", "/")).as_posix()


def readme_in_changed_files(paths: Iterable[str]) -> bool:
    """Retorna True quando `README.md` da raiz esta entre os caminhos."""
    return any(normalize_repo_path(path) == README_NAME for path in paths)


def readme_problem(readme: Path) -> str | None:
    """Retorna a mensagem do primeiro problema do README, ou None."""
    if not readme.is_file():
        return f"{readme} nao existe"
    try:
        text = readme.read_text(encoding="utf-8")
    except OSError as exc:
        return f"nao foi possivel ler {readme}: {exc}"
    if not has_state_section(text):
        return f"{readme} nao contem a secao '{STATE_HEADING}'"
    return None


def changed_files(
    base: str | None = None,
    *,
    staged: bool = False,
    cwd: Path | None = None,
) -> list[str]:
    """Lista os caminhos alterados no diff staged ou contra `base`."""
    if staged and base:
        raise ValueError("use --staged ou --base, nao os dois")
    if not staged and not base:
        return []

    command = ["git", "diff", "--name-only"]
    if staged:
        command.append("--cached")
    else:
        command.append(f"{base}...HEAD")

    completed = subprocess.run(
        command,
        cwd=cwd,
        capture_output=True,
        text=True,
        check=False,
    )
    if completed.returncode != 0:
        detail = completed.stderr.strip() or completed.stdout.strip()
        target = "o indice" if staged else f"a referencia {base!r}"
        raise RuntimeError(
            f"git diff contra {target} falhou"
            + (f": {detail}" if detail else "")
        )
    return [line for line in completed.stdout.splitlines() if line.strip()]


def check(
    root: Path,
    *,
    base: str | None = None,
    staged: bool = False,
) -> list[str]:
    """Roda as checagens e devolve a lista de erros encontrados."""
    errors: list[str] = []

    problem = readme_problem(root / README_NAME)
    if problem is not None:
        errors.append(problem)

    if not base and not staged:
        return errors

    try:
        paths = changed_files(base, staged=staged, cwd=root)
    except (RuntimeError, ValueError) as exc:
        errors.append(str(exc))
        return errors

    if not readme_in_changed_files(paths):
        if staged:
            where = "no diff preparado (--staged)"
            hint = "Atualize o README.md e adicione-o com `git add README.md`."
        else:
            where = f"no diff contra {base}"
            hint = (
                "O estado atual deve mudar em todo avanco. Atualize a secao "
                f"'{STATE_HEADING}' do README.md."
            )
        errors.append(f"README.md nao aparece {where}. {hint}")

    return errors


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Valida a secao '## Estado atual' do README.md.",
    )
    group = parser.add_mutually_exclusive_group()
    group.add_argument(
        "--base",
        metavar="REF",
        help="referencia de base; usa `git diff --name-only REF...HEAD`",
    )
    group.add_argument(
        "--staged",
        action="store_true",
        help="valida o diff preparado com `git diff --cached --name-only`",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    root = Path(__file__).resolve().parent.parent

    errors = check(root, base=args.base, staged=args.staged)
    if errors:
        print("check_readme_state: FALHOU", file=sys.stderr)
        for error in errors:
            print(f"- {error}", file=sys.stderr)
        print(
            "Atualize o README.md na secao '## Estado atual' antes de "
            "commitar ou abrir o PR.",
            file=sys.stderr,
        )
        return 1

    detail = ""
    if args.staged:
        detail = " e o README.md esta no diff preparado"
    elif args.base:
        detail = f" e o README.md esta no diff contra {args.base}"
    print(f"check_readme_state: OK ({STATE_HEADING!r} presente{detail})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

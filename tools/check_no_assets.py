#!/usr/bin/env python3
"""Guarda do repositorio: nenhum asset ou binario do jogo entra no git.

Duas regras:

* extensao de binario/asset do jogo (`.EXE`, `.DAT`, `.CIT`, `.BIN`, `.BMP`,
  imagens, audio, arquivos compactados etc.) nao pode estar versionada;
* dentro de `assets/originals/` e `assets/extracted/` so entram `README.md` e
  `manifest.json`; dentro de `godot/assets/generated*/` so entra `README.md`.

A logo do projeto em `docs/brand/` e a excecao para imagens. A lista de
extensoes e de pastas e fixa no codigo; este guarda nao le configuracao.

Uso:

    python3 -I tools/check_no_assets.py
"""

from __future__ import annotations

import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from typing import Iterable

# Extensoes de binarios e assets originais ou derivados. A comparacao e
# feita em minusculas.
FORBIDDEN_EXTENSIONS = frozenset(
    {
        ".exe",
        ".com",
        ".dll",
        ".bin",
        ".dat",
        ".cit",
        ".bmp",
        ".pcx",
        ".png",
        ".gif",
        ".jpg",
        ".jpeg",
        ".tga",
        ".wav",
        ".voc",
        ".mid",
        ".midi",
        ".mp3",
        ".ogg",
        ".flac",
        ".zip",
        ".7z",
        ".rar",
        ".gz",
        ".tar",
        ".iso",
        ".img",
        ".apk",
        ".pck",
        ".wasm",
    }
)

ORIGINALS_DIR = "assets/originals/"
EXTRACTED_DIR = "assets/extracted/"
GENERATED_DIRS = (
    "godot/assets/generated/",
    "godot/assets/generated-1990/",
)
DATA_DIR = "data/"
BRAND_DIR = "docs/brand/"
BRAND_IMAGE_EXTENSIONS = frozenset({".png", ".svg", ".jpg", ".jpeg", ".webp"})
ASSET_README_AND_MANIFEST = frozenset({"README.md", "manifest.json"})
GENERATED_ALLOWED = frozenset({"README.md"})
DATA_ALLOWED = frozenset({"README.md"})


@dataclass(frozen=True)
class Violation:
    path: str
    reason: str


def normalize_repo_path(path: str) -> str:
    """Normaliza um caminho relativo do git para a forma POSIX."""
    return PurePosixPath(path.replace("\\", "/")).as_posix()


def is_brand_image(path: str) -> bool:
    normalized = normalize_repo_path(path)
    if not normalized.startswith(BRAND_DIR):
        return False
    return PurePosixPath(normalized).suffix.lower() in BRAND_IMAGE_EXTENSIONS


def inside(path: str, directory: str) -> bool:
    return normalize_repo_path(path).startswith(directory)


def violation_reason(path: str) -> str | None:
    """Retorna o motivo da violacao, ou None quando o caminho e permitido."""
    normalized = normalize_repo_path(path)
    if not normalized or normalized == ".":
        return "caminho vazio"

    if is_brand_image(normalized):
        return None

    name = PurePosixPath(normalized).name
    suffix = PurePosixPath(normalized).suffix.lower()

    if suffix in FORBIDDEN_EXTENSIONS:
        return f"extensao proibida ({suffix}); asset ou binario do jogo"

    if inside(normalized, ORIGINALS_DIR) or inside(normalized, EXTRACTED_DIR):
        if name in ASSET_README_AND_MANIFEST:
            return None
        return (
            "somente README.md e manifest.json podem ser versionados em "
            f"{ORIGINALS_DIR} ou {EXTRACTED_DIR}"
        )

    if any(inside(normalized, directory) for directory in GENERATED_DIRS):
        if name in GENERATED_ALLOWED:
            return None
        return (
            "somente README.md pode ser versionado em "
            "godot/assets/generated*/"
        )

    if inside(normalized, DATA_DIR):
        if name in DATA_ALLOWED:
            return None
        return (
            "somente README.md pode ser versionado em data/; "
            "o pack e gerado pelo usuario e nao entra no git"
        )

    return None


def find_violations(paths: Iterable[str]) -> list[Violation]:
    """Filtra caminhos e devolve as violacoes ordenadas por caminho."""
    violations = []
    for path in paths:
        reason = violation_reason(path)
        if reason is not None:
            violations.append(Violation(normalize_repo_path(path), reason))
    return sorted(violations, key=lambda item: item.path)


def tracked_files(root: Path) -> list[str]:
    """Le `git ls-files -z` e devolve os caminhos versionados."""
    completed = subprocess.run(
        ["git", "ls-files", "-z"],
        cwd=root,
        capture_output=True,
        check=False,
    )
    if completed.returncode != 0:
        detail = completed.stderr.decode("utf-8", "replace").strip()
        raise RuntimeError(
            "git ls-files falhou" + (f": {detail}" if detail else "")
        )
    return [
        raw.decode("utf-8", "surrogateescape")
        for raw in completed.stdout.split(b"\0")
        if raw
    ]


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    try:
        paths = tracked_files(root)
    except RuntimeError as exc:
        print(f"check_no_assets: FALHOU: {exc}", file=sys.stderr)
        return 1

    violations = find_violations(paths)
    if violations:
        print(
            f"check_no_assets: FALHOU ({len(violations)} arquivo(s) proibido(s))",
            file=sys.stderr,
        )
        for violation in violations:
            print(f"- {violation.path}: {violation.reason}", file=sys.stderr)
        print(
            "Remova o arquivo do git e mantenha assets originais/derivados "
            "fora do repositorio (ver PUBLISHING.md).",
            file=sys.stderr,
        )
        return 1

    print(f"check_no_assets: OK ({len(paths)} arquivo(s) versionado(s) conferido(s))")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

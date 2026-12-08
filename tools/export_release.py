#!/usr/bin/env python3
"""Exporta os binarios unicos de Linux e Windows para uma release.

O projeto Godot precisa dos presets `Linux` e `Windows Desktop` em
`godot/export_presets.cfg`, ambos com `binary_format/embed_pck=true`. Este
script confere os templates de exportacao, cria o diretorio de saida, roda os
dois exports e imprime caminho, tamanho e SHA-256 de cada binario. Um `.pck`
ao lado do executavel e tratado como falha: a release publica so o binario.

Uso:

    python3 -I tools/export_release.py --out dist
    python3 -I tools/export_release.py \
        --godot /usr/local/bin/godot --out dist --version v0.1.0
"""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Sequence

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "godot"
PRESETS_CFG = PROJECT / "export_presets.cfg"

# preset -> nome fixo do binario publicado
PRESETS = {
    "Linux": "carmenitas-linux-x86_64",
    "Windows Desktop": "carmenitas-windows-x86_64.exe",
}

# preset -> arquivo de template de release necessario
REQUIRED_TEMPLATES = {
    "Linux": "linux_release.x86_64",
    "Windows Desktop": "windows_release_x86_64.exe",
}


def parse_template_version(godot_version: str) -> str:
    """Deriva `4.7.2.stable` a partir de `4.7.2.stable.arch_linux...`."""
    match = re.match(r"^(\d+\.\d+\.\d+)\.([a-z]+)", godot_version.strip())
    if match is None:
        raise ValueError(f"versao do Godot inesperada: {godot_version!r}")
    return f"{match.group(1)}.{match.group(2)}"


def configured_presets(cfg_text: str) -> set[str]:
    """Le os nomes de preset declarados em `export_presets.cfg`."""
    return set(re.findall(r'^name\s*=\s*"([^"]+)"\s*$', cfg_text, re.MULTILINE))


def templates_dir(version: str, platform: str | None = None) -> Path:
    """Diretorio padrao de templates de exportacao do Godot."""
    platform = platform or sys.platform
    if platform.startswith("linux"):
        xdg_data = os.environ.get("XDG_DATA_HOME")
        base = Path(xdg_data) if xdg_data else Path.home() / ".local" / "share"
        return base / "godot" / "export_templates" / version
    if platform == "darwin":
        return (
            Path.home()
            / "Library"
            / "Application Support"
            / "Godot"
            / "export_templates"
            / version
        )
    if platform.startswith("win"):
        appdata = os.environ.get("APPDATA")
        if not appdata:
            raise RuntimeError("APPDATA nao definido; nao foi possivel achar os templates")
        return Path(appdata) / "Godot" / "export_templates" / version
    raise RuntimeError(f"plataforma nao suportada: {platform}")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def run(command: Sequence[str], *, cwd: Path) -> None:
    """Roda um comando e levanta RuntimeError com a saida em caso de falha."""
    try:
        completed = subprocess.run(
            list(command),
            cwd=cwd,
            capture_output=True,
            text=True,
            check=False,
        )
    except FileNotFoundError as exc:
        raise RuntimeError(f"comando nao encontrado: {exc.filename}") from exc
    if completed.returncode != 0:
        detail = "\n".join(
            part.strip() for part in (completed.stdout, completed.stderr) if part.strip()
        )
        message = f"comando falhou (codigo {completed.returncode}): {' '.join(command)}"
        if detail:
            message += f"\n{detail}"
        raise RuntimeError(message)


def godot_version(godot: str) -> str:
    """Retorna a string completa de versao impressa por `godot --version`."""
    try:
        completed = subprocess.run(
            [godot, "--version"],
            capture_output=True,
            text=True,
            check=False,
        )
    except FileNotFoundError as exc:
        raise RuntimeError(f"Godot nao encontrado: {godot}") from exc
    if completed.returncode != 0:
        detail = completed.stderr.strip() or completed.stdout.strip()
        raise RuntimeError(
            f"`{godot} --version` falhou"
            + (f": {detail}" if detail else "")
        )
    version = completed.stdout.strip()
    if not version:
        raise RuntimeError(f"`{godot} --version` nao imprimiu versao")
    return version


def check_templates(directory: Path) -> None:
    """Falha quando os templates de release nao estao instalados."""
    missing = []
    for filename in REQUIRED_TEMPLATES.values():
        path = directory / filename
        if not path.is_file() or path.stat().st_size == 0:
            missing.append(filename)
    if missing:
        raise RuntimeError(
            "templates de exportacao ausentes em "
            f"{directory}: {', '.join(sorted(missing))}\n"
            "Instale os templates da versao exata do Godot em "
            "~/.local/share/godot/export_templates/<versao>/ "
            "(ver docs/release.md)."
        )


def check_presets() -> None:
    """Confere que os dois presets esperados existem no projeto."""
    if not PRESETS_CFG.is_file():
        raise RuntimeError(f"presets de exportacao ausentes: {PRESETS_CFG}")
    names = configured_presets(PRESETS_CFG.read_text(encoding="utf-8"))
    missing = [preset for preset in PRESETS if preset not in names]
    if missing:
        raise RuntimeError(
            "presets de exportacao ausentes em "
            f"{PRESETS_CFG}: {', '.join(missing)}"
        )


def export_release(
    *,
    out: Path,
    godot: str,
    version: str | None = None,
) -> list[tuple[Path, int, str]]:
    """Roda importacao e os dois exports, devolvendo (caminho, bytes, sha256)."""
    check_presets()

    full_version = godot_version(godot)
    template_version = parse_template_version(full_version)
    template_directory = templates_dir(template_version)
    if not template_directory.is_dir():
        raise RuntimeError(
            f"diretorio de templates ausente: {template_directory}\n"
            "Instale os templates da versao exata do Godot (ver docs/release.md)."
        )
    check_templates(template_directory)

    out.mkdir(parents=True, exist_ok=True)
    label = version or "sem versao"
    print(f"Godot: {full_version}")
    print(f"Templates: {template_directory}")
    print(f"Versao da release: {label}")
    print("Importando recursos do projeto...")
    run(
        [godot, "--headless", "--path", str(PROJECT), "--import"],
        cwd=ROOT,
    )

    results: list[tuple[Path, int, str]] = []
    for preset, filename in PRESETS.items():
        target = out / filename
        sidecar = Path(f"{target}.pck")
        target.unlink(missing_ok=True)
        sidecar.unlink(missing_ok=True)

        print(f"Exportando '{preset}' -> {target}")
        run(
            [
                godot,
                "--headless",
                "--path",
                str(PROJECT),
                "--export-release",
                preset,
                str(target),
            ],
            cwd=ROOT,
        )

        if not target.is_file() or target.stat().st_size == 0:
            raise RuntimeError(f"o export '{preset}' nao gerou {target}")
        if sidecar.exists():
            raise RuntimeError(
                f"o preset '{preset}' gerou {sidecar.name} ao lado do binario; "
                "confirme binary_format/embed_pck=true para publicar um "
                "binario unico."
            )

        results.append((target, target.stat().st_size, sha256_file(target)))

    return results


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Exporta os binarios Linux e Windows da release.",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=Path("dist"),
        help="diretorio de saida (padrao: dist)",
    )
    parser.add_argument(
        "--godot",
        default="godot",
        help="executavel do Godot (padrao: godot)",
    )
    parser.add_argument(
        "--version",
        default=None,
        help="versao da release, usada apenas no relatorio (ex.: v0.1.0)",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    out = args.out
    if not out.is_absolute():
        out = Path.cwd() / out

    try:
        results = export_release(out=out, godot=args.godot, version=args.version)
    except (RuntimeError, ValueError) as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 1

    print("Exportacao concluida:")
    for path, size, digest in results:
        print(f"  {path} ({size} bytes) sha256={digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Testes do guarda de assets (`tools/check_no_assets.py`).

Todos os testes usam caminhos sinteticos, sem tocar no git nem em arquivos do
jogo.

Uso:

    python3 -I tests/test_check_no_assets.py
"""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import check_no_assets as guard  # noqa: E402


class ExtensionTest(unittest.TestCase):
    def test_original_binary_and_asset_extensions(self) -> None:
        for path in (
            "CARMEN.EXE",
            "CITIES.DAT",
            "cidade.CIT",
            "CARMEN.BIN",
            "TELA.BMP",
            "docs/screenshot.PNG",
            "audio/theme.WAV",
            "pack.zip",
        ):
            with self.subTest(path=path):
                self.assertIsNotNone(guard.violation_reason(path))

    def test_extension_is_case_insensitive(self) -> None:
        self.assertIsNotNone(guard.violation_reason("TELA.BmP"))

    def test_ordinary_project_files_are_allowed(self) -> None:
        for path in (
            "README.md",
            ".gitignore",
            "godot/project.godot",
            "godot/src/app/main.gd",
            "tools/check_no_assets.py",
            "tests/test_check_no_assets.py",
            "assets/originals/1986/manifest.json",
        ):
            with self.subTest(path=path):
                self.assertIsNone(guard.violation_reason(path))


class RestrictedDirectoryTest(unittest.TestCase):
    def test_originals_allow_only_readme_and_manifest(self) -> None:
        for path in (
            "assets/originals/README.md",
            "assets/originals/1986/README.md",
            "assets/originals/1986/manifest.json",
            "assets/originals/1992/manifest.json",
        ):
            with self.subTest(path=path):
                self.assertIsNone(guard.violation_reason(path))

    def test_originals_reject_other_files(self) -> None:
        for path in (
            "assets/originals/1986/notas.txt",
            "assets/originals/1986/dados.json",
            "assets/originals/1986/sub/CARMEN.DAT",
        ):
            with self.subTest(path=path):
                self.assertIsNotNone(guard.violation_reason(path))

    def test_extracted_allow_only_readme_and_manifest(self) -> None:
        for path in (
            "assets/extracted/README.md",
            "assets/extracted/1986/graphics/README.md",
            "assets/extracted/1990/manifest.json",
        ):
            with self.subTest(path=path):
                self.assertIsNone(guard.violation_reason(path))

    def test_extracted_rejects_other_files(self) -> None:
        for path in (
            "assets/extracted/1986/cit/cities.json",
            "assets/extracted/1986/graphics/logo.svg",
            "assets/extracted/1990/bmp/TELA.BMP",
        ):
            with self.subTest(path=path):
                self.assertIsNotNone(guard.violation_reason(path))

    def test_generated_packs_allow_only_readme(self) -> None:
        for path in (
            "godot/assets/generated/README.md",
            "godot/assets/generated-1990/README.md",
        ):
            with self.subTest(path=path):
                self.assertIsNone(guard.violation_reason(path))
        for path in (
            "godot/assets/generated/manifest.json",
            "godot/assets/generated/cities/a.json",
            "godot/assets/generated-1990/resources.json",
        ):
            with self.subTest(path=path):
                self.assertIsNotNone(guard.violation_reason(path))

    def test_data_allow_only_readme(self) -> None:
        self.assertIsNone(guard.violation_reason("data/README.md"))
        for path in (
            "data/1986/data/index.json",
            "data/1986/manifest.json",
            "data/1990/cities.json",
        ):
            with self.subTest(path=path):
                self.assertIsNotNone(guard.violation_reason(path))


class BrandTest(unittest.TestCase):
    def test_brand_logo_is_allowed(self) -> None:
        for path in (
            "docs/brand/logo.svg",
            "docs/brand/logo.png",
            "docs/brand/carmen.jpg",
            "docs/brand/avatar.webp",
        ):
            with self.subTest(path=path):
                self.assertIsNone(guard.violation_reason(path))

    def test_brand_does_not_allow_other_binaries(self) -> None:
        for path in (
            "docs/brand/CARMEN.EXE",
            "docs/brand/dados.bin",
            "docs/brand/pack.zip",
        ):
            with self.subTest(path=path):
                self.assertIsNotNone(guard.violation_reason(path))

    def test_non_image_brand_file_is_harmless(self) -> None:
        self.assertIsNone(guard.violation_reason("docs/brand/README.md"))


class FindViolationsTest(unittest.TestCase):
    def test_returns_sorted_violations(self) -> None:
        violations = guard.find_violations(
            [
                "README.md",
                "assets/originals/1986/x.txt",
                "TELA.BMP",
                "docs/README.md",
            ]
        )
        self.assertEqual(
            [violation.path for violation in violations],
            ["TELA.BMP", "assets/originals/1986/x.txt"],
        )

    def test_empty_input(self) -> None:
        self.assertEqual(guard.find_violations([]), [])


if __name__ == "__main__":
    unittest.main()

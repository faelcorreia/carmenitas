#!/usr/bin/env python3
"""Testes do guarda de README (`tools/check_readme_state.py`).

Cobrem a presenca da secao, o diff com e sem `README.md`, a exclusao de
outros `README.md` e o fluxo staged. O teste de diff usa um repositorio git
temporario, sem tocar no repositorio real.

Uso:

    python3 -I tests/test_check_readme_state.py
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import check_readme_state as guard  # noqa: E402


def git(cwd: Path, *args: str) -> None:
    subprocess.run(
        [
            "git",
            "-c",
            "core.hooksPath=/dev/null",
            "-c",
            "commit.gpgsign=false",
            *args,
        ],
        cwd=cwd,
        check=True,
        capture_output=True,
        text=True,
    )


class PureTest(unittest.TestCase):
    def test_state_section_present(self) -> None:
        self.assertTrue(
            guard.has_state_section("# Projeto\n\n## Estado atual\n\ntexto\n")
        )

    def test_state_section_with_trailing_spaces(self) -> None:
        self.assertTrue(guard.has_state_section("## Estado atual   \n"))

    def test_state_section_absent(self) -> None:
        self.assertFalse(guard.has_state_section("# Projeto\n\n## Outra secao\n"))

    def test_state_section_is_exact_heading(self) -> None:
        self.assertFalse(guard.has_state_section("### Estado atual\n"))
        self.assertFalse(guard.has_state_section("# Estado atual\n"))
        self.assertFalse(guard.has_state_section("## Estado atual do projeto\n"))
        self.assertFalse(guard.has_state_section("## Estado Atual\n"))

    def test_readme_in_changed_files(self) -> None:
        self.assertTrue(guard.readme_in_changed_files(["README.md"]))
        self.assertTrue(guard.readme_in_changed_files(["src/a.py", "README.md"]))

    def test_other_readme_does_not_count(self) -> None:
        self.assertFalse(guard.readme_in_changed_files(["docs/README.md"]))
        self.assertFalse(guard.readme_in_changed_files(["godot/README.md"]))
        self.assertFalse(guard.readme_in_changed_files(["README.md.bak"]))
        self.assertFalse(guard.readme_in_changed_files(["outro/README.md"]))

    def test_normalizes_separators(self) -> None:
        self.assertTrue(guard.readme_in_changed_files(["./README.md"]))
        self.assertTrue(guard.readme_in_changed_files(["README.md"]))


class RepositoryTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        git(self.root, "init", "-q")
        git(self.root, "config", "user.email", "test@example.invalid")
        git(self.root, "config", "user.name", "Test")
        self.write("README.md", "# Projeto\n\n## Estado atual\n\nversao 1\n")
        self.commit("inicial")

    def write(self, name: str, text: str) -> None:
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def commit(self, message: str) -> None:
        git(self.root, "add", "-A")
        git(self.root, "commit", "-q", "-m", message)

    def test_presence_only_passes(self) -> None:
        self.assertEqual(guard.check(self.root), [])

    def test_missing_section_fails(self) -> None:
        self.write("README.md", "# Projeto\n\nsem estado\n")
        errors = guard.check(self.root)
        self.assertEqual(len(errors), 1)
        self.assertIn("Estado atual", errors[0])

    def test_missing_readme_fails(self) -> None:
        (self.root / "README.md").unlink()
        errors = guard.check(self.root)
        self.assertEqual(len(errors), 1)
        self.assertIn("nao existe", errors[0])

    def test_base_without_readme_change_fails(self) -> None:
        self.write("outro.txt", "mudanca\n")
        self.commit("outra mudanca")
        errors = guard.check(self.root, base="HEAD~1")
        self.assertEqual(len(errors), 1)
        self.assertIn("README.md nao aparece", errors[0])

    def test_base_with_readme_change_passes(self) -> None:
        self.write("README.md", "# Projeto\n\n## Estado atual\n\nversao 2\n")
        self.commit("atualiza estado")
        self.assertEqual(guard.check(self.root, base="HEAD~1"), [])

    def test_docs_readme_does_not_satisfy_base(self) -> None:
        self.write("docs/README.md", "# Documentacao\n")
        self.commit("adiciona readme de docs")
        errors = guard.check(self.root, base="HEAD~1")
        self.assertEqual(len(errors), 1)
        self.assertIn("README.md nao aparece", errors[0])

    def test_staged_without_readme_fails(self) -> None:
        self.write("outro.txt", "mudanca\n")
        git(self.root, "add", "outro.txt")
        errors = guard.check(self.root, staged=True)
        self.assertEqual(len(errors), 1)
        self.assertIn("diff preparado", errors[0])

    def test_staged_with_readme_passes(self) -> None:
        self.write("README.md", "# Projeto\n\n## Estado atual\n\nversao 2\n")
        git(self.root, "add", "README.md")
        self.assertEqual(guard.check(self.root, staged=True), [])

    def test_bad_base_reports_error(self) -> None:
        errors = guard.check(self.root, base="ref-que-nao-existe")
        self.assertEqual(len(errors), 1)
        self.assertIn("git diff", errors[0])

    def test_staged_and_base_are_mutually_exclusive(self) -> None:
        with self.assertRaises(ValueError):
            guard.changed_files("HEAD~1", staged=True, cwd=self.root)


if __name__ == "__main__":
    unittest.main()

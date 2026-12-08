import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import make_logo  # noqa: E402


class LogoTest(unittest.TestCase):
    def test_svg_is_self_contained_and_uses_the_palette(self) -> None:
        svg = make_logo.build_svg()
        self.assertIn('viewBox="0 0 1200 400"', svg)
        self.assertIn(make_logo.RED, svg)
        self.assertIn(make_logo.BLACK, svg)
        self.assertNotIn("xlink:href", svg)
        self.assertNotIn("<image", svg)

    def test_svg_is_deterministic(self) -> None:
        self.assertEqual(make_logo.build_svg(), make_logo.build_svg())

    def test_write_outputs_skips_png_without_renderer(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            written = make_logo.write_outputs(Path(tmp), render=False)
            self.assertEqual([path.name for path in written], ["logo.svg"])
            self.assertTrue((Path(tmp) / "logo.svg").is_file())
            self.assertFalse((Path(tmp) / "logo.png").exists())


if __name__ == "__main__":
    unittest.main()

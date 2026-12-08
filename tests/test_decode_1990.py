#!/usr/bin/env python3
"""Testes do decodificador 1990 (`tools/decode_1990.py`).

As fixtures sao sinteticas: nenhum arquivo do jogo e versionado nem
necessario. O teste de integracao usa a imagem descompactada e os `.DAT`
locais quando existem e e pulado caso contrario.

Uso:

    python3 -I tests/test_decode_1990.py
"""
from __future__ import annotations

import struct
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import decode_1990 as decoder  # noqa: E402


def build_container(records: list[tuple[int, bytes]]) -> bytes:
    body = bytearray(b"\x00" * 6)
    entries = []
    offset = 6
    for record_id, payload in records:
        entries.append((record_id, offset, len(payload)))
        body += payload
        offset += len(payload)
    trailer_offset = len(body)
    body += struct.pack("<H", len(entries))
    for record_id, offset, length in entries:
        body += struct.pack("<HIH", record_id, offset, length)
    struct.pack_into("<IH", body, 0, trailer_offset, len(body) - trailer_offset)
    return bytes(body)


def lzss_literals(values: bytes) -> bytes:
    """Gera um stream LZSS so de literais (flags LSB, um byte por grupo)."""
    out = bytearray()
    for start in range(0, len(values), 8):
        chunk = values[start:start + 8]
        flags = 0
        for bit, _ in enumerate(chunk):
            flags |= 1 << bit
        out.append(flags)
        out += chunk
    return bytes(out)


class ContainerTest(unittest.TestCase):
    def test_parses_synthetic_container(self) -> None:
        data = build_container([(7, b"abc"), (9, b"hello!")])
        records, parsed = decoder.read_container(_write_temp(data))
        self.assertEqual(records, {7: (6, 3), 9: (9, 6)})
        self.assertEqual(parsed[6:9], b"abc")

    def test_rejects_truncated_trailer(self) -> None:
        data = build_container([(1, b"x")])
        with self.assertRaises(decoder.FormatError):
            decoder.read_container(_write_temp(data[:-3]))


class LzssTest(unittest.TestCase):
    def test_decodes_literals(self) -> None:
        values = b"Hello"
        stream = lzss_literals(values)
        self.assertEqual(decoder.lzss_decode(stream, len(values)), values)

    def test_decodes_match_from_ring(self) -> None:
        # 1 literal 'A' at ring position 0x3BE, then a 3-byte match there.
        stream = bytes([0b00000001, ord("A"), 0x03, 0xBE])
        self.assertEqual(decoder.lzss_decode(stream, 4), b"AAAA")

    def test_strided_places_columns(self) -> None:
        values = b"abcd"
        stream = lzss_literals(values)
        out = decoder.lzss_decode(stream, 4, strided=True, height=2, stride=2)
        self.assertEqual(out, b"acbd")


class PackbitsTest(unittest.TestCase):
    def test_copy_and_repeat(self) -> None:
        data = bytes([0x02, 1, 2, 3, 0xFE, 9])
        self.assertEqual(decoder._packbits(data, 5), bytes([1, 2, 3, 9, 9]))


class PaletteAndTokenTest(unittest.TestCase):
    def test_reads_16_colour_palette(self) -> None:
        payload = bytearray([0x00, 0x01, 0x00, 0x10])
        for index in range(16):
            payload += bytes([index, index, index])
        palette = decoder.read_palette(bytes(payload))
        self.assertEqual(len(palette), 16)
        self.assertEqual(palette[0], [0, 0, 0])
        self.assertEqual(palette[15], [60, 60, 60])

    def test_expands_gendered_tokens(self) -> None:
        raw = "changed\x82money to \x83"
        self.assertEqual(
            decoder.expand_tokens(raw, "female"),
            "changed her money to  her ",
        )
        self.assertEqual(
            decoder.expand_tokens(raw, "male"),
            "changed his money to  him ",
        )


class CityMapTest(unittest.TestCase):
    def test_parses_map_record(self) -> None:
        payload = bytes([207, 35, 0, 170, 0]) + b"Athens\x00"
        parsed = decoder.read_city_map(payload)
        self.assertEqual(parsed["prefix"], 207)
        self.assertEqual(parsed["x"], 170)
        self.assertEqual(parsed["y"], 35)
        self.assertEqual(parsed["reserved"], 0)
        self.assertEqual(parsed["name"], "Athens")
        self.assertEqual(parsed["raw"], payload.hex())

    def test_rejects_short_map_record(self) -> None:
        with self.assertRaises(decoder.FormatError):
            decoder.read_city_map(b"\x00\x01")


class LocationTableTest(unittest.TestCase):
    def test_parses_location_categories(self) -> None:
        payload = bytes([174, 3, 0, 1, 0, 4, 0, 12])
        self.assertEqual(
            decoder.read_location_categories(payload), [1, 4, 12]
        )

    def test_rejects_truncated_location_categories(self) -> None:
        with self.assertRaises(decoder.FormatError):
            decoder.read_location_categories(bytes([174, 3, 0, 1]))


class ImageHeaderTest(unittest.TestCase):
    def test_raw_image(self) -> None:
        header = struct.pack("<HHH", 1, 8, 0x0000)
        payload = b"\x00" + header + b"Z"
        image = decoder.decode_image(payload)
        self.assertEqual(image["height"], 1)
        self.assertEqual(image["width"], 8)
        self.assertEqual(image["bpp"], 1)
        self.assertEqual(image["stride"], 1)
        self.assertEqual(image["pixels"], b"Z")

    def test_mode3_stays_linear(self) -> None:
        values = bytes([1, 2, 3, 4, 5, 6, 7, 8])
        header = struct.pack("<HHH", 2, 8, 0xB300)
        payload = b"\x00" + header + lzss_literals(values)
        image = decoder.decode_image(payload)
        self.assertEqual(image["mode"], 3)
        self.assertEqual(image["bpp"], 4)
        self.assertEqual(image["stride"], 4)
        self.assertEqual(image["pixels"], values)

    def test_mode4_writes_columns(self) -> None:
        # 4 bpp, 8 px wide -> stride 4; 2 rows -> 8 bytes. The stream lists
        # four columns of two bytes: (1,2) (3,4) (5,6) (7,8). The assembly
        # writes buffer[row * stride + column], so rows become 1,3,5,7 and
        # 2,4,6,8.
        values = bytes([1, 2, 3, 4, 5, 6, 7, 8])
        header = struct.pack("<HHH", 2, 8, 0xB400)
        payload = b"\x00" + header + lzss_literals(values)
        image = decoder.decode_image(payload)
        self.assertEqual(image["mode"], 4)
        self.assertEqual(image["bpp"], 4)
        self.assertEqual(image["stride"], 4)
        self.assertEqual(image["pixels"], bytes([1, 3, 5, 7, 2, 4, 6, 8]))


class IntegrationTest(unittest.TestCase):
    def test_self_test_when_original_files_exist(self) -> None:
        image = ROOT / "assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin"
        cities = ROOT / "assets/originals/1990/CITIES.DAT"
        if not image.exists() or not cities.exists():
            self.skipTest("original 1990 files are not present")
        table = decoder.read_text_table(image)
        locations = decoder.read_location_names(image)
        self.assertEqual(len(locations), 12)
        self.assertEqual(locations[0], "Bank")
        self.assertEqual(locations[-1], "Foreign Ministry")
        fonts = decoder.read_fonts(image)
        self.assertEqual([font["name"] for font in fonts],
                         ["small", "body", "narrow"])
        body = next(font for font in fonts if font["name"] == "body")
        self.assertEqual((body["first"], body["last"]), (0x20, 0x83))
        self.assertEqual((body["baseline"], body["descender"]), (7, 2))
        body_glyphs = {glyph["code"]: glyph for glyph in body["glyphs"]}
        self.assertEqual(
            body_glyphs[ord("A")]["rows"],
            ["78", "cc", "cc", "fc", "cc", "cc", "cc"],
        )
        self.assertEqual(
            sum(body_glyphs[ord(char)]["step"] for char in "San Marino"), 65
        )
        narrow = next(font for font in fonts if font["name"] == "narrow")
        self.assertEqual(narrow["last"], 0x85)
        decoded = decoder.extract_cities(cities, table)
        self.assertEqual(len(decoded), 30)
        self.assertTrue(all(city.get("descriptions") for city in decoded))
        self.assertTrue(
            all(len(city.get("palette", [])) == 16 for city in decoded)
        )
        self.assertTrue(
            all(
                0 <= city["map"]["x"] < 300 and 0 <= city["map"]["y"] < 107
                for city in decoded
            )
        )
        self.assertEqual(
            (decoded[0]["map"]["x"], decoded[0]["map"]["y"]), (170, 35)
        )
        self.assertEqual(
            decoded[0]["categories"], [1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12]
        )
        self.assertFalse(
            [city["name"] for city in decoded if "graphic_error" in city]
        )
        graphics = [city["graphic"] for city in decoded]
        modes = {graphic["mode"] for graphic in graphics}
        self.assertTrue(modes <= {0, 1, 2, 3, 4})
        self.assertEqual(
            sum(1 for graphic in graphics if graphic["mode"] == 4), 11
        )
        for graphic in graphics:
            self.assertEqual(
                len(graphic["pixels"]),
                2 * graphic["stride"] * graphic["height"],
            )


def _write_temp(data: bytes) -> Path:
    import tempfile
    handle = tempfile.NamedTemporaryFile(delete=False, suffix=".dat")
    handle.write(data)
    handle.close()
    return Path(handle.name)


if __name__ == "__main__":
    unittest.main(verbosity=2)

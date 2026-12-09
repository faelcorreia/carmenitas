#!/usr/bin/env python3
"""Testes do pack do Deluxe 1992 (``tools/build_resource_pack_1992.py``).

As fixtures sao sinteticas: montam containers no formato provado, mas nenhum
conteudo do jogo e' copiado. O teste de integracao usa a copia local em
``assets/originals/1992`` e e' pulado quando ela nao existe.

Uso::

    python3 -I tests/test_build_resource_pack_1992.py
"""
from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import build_resource_pack_1992 as packer  # noqa: E402
import decode_1992_dat as decoder  # noqa: E402


def build_dat(groups: list[tuple[bytes, list[tuple[int, bytes, int, int]]]]) -> bytes:
    """Monta um container sintetico no formato agrupado de 1992."""
    body = bytearray(b"\x00" * decoder.HEADER_SIZE)
    payload_offsets: list[list[tuple[int, int, int, int, int]]] = []
    for tag, records in groups:
        assert len(tag) == 4
        entries = []
        for record_id, payload, record_type, pad in records:
            offset = len(body)
            body += payload
            body.append((0xFF - sum(payload)) & 0xFF)
            entries.append((record_id, offset, len(payload), record_type, pad))
        payload_offsets.append(entries)

    trailer_offset = len(body)
    trailer = bytearray(struct.pack("<H", len(groups)))
    trailer += b"\x00" * (decoder.GROUP_ENTRY_SIZE * len(groups))
    for index, (tag, _records) in enumerate(groups):
        group_offset = len(trailer)
        entries = payload_offsets[index]
        trailer += struct.pack("<H", len(entries))
        for record_id, offset, length, record_type, pad in entries:
            trailer += struct.pack("<HIHHB", record_id, offset, length, record_type, pad)
        struct.pack_into(
            "<4sH", trailer, 2 + index * decoder.GROUP_ENTRY_SIZE, tag, group_offset
        )
    struct.pack_into("<IH", body, 0, trailer_offset, len(trailer))
    return bytes(body + trailer)


def text_payload(*parts: str) -> bytes:
    """Payload de texto: 2 bytes de prefixo opaco + entradas NUL."""
    return b"\x00\x00" + "\x00".join(parts).encode("latin1")


def _villain_record(index: int) -> bytes:
    traits = [1 + (index + offset) % 4 for offset in range(6)]
    return (
        bytes([0x10 + index, 1 if index % 2 == 0 else 2])
        + bytes(traits)
        + struct.pack(">HH", 100 + index, 200 + index)
        + b"\x00"
        + f"Villain {index}".encode("latin1")
        + b"\x00"
    )


def _scene_groups(
    tag_ids: list[int], palette_count: int, shapes_per_scene: int
) -> list[tuple[bytes, list[tuple[int, bytes, int, int]]]]:
    return [
        (b"LSP\x00", [(scene_id, b"\x01\x02", 0, 0) for scene_id in tag_ids]),
        (b"RCS\x00", [(scene_id, b"\x03\x04", 0, 0) for scene_id in tag_ids]),
        (
            b"PAHS",
            [
                (
                    scene_id + 1 + offset,
                    b"\x10\x04" + bytes(6) + b"shape",
                    64,
                    0,
                )
                for scene_id in tag_ids
                for offset in range(shapes_per_scene)
            ],
        ),
        (
            b"LPHS",
            [(scene_id, bytes(55), 0, 0) for scene_id in tag_ids[:palette_count]],
        ),
    ]


def write_fixture(source: Path) -> None:
    source.mkdir(parents=True, exist_ok=True)
    country_ids = packer.COUNTRY_IDS

    countries = [f"Country {country_id}" for country_id in country_ids]
    capitals = [f"Capital {country_id}" for country_id in country_ids]

    lrts: list[tuple[int, bytes, int, int]] = [
        (packer.CAPITALS_BANK, text_payload(*capitals), 64, 0),
        (packer.LOCAL_NAMES_BANK, text_payload(*countries), 64, 0),
        (packer.ALPHABETICAL_BANK, text_payload(*sorted(countries)), 64, 0),
    ]
    ofni: list[tuple[int, bytes, int, int]] = []
    palettes: list[tuple[int, bytes, int, int]] = []
    shapes: list[tuple[int, bytes, int, int]] = []
    for country_id in country_ids:
        desc = [f"Paragraph {country_id}.{index}" for index in range(5)]
        lrts.extend(
            [
                (country_id + 1, text_payload(*desc), 64, 0),
                (country_id + 2, text_payload(f"attribute {country_id} a"), 64, 0),
                (country_id + 3, text_payload(f"object {country_id} o"), 64, 0),
                (country_id + 4, text_payload(f"witness {country_id} w"), 64, 0),
                (
                    country_id + 5,
                    text_payload(f"treasure {country_id} A", f"treasure {country_id} B"),
                    64,
                    0,
                ),
            ]
        )
        ofni.append((country_id, b"\x01\x02" + struct.pack("<H", country_id), 0, 0))
        palettes.append(
            (
                country_id + 6,
                bytes([1, 2, 3, 4, 5, 6, 7]) + bytes(range(48)),
                0,
                0,
            )
        )
        shapes.append(
            (country_id + 7, b"\x10\x04" + bytes(6) + b"map", 64, 0)
        )

    (source / "COUNTRY.DAT").write_bytes(
        build_dat(
            [
                (b"OFNI", ofni),
                (b"PAHS", shapes),
                (b"LPHS", palettes),
                (b"LRTS", lrts),
            ]
        )
    )
    (source / "CARMEN.DAT").write_bytes(
        build_dat(
            [
                (
                    b"LLIV",
                    [
                        (9020 + index, _villain_record(index), 0, 0)
                        for index in range(20)
                    ],
                )
            ]
        )
    )
    (source / "ENDS.DAT").write_bytes(
        build_dat(_scene_groups([40 + index * 10 for index in range(17)], 1, 2))
    )
    (source / "HENCH.DAT").write_bytes(
        build_dat(_scene_groups([22000 + index * 100 for index in range(15)], 2, 2))
    )
    (source / "DANGER.DAT").write_bytes(
        build_dat(_scene_groups([24000 + index * 100 for index in range(18)], 2, 2))
    )
    (source / "AUDIO.DAT").write_bytes(
        build_dat(_scene_groups([20000 + index * 100 for index in range(69)], 2, 2))
    )


class SyntheticPackTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls._temp = tempfile.TemporaryDirectory()
        base = Path(cls._temp.name)
        cls.source = base / "source"
        cls.out = base / "out"
        write_fixture(cls.source)
        packer.build(cls.source, cls.out)
        cls.pack = json.loads((cls.out / "pack.json").read_text(encoding="utf-8"))
        cls.manifest = json.loads(
            (cls.out / "manifest.json").read_text(encoding="utf-8")
        )

    @classmethod
    def tearDownClass(cls) -> None:
        cls._temp.cleanup()

    def test_counts(self) -> None:
        self.assertEqual(self.manifest["counts"], packer.EXPECTED_COUNTS)
        self.assertEqual(len(self.pack["locations"]), 45)
        self.assertEqual(len(self.pack["countries"]), 45)
        self.assertEqual(len(self.pack["villains"]), 20)
        for key, expected in (
            ("endings", 17),
            ("henchmen", 15),
            ("dangers", 18),
            ("audio", 69),
        ):
            self.assertEqual(self.pack["scenes"][key]["count"], expected)

    def test_location_fields(self) -> None:
        first = self.pack["locations"][0]
        self.assertEqual(first["country_id"], 1000)
        self.assertEqual(first["capital"], "Capital 1000")
        self.assertEqual(first["country"], "Country 1000")
        self.assertEqual(len(first["description"]), 5)
        self.assertEqual(first["treasures"], ["treasure 1000 A", "treasure 1000 B"])
        self.assertEqual(
            sorted(first["clues"]), ["attribute", "object", "witness"]
        )
        self.assertEqual(first["ofni"]["record_id"], 1000)
        self.assertTrue(first["ofni"]["hex"].startswith("0102"))
        self.assertEqual(len(first["palette"]["colors"]), 16)
        self.assertEqual(first["shape"]["record_id"], 1007)
        self.assertNotIn("payload", first["shape"])

    def test_country_ids_and_alphabetical_list(self) -> None:
        self.assertEqual(
            [location["country_id"] for location in self.pack["locations"]],
            list(range(1000, 5500, 100)),
        )
        self.assertEqual(self.pack["countries"], sorted(self.pack["countries"]))
        self.assertEqual(len(set(self.pack["countries"])), 45)

    def test_villains(self) -> None:
        villains = self.pack["villains"]
        self.assertEqual([villain["id"] for villain in villains],
                         list(range(9020, 9040)))
        first = villains[0]
        self.assertIn(first["sex"], (1, 2))
        self.assertEqual(len(first["traits"]), 6)
        self.assertTrue(all(1 <= trait <= 4 for trait in first["traits"]))
        self.assertEqual(first["x"], 100)
        self.assertEqual(first["y"], 200)
        self.assertEqual(first["name"], "Villain 0")

    def test_scene_ids_and_groups(self) -> None:
        endings = self.pack["scenes"]["endings"]
        self.assertEqual(
            endings["ids"], [40 + index * 10 for index in range(17)]
        )
        self.assertEqual(endings["file"], "ENDS.DAT")
        self.assertEqual(
            {tag: group["count"] for tag, group in endings["groups"].items()},
            {"LSP": 17, "RCS": 17, "PAHS": 34, "LPHS": 1},
        )
        self.assertEqual(len(self.pack["scenes"]["audio"]["ids"]), 69)

    def test_manifest(self) -> None:
        manifest = self.manifest
        self.assertEqual(manifest["format"], packer.PACK_FORMAT)
        self.assertEqual(manifest["version"], packer.PACK_VERSION)
        self.assertTrue(manifest["records"]["all_ok"])
        self.assertEqual(
            manifest["records"]["checksums_ok"], manifest["records"]["total"]
        )
        self.assertEqual(set(manifest["sources"]), set(packer.SOURCE_FILES))
        pack_meta = manifest["files"]["pack.json"]
        data = (self.out / "pack.json").read_bytes()
        self.assertEqual(pack_meta["size"], len(data))
        self.assertNotIn(str(ROOT), json.dumps(manifest))

    def test_source_hashes_match_files(self) -> None:
        import hashlib

        for name in packer.SOURCE_FILES:
            digest = hashlib.sha256((self.source / name).read_bytes()).hexdigest()
            self.assertEqual(self.manifest["sources"][name]["sha256"], digest)


class PureFunctionTest(unittest.TestCase):
    def test_decode_text_skips_two_byte_prefix(self) -> None:
        record = decoder.Record(
            record_id=1,
            offset=0,
            length=10,
            record_type=64,
            pad=0,
            payload=b"\xaa\xbbone\x00two",
        )
        self.assertEqual(packer.split_strings(packer.decode_text(record)),
                         ["one", "two"])

    def test_parse_villain_rejects_bad_trait(self) -> None:
        payload = (
            bytes([0x10, 1])
            + bytes([1, 2, 3, 4, 5, 9])
            + struct.pack(">HH", 100, 200)
            + b"\x00Name\x00"
        )
        record = decoder.Record(
            record_id=9020,
            offset=0,
            length=len(payload),
            record_type=0,
            pad=0,
            payload=payload,
        )
        with self.assertRaises(packer.PackError):
            packer.parse_villain(record)

    def test_output_policy(self) -> None:
        self.assertTrue(packer._allowed_out(ROOT / "build" / "1992" / "pack"))
        self.assertTrue(packer._allowed_out(ROOT / "data" / "1992"))
        self.assertTrue(packer._allowed_out(ROOT / "assets" / "extracted" / "x"))
        self.assertFalse(packer._allowed_out(ROOT / "reference" / "1992"))
        self.assertFalse(packer._allowed_out(ROOT / "tools"))

    def test_missing_source_fails(self) -> None:
        with tempfile.TemporaryDirectory() as name:
            with self.assertRaises(SystemExit):
                packer.load_sources(Path(name))


@unittest.skipUnless(
    (ROOT / "assets" / "originals" / "1992" / "COUNTRY.DAT").is_file(),
    "copia 1992 ausente",
)
class IntegrationTest(unittest.TestCase):
    def test_builds_real_pack(self) -> None:
        with tempfile.TemporaryDirectory() as name:
            out = Path(name) / "pack"
            packer.build(ROOT / "assets" / "originals" / "1992", out)
            pack = json.loads((out / "pack.json").read_text(encoding="utf-8"))
            manifest = json.loads(
                (out / "manifest.json").read_text(encoding="utf-8")
            )

        self.assertEqual(manifest["counts"], packer.EXPECTED_COUNTS)
        self.assertEqual(
            [location["country_id"] for location in pack["locations"]],
            list(range(1000, 5500, 100)),
        )
        self.assertEqual(pack["locations"][0]["capital"], "Athens")
        self.assertEqual(pack["locations"][0]["country"], "Greece")
        self.assertEqual(
            [villain["id"] for villain in pack["villains"]],
            list(range(9020, 9040)),
        )
        self.assertEqual(pack["scenes"]["endings"]["ids"][0], 40)
        self.assertEqual(pack["scenes"]["endings"]["ids"][-1], 19004)
        self.assertEqual(len(pack["scenes"]["audio"]["ids"]), 69)
        self.assertTrue(manifest["records"]["all_ok"])
        self.assertEqual(manifest["sources"]["COUNTRY.DAT"]["records"], 366)


if __name__ == "__main__":
    unittest.main(verbosity=2)

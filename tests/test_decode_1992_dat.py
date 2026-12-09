#!/usr/bin/env python3
"""Testes do leitor de containers do Deluxe 1992.

As fixtures sao sinteticas; nenhum arquivo do jogo e' necessario. O teste de
integracao usa os ``.DAT`` de ``assets/originals/1992/`` quando existem e e'
pulado caso contrario.

Uso::

    python3 -I tests/test_decode_1992_dat.py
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

import decode_1992_dat as decoder  # noqa: E402


def build_dat(groups: list[tuple[bytes, list[tuple[int, bytes, int, int]]]]) -> bytes:
    """Monta um container sintetico.

    ``groups``: [(tag4, [(id, payload_sem_checksum, type, pad), ...]), ...].
    """
    body = bytearray(b"\x00" * decoder.HEADER_SIZE)
    payload_offsets: list[list[tuple[int, int, int, int, int]]] = []
    for tag, records in groups:
        assert len(tag) == 4
        entries = []
        for record_id, payload, record_type, pad in records:
            offset = len(body)
            body += payload
            checksum = (0xFF - sum(payload)) & 0xFF
            body.append(checksum)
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
            "<4sH",
            trailer,
            2 + index * decoder.GROUP_ENTRY_SIZE,
            tag,
            group_offset,
        )
    struct.pack_into("<IH", body, 0, trailer_offset, len(trailer))
    return bytes(body + trailer)


class ReadDatTest(unittest.TestCase):
    def setUp(self) -> None:
        self.data = build_dat(
            [
                (b"LLIV", [(7, b"abc", 0, 0), (9, b"hello!", 64, 0)]),
                (b"LRTS", [(100, b"x", 32, 0)]),
            ]
        )

    def test_reads_groups_and_records(self) -> None:
        dat = decoder.read_dat(self.data)
        self.assertEqual(len(dat.groups), 2)
        self.assertEqual(dat.groups[0].tag, "LLIV")
        self.assertEqual(dat.groups[0].reversed_tag, "VILL")
        self.assertEqual(dat.groups[1].tag, "LRTS")
        self.assertEqual([r.record_id for r in dat.groups[0].records], [7, 9])
        self.assertEqual(dat.groups[0].records[0].payload, b"abc")
        self.assertEqual(dat.groups[0].records[1].record_type, 64)
        self.assertEqual(dat.groups[1].records[0].length, 1)

    def test_group_lookup(self) -> None:
        dat = decoder.read_dat(self.data)
        self.assertEqual(dat.group("LRTS").records[0].record_id, 100)
        with self.assertRaises(KeyError):
            dat.group("NOPE")

    def test_checksums(self) -> None:
        dat = decoder.read_dat(self.data)
        self.assertEqual(decoder.verify(dat, self.data), (3, 3))

    def test_detects_bad_checksum(self) -> None:
        data = bytearray(self.data)
        first = decoder.read_dat(self.data).groups[0].records[0]
        data[first.offset + first.length] ^= 0xFF
        dat = decoder.read_dat(bytes(data))
        self.assertEqual(decoder.verify(dat, bytes(data)), (2, 3))

    def test_rejects_bad_trailer_bounds(self) -> None:
        data = bytearray(self.data)
        struct.pack_into("<I", data, 0, len(data))
        with self.assertRaises(decoder.FormatError):
            decoder.read_dat(bytes(data))

    def test_rejects_group_beyond_trailer(self) -> None:
        data = bytearray(self.data)
        trailer_offset = struct.unpack_from("<I", data, 0)[0]
        struct.pack_into("<H", data, trailer_offset + 6, 0xFFFF)
        with self.assertRaises(decoder.FormatError):
            decoder.read_dat(bytes(data))

    def test_rejects_truncated_file(self) -> None:
        with self.assertRaises(decoder.FormatError):
            decoder.read_dat(self.data[:-2])


class OutputPolicyTest(unittest.TestCase):
    def test_build_is_allowed(self) -> None:
        self.assertTrue(decoder._allowed_out(ROOT / "build" / "1992"))

    def test_assets_extracted_is_allowed(self) -> None:
        self.assertTrue(decoder._allowed_out(ROOT / "assets" / "extracted" / "x"))

    def test_source_tree_is_refused(self) -> None:
        self.assertFalse(decoder._allowed_out(ROOT / "reference" / "1992"))


@unittest.skipUnless(
    (ROOT / "assets" / "originals" / "1992" / "CARMEN.DAT").is_file(),
    "copia 1992 ausente",
)
class IntegrationTest(unittest.TestCase):
    def test_carmen_checksums(self) -> None:
        path = ROOT / "assets" / "originals" / "1992" / "CARMEN.DAT"
        data = path.read_bytes()
        dat = decoder.read_dat(data, path)
        good, total = decoder.verify(dat, data)
        self.assertEqual(good, total)
        self.assertGreater(total, 0)
        self.assertIn("VILL", {group.reversed_tag for group in dat.groups})


if __name__ == "__main__":
    unittest.main(verbosity=2)

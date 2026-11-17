#!/usr/bin/env python3
"""Testes do conversor de recursos (`tools/build_resource_pack.py`).

As fixtures sao sinteticas e criadas em diretorio temporario pelo proprio
teste: nenhum .CIT, .DAT ou PNG do jogo original e versionado. O teste nao
precisa de `wiwics/` nem de qualquer arquivo do jogo.

Uso:

    python3 -I tests/test_build_resource_pack.py
"""
from __future__ import annotations

import hashlib
import json
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import build_resource_pack as converter  # noqa: E402
import unpack_carmen_deluxe as deluxe_unpacker  # noqa: E402

TOOL = TOOLS / "build_resource_pack.py"


# ---------------------------------------------------------------------------
# Fixtures sinteticas no formato real (cabecalho, RLE, trailer, checksums).
# ---------------------------------------------------------------------------

def image_raw(rows: int, width_units: int, stride: int, value: int = 0x1B) -> bytes:
    assert width_units == stride * 2
    return struct.pack("<HHH", rows, width_units, stride) + bytes(
        [value] * (rows * stride)
    )


def image_rle(rows: int, width_units: int, stride: int, value: int = 0xAA) -> bytes:
    assert width_units == stride * 2
    size = rows * stride
    assert size <= 128
    return struct.pack("<HHH", rows, width_units, stride) + bytes(
        [size - 1] + [value] * size
    )


def build_checksummed_archive(records: list[tuple[int, bytes]]) -> bytes:
    """Monta o layout compartilhado por .CIT e CARMEN.DAT."""
    body = bytearray()
    entries: list[tuple[int, int, int]] = []
    offset = 6
    for record_id, payload in records:
        entries.append((record_id, offset, len(payload)))
        body += payload
        body.append(sum(payload) & 0xFF)
        offset += len(payload) + 1
    trailer = struct.pack("<HH", 0, len(entries))
    for record_id, record_offset, record_length in entries:
        trailer += struct.pack("<HIH", record_id, record_offset, record_length)
    return struct.pack("<IH", offset, len(trailer)) + bytes(body) + trailer


def build_dat(payloads: list[bytes], ids: list[tuple[int, int]]) -> bytes:
    """Monta CARMEN.DAT permitindo que ids diferentes usem o mesmo offset."""
    body = bytearray()
    offsets: list[int] = []
    offset = 6
    for payload in payloads:
        offsets.append(offset)
        body += payload
        body.append(sum(payload) & 0xFF)
        offset += len(payload) + 1
    trailer = struct.pack("<HH", 0, len(ids))
    for record_id, payload_index in ids:
        trailer += struct.pack(
            "<HIH",
            record_id,
            offsets[payload_index],
            len(payloads[payload_index]),
        )
    return struct.pack("<IH", offset, len(trailer)) + bytes(body) + trailer


def strings_payload(strings: list[str]) -> bytes:
    encoded = bytearray(struct.pack("<H", len(strings)))
    for value in strings:
        encoded += value.encode("latin-1") + b"\0"
    return bytes(encoded)


def build_cit(
    city_name: str,
    map_a: int,
    map_b: int,
    graphics: bytes,
    descriptions: list[str],
    items: list[str],
    categories: list[int],
    clues: dict[int, list[str]],
) -> bytes:
    records: dict[int, bytes] = {
        1: struct.pack("<HH", map_a, map_b) + city_name.encode("latin-1") + b"\0",
        2: graphics,
        3: strings_payload(descriptions),
        4: strings_payload(items),
        100: struct.pack("<H", len(categories))
        + struct.pack(f"<{len(categories)}H", *categories),
    }
    for category, templates in clues.items():
        records[100 + category] = strings_payload(templates)
    return build_checksummed_archive(sorted(records.items()))


def write_synthetic_source(source: Path) -> None:
    source.mkdir(parents=True, exist_ok=True)
    (source / "ALPHA.CIT").write_bytes(
        build_cit(
            city_name="Alpha",
            map_a=3,
            map_b=11,
            graphics=image_raw(4, 4, 2),
            descriptions=["Alpha is a test city.", "Second description."],
            items=["Souvenir one", "Souvenir two"],
            categories=[1, 2],
            clues={
                1: ["@1 changed @2 money to testcoins."],
                2: ["@1 left for @2."],
            },
        )
    )
    (source / "BETA.CIT").write_bytes(
        build_cit(
            city_name="Beta",
            map_a=7,
            map_b=29,
            graphics=image_rle(2, 2, 1),
            descriptions=["Beta is the second fixture."],
            items=["Beta item"],
            categories=[1],
            clues={1: ["@1 took @2 to Beta."]},
        )
    )
    (source / "CARMEN.DAT").write_bytes(
        build_dat(
            payloads=[image_raw(2, 2, 1), image_rle(4, 4, 2)],
            ids=[(101, 0), (1001, 1), (2001, 1)],
        )
    )


def run_tool(source: Path, out: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [
            sys.executable,
            "-I",
            str(TOOL),
            "--source",
            str(source),
            "--out",
            str(out),
        ],
        capture_output=True,
        text=True,
        check=False,
    )


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


# ---------------------------------------------------------------------------
# Fixtures sinteticas do audio 1990 (DAT com checksum, DIGISND, SMF)
# ---------------------------------------------------------------------------

def build_audio_dat(records: list[tuple[int, bytes]]) -> bytes:
    """DAT 1990: checksum primeiro, depois os dados; trailer no fim."""
    body = bytearray()
    entries: list[tuple[int, int, int]] = []
    offset = 6
    for record_id, payload in records:
        checksum = (0xFF - (sum(payload) & 0xFF)) & 0xFF
        entries.append((record_id, offset, len(payload)))
        body.append(checksum)
        body += payload
        offset += 1 + len(payload)
    trailer = struct.pack("<H", len(entries))
    for record_id, record_offset, record_length in entries:
        trailer += struct.pack("<HIH", record_id, record_offset, record_length)
    return struct.pack("<IH", offset, len(trailer)) + bytes(body) + trailer


def _pack_bits(values: list[tuple[int, int]]) -> bytes:
    bits: list[int] = []
    for value, count in values:
        for shift in range(count - 1, -1, -1):
            bits.append((value >> shift) & 1)
    while len(bits) % 8:
        bits.append(0)
    packed = bytearray()
    for start in range(0, len(bits), 8):
        byte = 0
        for bit in bits[start : start + 8]:
            byte = (byte << 1) | bit
        packed.append(byte)
    return bytes(packed)


def synthetic_digisnd_payload() -> bytes:
    # pred=0x80; deltas +1,+1,0,-1 -> 0x80,0x81,0x82,0x82,0x81.
    # Dois grupos code=0 (state=2, end=0x02, mask=0xFC).
    stream = _pack_bits(
        [(0, 3), (1, 2), (1, 2), (2, 2), (0, 3), (0, 2), (3, 2)]
    )
    payload = bytearray()
    payload.append(0x01)  # flags: comprimido
    payload += struct.pack("<H", 11000)
    payload += struct.pack("<H", 0)
    payload += struct.pack("<H", 0)
    payload.append(0xFF)
    payload += struct.pack("<H", 5)
    payload.append(0x80)
    payload += stream
    return bytes(payload)


def synthetic_smf() -> bytes:
    """SMF formato 1, uma trilha, uma nota (C4) de 96 ticks."""
    track = bytearray()
    track += b"\x00\xff\x51\x03" + bytes([0x07, 0xA1, 0x20])  # 500000 us/qn
    track += b"\x00\x90\x3c\x64"  # note on
    track += b"\x60\x80\x3c\x00"  # note off (delta 96)
    track += b"\x00\xff\x2f\x00"  # end
    header = b"MThd" + struct.pack(">IHHH", 6, 1, 1, 96)
    return header + b"MTrk" + struct.pack(">I", len(track)) + bytes(track)


def write_synthetic_audio_1990(source: Path) -> None:
    source.mkdir(parents=True, exist_ok=True)
    smf = synthetic_smf()
    midi_records = [
        (record_id, b"\x02" + smf)
        for record_id in (218, 219, 220, 221, 225, 226)
    ]
    (source / "MIDISND.DAT").write_bytes(build_audio_dat(midi_records))
    (source / "DIGISND.DAT").write_bytes(
        build_audio_dat([(211, synthetic_digisnd_payload())])
    )


def run_audio_1990_tool(source: Path, out: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [
            sys.executable,
            "-I",
            str(TOOL),
            "--audio-1990-source",
            str(source),
            "--audio-1990-out",
            str(out),
        ],
        capture_output=True,
        text=True,
        check=False,
    )


# ---------------------------------------------------------------------------
# Fixtures sinteticas do audio 1992 (DAT multi-grupo, DIGISND, IBM_SND, SMF)
# ---------------------------------------------------------------------------

def build_deluxe_dat(groups: list[tuple[str, list[tuple[int, bytes]]]]) -> bytes:
    """DAT 1992: cabecalho, registros, trailer com tabelas de grupo."""
    body = bytearray()
    offset = 6
    prepared: list[tuple[str, list[tuple[int, int, int, int]]]] = []
    for tag, records in groups:
        entries: list[tuple[int, int, int, int]] = []
        for record_id, payload in records:
            checksum = (0xFF - (sum(payload) & 0xFF)) & 0xFF
            entries.append((record_id, offset, len(payload), checksum))
            body.append(checksum)
            body += payload
            offset += 1 + len(payload)
        prepared.append((tag, entries))
    trailer_offset = 6 + len(body)
    group_offsets: list[int] = []
    cursor = 2 + len(prepared) * 6
    for _tag, entries in prepared:
        group_offsets.append(cursor)
        cursor += 2 + len(entries) * 11
    trailer = bytearray(struct.pack("<H", len(prepared)))
    for (tag, _entries), group_offset in zip(prepared, group_offsets):
        trailer += tag.encode("ascii").ljust(4, b"\x00")[:4]
        trailer += struct.pack("<H", group_offset)
    for _tag, entries in prepared:
        trailer += struct.pack("<H", len(entries))
        for record_id, record_offset, record_length, _checksum in entries:
            trailer += struct.pack("<HIHBH", record_id, record_offset, record_length, 0, 0)
    return struct.pack("<IH", trailer_offset, len(trailer)) + bytes(body) + bytes(trailer)


def synthetic_digisnd_payload_1992() -> bytes:
    # Mesmo bitstream do fixture 1990, com o cabecalho de 13 bytes do deluxe:
    # flags, taxa, 0xFF, auxiliar, dois u16 zerados, contagem, preditor.
    stream = _pack_bits(
        [(0, 3), (1, 2), (1, 2), (2, 2), (0, 3), (0, 2), (3, 2)]
    )
    payload = bytearray()
    payload.append(0x01)
    payload += struct.pack("<H", 11000)
    payload.append(0xFF)
    payload += struct.pack("<H", 5)
    payload += struct.pack("<H", 0)
    payload += struct.pack("<H", 0)
    payload += struct.pack("<H", 5)
    payload.append(0x80)
    payload += stream
    return bytes(payload)


def synthetic_ibm_payload() -> bytes:
    payload = bytearray()
    payload.append(0x00)
    payload += struct.pack("<H", 72)
    for divisor, duration in ((1000, 1), (0, 2), (1118, 1), (1200, 1)):
        payload += struct.pack("<HB", divisor, duration)
    payload += struct.pack("<H", 0x0012)
    return bytes(payload)


def synthetic_lsp(*ids: int) -> bytes:
    payload = bytearray(struct.pack("<H", len(ids)))
    for value in ids:
        payload += struct.pack("<H", value)
    return bytes(payload)


def write_synthetic_audio_1992(
    source: Path, with_config: bool = True, with_key_beep: bool = True
) -> None:
    source.mkdir(parents=True, exist_ok=True)
    smf = synthetic_smf()
    digital_records = [(7, synthetic_digisnd_payload_1992()),
                       (9, synthetic_digisnd_payload_1992())]
    if with_key_beep:
        digital_records.insert(0, (0, synthetic_digisnd_payload_1992()))
    (source / "DIGISND.DAT").write_bytes(
        build_deluxe_dat([("DNS\x00", digital_records)])
    )
    (source / "IBM_SND.DAT").write_bytes(
        build_deluxe_dat([("DNS\x00", [(7, synthetic_ibm_payload())])])
    )
    (source / "MIDISND.DAT").write_bytes(
        build_deluxe_dat([("DNS\x00", [(20, b"\x02" + smf)])])
    )
    (source / "MT32SND.DAT").write_bytes(
        build_deluxe_dat([("DNS\x00", [(30, b"\x02" + smf)])])
    )
    (source / "AUDIO.DAT").write_bytes(
        build_deluxe_dat(
            [
                ("LSP\x00", [(1, synthetic_lsp(7, 20)), (2, synthetic_lsp(30))]),
                ("RCS\x00", [(1, b"rcs")]),
                ("PAHS\x00", [(1, b"pahs")]),
                ("LPHS\x00", [(1, b"lphs")]),
            ]
        )
    )
    if with_config:
        config = bytearray(28)
        config[6] = 3
        config[8] = 3
        struct.pack_into("<H", config, 14, 0x0220)
        (source / "CONFIG.DAT").write_bytes(bytes(config))
        setup = bytearray(28)
        setup[6] = 4
        setup[8] = 4
        struct.pack_into("<H", setup, 14, 0x0220)
        (source / "SETUP.DAT").write_bytes(bytes(setup))


def run_audio_1992_tool(source: Path, out: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [
            sys.executable,
            "-I",
            str(TOOL),
            "--audio-1992-source",
            str(source),
            "--audio-1992-out",
            str(out),
        ],
        capture_output=True,
        text=True,
        check=False,
    )


# ---------------------------------------------------------------------------
# Fixture sintetica do packer do deluxe. O stream fica logo abaixo do
# cabecalho privado em 0x21F60 e e' lido de tras para frente; o byte de
# comando de um passo tambem e' o primeiro byte literal do passo anterior,
# como no arquivo real.
# ---------------------------------------------------------------------------

def synthetic_deluxe_exe() -> tuple[bytes, bytes]:
    prefix = bytes((index * 7 + 3) & 0xFF for index in range(0x21F48))
    module = bytearray(0x21F60 + 18)
    module[:0x21F48] = prefix
    module[0x21F48] = 0x00  # nao usado: fica entre o prefixo e o fill
    module[0x21F49] = 0xAA  # valor do fill
    struct.pack_into("<H", module, 0x21F4A, 4)  # count do fill
    module[0x21F4C] = 0xB1  # fill final (bit 0 = 1)
    module[0x21F4D] = 0xCD  # 2o literal
    module[0x21F4E] = 0xEF  # 3o literal
    struct.pack_into("<H", module, 0x21F50, 3)  # count do literal
    module[0x21F52] = 0xB2  # literal nao final (bit 0 = 0)
    module[0x21F53:0x21F60] = b"\xFF" * 13

    # Cabecalho privado: ip, cs, load, hsize, sp, ss, paras, tipo, "RB".
    # paras * 16 - 1 = 0x21F4F = prefixo + 4 bytes de fill + 3 literais.
    struct.pack_into(
        "<9H",
        module,
        0x21F60,
        0xB38A,
        0x0D3E,
        0,
        0x10,
        0x1000,
        0x241B,
        0x21F5,
        1,
        0x4252,
    )

    mz = bytearray(0x200)
    struct.pack_into("<2s", mz, 0, b"MZ")
    # e_cblp=370, e_cp=273: (273 - 1) * 512 + 370 = 139634.
    struct.pack_into(
        "<13H",
        mz,
        2,
        370,
        273,
        0,
        0x20,
        0x0259,
        0xFFFF,
        0x241B,
        0x0080,
        0,
        0x0012,
        0x21F6,
        0x001E,
        0,
    )
    image = prefix + b"\xAA" * 4 + b"\xB1\xCD\xEF"
    return bytes(mz) + bytes(module), image


def run_deluxe_unpacker(
    source: Path, out: Path
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [
            sys.executable,
            "-I",
            str(TOOLS / "unpack_carmen_deluxe.py"),
            "--source",
            str(source),
            "--out",
            str(out),
        ],
        capture_output=True,
        text=True,
        check=False,
    )


# ---------------------------------------------------------------------------
# Testes
# ---------------------------------------------------------------------------

class BuildResourcePackTest(unittest.TestCase):
    def test_builds_package_with_valid_manifest(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            out = tmp_path / "out"
            write_synthetic_source(source)

            result = run_tool(source, out)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("cidades=2", result.stdout)
            self.assertIn("dat_imagens=2", result.stdout)
            self.assertIn("dat_aliases=1", result.stdout)

            manifest = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["format"], converter.FORMAT_ID)
            self.assertEqual(manifest["format_version"], converter.FORMAT_VERSION)
            self.assertEqual(manifest["source"]["root"], converter.SOURCE_ID)
            self.assertEqual(
                manifest["counts"],
                {
                    "cities": 2,
                    "city_pngs": 2,
                    "dat_records": 3,
                    "dat_images": 2,
                    "dat_aliases": 1,
                    "outputs": 8,
                },
            )

            # Hashes de origem conferem com os arquivos apontados.
            source_names = {entry["name"] for entry in manifest["source"]["files"]}
            self.assertEqual(source_names, {"ALPHA.CIT", "BETA.CIT", "CARMEN.DAT"})
            for entry in manifest["source"]["files"]:
                path = source / entry["name"]
                self.assertTrue(path.is_file(), entry["name"])
                self.assertEqual(path.stat().st_size, entry["size"])
                self.assertEqual(sha256(path), entry["sha256"])

            # Hashes de saida conferem e cobrem todos os arquivos gerados.
            output_paths = {entry["path"] for entry in manifest["outputs"]}
            generated_paths = {
                path.relative_to(out).as_posix()
                for path in out.rglob("*")
                if path.is_file() and path.name != "manifest.json"
            }
            self.assertEqual(output_paths, generated_paths)
            for entry in manifest["outputs"]:
                path = out / entry["path"]
                self.assertTrue(path.is_file(), entry["path"])
                self.assertEqual(path.stat().st_size, entry["size"])
                self.assertEqual(sha256(path), entry["sha256"])

            # PNGs decodificam nas dimensoes esperadas.
            from PIL import Image

            expected_sizes = {
                "cities/alpha.png.bin": (8, 4),
                "cities/beta.png.bin": (4, 2),
                "resources/0101_landmark_01.png.bin": (4, 2),
                "resources/1001_terminal_keyboard.png.bin": (8, 4),
            }
            for rel, size in expected_sizes.items():
                with Image.open(out / rel) as image:
                    self.assertEqual(image.size, size, rel)

            # Indice das cidades.
            index = json.loads((out / "data/index.json").read_text(encoding="utf-8"))
            self.assertEqual(index["city_count"], 2)
            self.assertEqual(
                [city["name"] for city in index["cities"]], ["Alpha", "Beta"]
            )
            self.assertEqual(index["cities"][0]["map_a"], 3)
            self.assertEqual(index["cities"][0]["map_b"], 11)
            self.assertEqual(index["totals"]["descriptions"], 3)
            self.assertEqual(index["totals"]["items"], 3)
            self.assertEqual(index["totals"]["clue_templates"], 3)

            # Dados da cidade e pistas.
            alpha = json.loads(
                (out / "data/cities/alpha.json").read_text(encoding="utf-8")
            )
            self.assertEqual(alpha["city"]["name"], "Alpha")
            self.assertEqual(
                alpha["descriptions"],
                ["Alpha is a test city.", "Second description."],
            )
            self.assertEqual(set(alpha["clues"].keys()), {"1", "2"})
            self.assertEqual(alpha["clues"]["1"][0], "@1 changed @2 money to testcoins.")

            # Inventario de CARMEN.DAT, incluindo o alias.
            resources = json.loads(
                (out / "data/resources.json").read_text(encoding="utf-8")
            )
            self.assertEqual(resources["record_count"], 3)
            self.assertEqual(resources["image_count"], 2)
            self.assertEqual(resources["alias_count"], 1)
            self.assertEqual(
                [(entry["id"], entry["alias_of"]) for entry in resources["aliases"]],
                [(2001, 1001)],
            )
            self.assertEqual(
                [entry["id"] for entry in resources["images"]], [101, 1001]
            )

            # Nada foi escrito fora de --out.
            self.assertFalse((source / "cities").exists())
            self.assertFalse((source / "manifest.json").exists())

    def test_repeated_runs_are_byte_identical_and_clean_stale_output(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            out = tmp_path / "out"
            write_synthetic_source(source)

            first = run_tool(source, out)
            self.assertEqual(first.returncode, 0, first.stderr)
            first_manifest = (out / "manifest.json").read_bytes()
            first_hashes = {
                path.relative_to(out).as_posix(): sha256(path)
                for path in out.rglob("*")
                if path.is_file()
            }

            stale = out / "cities" / "stale.png"
            stale.write_bytes(b"not part of the package")

            second = run_tool(source, out)
            self.assertEqual(second.returncode, 0, second.stderr)
            self.assertFalse(stale.exists(), "rerun must clear stale generated files")
            self.assertEqual((out / "manifest.json").read_bytes(), first_manifest)

            second_hashes = {
                path.relative_to(out).as_posix(): sha256(path)
                for path in out.rglob("*")
                if path.is_file()
            }
            self.assertEqual(second_hashes, first_hashes)

    def test_manifest_is_independent_of_source_directory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source_a = root / "copia-a" / "source"
            source_b = root / "copia-b" / "outra-pasta"
            out_a = root / "pack-a"
            out_b = root / "pack-b"
            write_synthetic_source(source_a)
            write_synthetic_source(source_b)

            first = run_tool(source_a, out_a)
            second = run_tool(source_b, out_b)
            self.assertEqual(first.returncode, 0, first.stderr)
            self.assertEqual(second.returncode, 0, second.stderr)

            manifest_a = (out_a / "manifest.json").read_bytes()
            manifest_b = (out_b / "manifest.json").read_bytes()
            self.assertEqual(manifest_a, manifest_b)
            self.assertEqual(
                json.loads(manifest_a)["source"]["root"],
                converter.SOURCE_ID,
            )
            self.assertNotIn(str(root), manifest_a.decode("utf-8"))

    def test_fails_with_clear_message_when_source_is_missing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            missing = tmp_path / "does-not-exist"
            result = run_tool(missing, tmp_path / "out")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("diretório de origem não encontrado", result.stderr)
            self.assertIn(str(missing), result.stderr)
            self.assertFalse((tmp_path / "out").exists())

    def test_fails_when_cit_files_are_missing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            source.mkdir()
            (source / "CARMEN.DAT").write_bytes(
                build_dat(payloads=[image_raw(2, 2, 1)], ids=[(101, 0)])
            )
            result = run_tool(source, tmp_path / "out")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("nenhum arquivo .CIT", result.stderr)
            self.assertIn(str(source), result.stderr)

    def test_fails_when_carmen_dat_is_missing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            source.mkdir()
            (source / "ALPHA.CIT").write_bytes(
                build_cit(
                    "Alpha", 1, 1, image_raw(2, 2, 1), ["d"], ["i"], [1], {1: ["t"]}
                )
            )
            result = run_tool(source, tmp_path / "out")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("CARMEN.DAT não encontrado", result.stderr)
            self.assertIn(str(source), result.stderr)

    def test_fails_with_filename_when_cit_is_corrupt(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            source.mkdir()
            (source / "BROKEN.CIT").write_bytes(b"this is not a cit file")
            (source / "CARMEN.DAT").write_bytes(
                build_dat(payloads=[image_raw(2, 2, 1)], ids=[(101, 0)])
            )
            result = run_tool(source, tmp_path / "out")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("BROKEN.CIT", result.stderr)
            self.assertIn(".CIT inválido", result.stderr)

    def test_refuses_non_empty_output_without_own_manifest(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            write_synthetic_source(source)
            out = tmp_path / "out"
            out.mkdir()
            (out / "unrelated.txt").write_text("keep me", encoding="utf-8")

            result = run_tool(source, out)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("não está vazio", result.stderr)
            self.assertEqual((out / "unrelated.txt").read_text(encoding="utf-8"), "keep me")


    def test_parses_pc_speaker_tables_from_synthetic_image(self) -> None:
        image = bytearray(0x10000)

        def put(offset: int, records: list[list[int]]) -> None:
            for index, (frequency, duration) in enumerate(records):
                struct.pack_into("<HH", image, offset + 4 * index,
                                 frequency, duration)

        expected_cues: dict[str, list[list[int]]] = {}
        for index, (name, offset) in enumerate(sorted(converter.SOUND_CUES.items())):
            records = [[440 + index, 2 + index], [0, 1], [0, 0]]
            put(offset, records)
            expected_cues[name] = records[:-1]

        group_offsets = {
            "group_1": [0x0200, 0x0220, 0x0240],
            "group_2": [0x0260, 0x0280, 0x02A0],
        }
        for name, pointers in group_offsets.items():
            group = converter.SOUND_RANDOM_GROUPS[name]
            struct.pack_into("<H", image, group["count_offset"], len(pointers))
            for index, pointer in enumerate(pointers):
                struct.pack_into("<H", image, group["table_offset"] + 2 * index,
                                 pointer)
                put(pointer, [[100 + index, 1], [0, 0]])
                expected_cues[f"{name}[{index}]"] = [[100 + index, 1]]

        parsed = converter.parse_sound_tables(bytes(image))
        self.assertEqual(parsed["format"], "pc-speaker-notes")
        self.assertEqual(parsed["pit_hz"], 0x1234DE)
        self.assertEqual(parsed["timer_divisor"], 0x4000)
        self.assertEqual(parsed["tick_hz"], 72.82605)
        for name, offset in converter.SOUND_CUES.items():
            self.assertEqual(parsed["cues"][name]["notes"],
                             expected_cues[name])
            self.assertEqual(parsed["cues"][name]["offset"],
                             f"0x{offset:04x}")
        for name, pointers in group_offsets.items():
            entries = parsed["random_groups"][name]["entries"]
            self.assertEqual(len(entries), len(pointers))
            for index, entry in enumerate(entries):
                self.assertEqual(entry["notes"],
                                 expected_cues[f"{name}[{index}]"])
                self.assertEqual(entry["offset"], f"0x{pointers[index]:04x}")

    def test_sound_sequence_rejects_missing_terminator(self) -> None:
        image = bytearray(struct.pack("<HH", 440, 2) * 4)
        with self.assertRaises(converter.PackError):
            converter.parse_sound_sequence(bytes(image), 0, max_records=4)


class BuildAudio1990PackTest(unittest.TestCase):
    def test_dat_parser_rejects_bad_checksum_and_trailer(self) -> None:
        payload = synthetic_digisnd_payload()
        data = bytearray(build_audio_dat([(200, payload)]))
        data[6] ^= 0x01  # checksum do primeiro registro
        with self.assertRaises(converter.carmen_audio_1990.Audio1990Error):
            converter.carmen_audio_1990.parse_dat(bytes(data), "DIGISND.DAT")

        broken = bytearray(build_audio_dat([(200, payload)]))
        struct.pack_into("<I", broken, 0, 7)
        with self.assertRaises(converter.carmen_audio_1990.Audio1990Error):
            converter.carmen_audio_1990.parse_dat(bytes(broken), "DIGISND.DAT")

    def test_digisnd_decoder_matches_synthetic_stream(self) -> None:
        samples, info = converter.carmen_audio_1990.decode_digisnd(
            synthetic_digisnd_payload(), 211
        )
        self.assertEqual(samples, bytes([0x80, 0x81, 0x82, 0x82, 0x81]))
        self.assertEqual(info["sample_rate"], 11000)
        self.assertEqual(info["sample_count"], 5)
        self.assertEqual(info["slack_bytes"], 0)

    def test_smf_parser_and_renderer_are_deterministic(self) -> None:
        audio = converter.carmen_audio_1990
        smf = audio.parse_smf(synthetic_smf(), "fixture")
        self.assertEqual(smf.fmt, 1)
        self.assertEqual(smf.division, 96)
        self.assertEqual(len(smf.notes), 1)
        self.assertEqual(smf.notes[0].note, 0x3C)
        self.assertAlmostEqual(audio.smf_duration_seconds(smf), 0.5, places=3)
        first = audio.render_smf(smf)
        second = audio.render_smf(smf)
        self.assertEqual(first, second)
        self.assertGreater(len(first), 1000)
        wav = audio.wav_bytes(first, 22050)
        self.assertEqual(wav[:4], b"RIFF")
        self.assertEqual(wav[8:12], b"WAVE")
        self.assertEqual(len(wav), 44 + len(first))

    def test_builds_pack_with_manifest_hashes_and_aliases(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            out = tmp_path / "audio-pack"
            write_synthetic_audio_1990(source)

            result = run_audio_1990_tool(source, out)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("audio_1990_midi=6", result.stdout)
            self.assertIn("audio_1990_digital=1", result.stdout)
            self.assertIn("audio_1990_cues=7", result.stdout)

            manifest = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
            audio = converter.carmen_audio_1990
            self.assertEqual(manifest["format"], audio.FORMAT_ID)
            self.assertEqual(manifest["format_version"], audio.FORMAT_VERSION)
            self.assertEqual(
                manifest["counts"],
                {
                    "midi": 6,
                    "digitized": 1,
                    "cues": 7,
                    "random_groups": 1,
                    "outputs": 7,
                },
            )
            source_names = {entry["name"] for entry in manifest["source"]["files"]}
            self.assertEqual(source_names, {"MIDISND.DAT", "DIGISND.DAT"})
            for entry in manifest["source"]["files"]:
                path = source / entry["name"]
                self.assertEqual(path.stat().st_size, entry["size"])
                self.assertEqual(sha256(path), entry["sha256"])

            output_paths = {entry["path"] for entry in manifest["outputs"]}
            generated_paths = {
                path.relative_to(out).as_posix()
                for path in out.rglob("*")
                if path.is_file() and path.name != "manifest.json"
            }
            self.assertEqual(output_paths, generated_paths)
            cue_paths = {entry["path"] for entry in manifest["cues"].values()}
            self.assertEqual(output_paths, cue_paths)
            for entry in manifest["outputs"]:
                path = out / entry["path"]
                self.assertTrue(path.is_file(), entry["path"])
                self.assertEqual(path.stat().st_size, entry["size"])
                self.assertEqual(sha256(path), entry["sha256"])

            self.assertEqual(manifest["aliases"]["key_beep"]["cue"], "id_211")
            self.assertEqual(manifest["aliases"]["suspect_fled"]["cue"], "id_226")
            self.assertEqual(manifest["aliases"]["failure"]["cue"], "id_225")
            self.assertEqual(
                manifest["random_groups"]["henchman"]["cues"],
                ["id_218", "id_219", "id_220", "id_221"],
            )
            self.assertIsNone(manifest["renderer"]["soundfont"])
            self.assertEqual(
                manifest["renderer"]["kind"], "carmen-opl2-approx"
            )
            self.assertEqual(manifest["cues"]["id_211"]["kind"], "digitized")
            self.assertEqual(manifest["cues"]["id_211"]["sample_rate"], 11000)
            self.assertEqual(manifest["cues"]["id_218"]["kind"], "midi")
            self.assertEqual(manifest["cues"]["id_218"]["sample_rate"], 22050)

    def test_manifest_is_independent_of_source_directory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source_a = root / "copia-a" / "source"
            source_b = root / "copia-b" / "outra-pasta"
            out_a = root / "pack-a"
            out_b = root / "pack-b"
            write_synthetic_audio_1990(source_a)
            write_synthetic_audio_1990(source_b)

            first = run_audio_1990_tool(source_a, out_a)
            second = run_audio_1990_tool(source_b, out_b)
            self.assertEqual(first.returncode, 0, first.stderr)
            self.assertEqual(second.returncode, 0, second.stderr)

            manifest_a = (out_a / "manifest.json").read_text(encoding="utf-8")
            manifest_b = (out_b / "manifest.json").read_text(encoding="utf-8")
            self.assertEqual(manifest_a, manifest_b)
            self.assertEqual(
                json.loads(manifest_a)["source"]["root"],
                converter.carmen_audio_1990.SOURCE_ID,
            )
            self.assertNotIn(str(root), manifest_a)

            def tree_hash(out: Path) -> dict[str, str]:
                return {
                    path.relative_to(out).as_posix(): sha256(path)
                    for path in out.rglob("*")
                    if path.is_file()
                }

            self.assertEqual(tree_hash(out_a), tree_hash(out_b))

    def test_rerun_is_byte_identical_and_clears_stale_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            out = tmp_path / "audio-pack"
            write_synthetic_audio_1990(source)

            first = run_audio_1990_tool(source, out)
            self.assertEqual(first.returncode, 0, first.stderr)
            first_manifest = (out / "manifest.json").read_bytes()
            first_hashes = {
                path.relative_to(out).as_posix(): sha256(path)
                for path in out.rglob("*")
                if path.is_file()
            }

            stale = out / "audio" / "stale.wav.bin"
            stale.write_bytes(b"not part of the pack")
            second = run_audio_1990_tool(source, out)
            self.assertEqual(second.returncode, 0, second.stderr)
            self.assertFalse(stale.exists())
            self.assertEqual((out / "manifest.json").read_bytes(), first_manifest)
            second_hashes = {
                path.relative_to(out).as_posix(): sha256(path)
                for path in out.rglob("*")
                if path.is_file()
            }
            self.assertEqual(second_hashes, first_hashes)

    def test_refuses_non_empty_output_without_own_manifest(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            write_synthetic_audio_1990(source)
            out = tmp_path / "audio-pack"
            out.mkdir()
            (out / "unrelated.txt").write_text("keep me", encoding="utf-8")

            result = run_audio_1990_tool(source, out)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("não vazio sem manifest", result.stderr)
            self.assertEqual(
                (out / "unrelated.txt").read_text(encoding="utf-8"), "keep me"
            )

    def test_missing_audio_source_files_have_clear_message(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            source.mkdir()
            (source / "MIDISND.DAT").write_bytes(build_audio_dat([]))
            result = run_audio_1990_tool(source, tmp_path / "out")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("DIGISND.DAT", result.stderr)


class UnpackCarmenDeluxeTest(unittest.TestCase):
    def test_roundtrips_synthetic_exe_and_is_deterministic(self) -> None:
        packed, expected = synthetic_deluxe_exe()
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "CARMEN.EXE"
            source.write_bytes(packed)
            out_a = tmp_path / "a.bin"
            out_b = tmp_path / "b.bin"

            first = run_deluxe_unpacker(source, out_a)
            second = run_deluxe_unpacker(source, out_b)
            self.assertEqual(first.returncode, 0, first.stderr)
            self.assertEqual(second.returncode, 0, second.stderr)
            self.assertEqual(out_a.read_bytes(), expected)
            self.assertEqual(out_b.read_bytes(), expected)
            self.assertIn(f"unpacked={len(expected)}", first.stdout)
            self.assertIn("commands=2 fill=1 literal=1", first.stdout)

    def test_rejects_bad_mz_and_private_header(self) -> None:
        packed, _expected = synthetic_deluxe_exe()
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "CARMEN.EXE"
            out = tmp_path / "out.bin"

            source.write_bytes(b"ZM" + packed[2:])
            result = run_deluxe_unpacker(source, out)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("assinatura MZ ausente", result.stderr)

            broken = bytearray(packed)
            struct.pack_into("<H", broken, 0x200 + 0x21F60 + 14, 0x0002)
            source.write_bytes(bytes(broken))
            result = run_deluxe_unpacker(source, out)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("tipo 2", result.stderr)

            broken = bytearray(packed)
            broken[0x200 + 0x21F52] = 0xB4
            source.write_bytes(bytes(broken))
            result = run_deluxe_unpacker(source, out)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("comando desconhecido 0xb4", result.stderr)

    def test_refuses_output_inside_repository_outside_build_and_reference(self) -> None:
        packed, _expected = synthetic_deluxe_exe()
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "CARMEN.EXE"
            source.write_bytes(packed)
            out = ROOT / "tools" / "deluxe-image.bin"
            self.assertFalse(out.exists())
            result = run_deluxe_unpacker(source, out)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("saida recusada", result.stderr)
            self.assertFalse(out.exists())

    def test_missing_source_has_clear_message(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            result = run_deluxe_unpacker(
                Path(tmp) / "ausente" / "CARMEN.EXE", Path(tmp) / "out.bin"
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("copia do deluxe nao encontrada", result.stderr)

    def test_real_copy_matches_documented_image_when_present(self) -> None:
        source = (
            ROOT
            / "versions"
            / "deluxe-1992-vga"
            / "source"
            / "CARMEN.EXE"
        )
        if not source.is_file():
            self.skipTest("copia do deluxe ausente")
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "CARMEN_UNPACKED.BIN"
            result = run_deluxe_unpacker(source, out)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(out.stat().st_size, 142671)
            self.assertEqual(
                sha256(out),
                "b4dc24fd9a976ccbcaa7bcc423ad818188a491a361780be7ec3edbe62543ed3c",
            )


class BuildAudio1992PackTest(unittest.TestCase):
    def test_grouped_dat_parser_rejects_bad_checksum_and_trailer(self) -> None:
        audio = converter.carmen_audio_1992
        payload = synthetic_digisnd_payload_1992()
        data = bytearray(build_deluxe_dat([("DNS\x00", [(200, payload)])]))
        data[6] ^= 0x01
        with self.assertRaises(audio.Audio1992Error):
            audio.parse_dat(bytes(data), "DIGISND.DAT")

        broken = bytearray(build_deluxe_dat([("DNS\x00", [(200, payload)])]))
        struct.pack_into("<I", broken, 0, 7)
        with self.assertRaises(audio.Audio1992Error):
            audio.parse_dat(bytes(broken), "DIGISND.DAT")

        duplicate = build_deluxe_dat(
            [("DNS\x00", [(200, payload)]), ("DNS\x00", [(201, payload)])]
        )
        with self.assertRaises(audio.Audio1992Error):
            audio.parse_dat(duplicate, "DIGISND.DAT")

    def test_digisnd_decoder_matches_synthetic_stream(self) -> None:
        audio = converter.carmen_audio_1992
        samples, info = audio.decode_digisnd(synthetic_digisnd_payload_1992(), 7)
        self.assertEqual(samples, bytes([0x80, 0x81, 0x82, 0x82, 0x81]))
        self.assertEqual(info["sample_rate"], 11000)
        self.assertEqual(info["sample_count"], 5)
        self.assertEqual(info["slack_bytes"], 0)

    def test_ibm_snd_parser_and_renderer_are_deterministic(self) -> None:
        audio = converter.carmen_audio_1992
        info = audio.parse_ibm_snd(synthetic_ibm_payload(), 7)
        self.assertEqual(info["rate_hz"], 72)
        self.assertEqual(len(info["steps"]), 4)
        self.assertEqual(info["steps"][0], (1000, 1))
        self.assertEqual(info["steps"][1], (0, 2))
        first = audio.render_ibm_snd(info, 7)
        second = audio.render_ibm_snd(info, 7)
        self.assertEqual(first, second)
        self.assertGreater(len(first), 0)
        self.assertEqual(len(first) % 2, 0)
        wav = converter.carmen_audio_1990.wav_bytes(first, 22050)
        self.assertEqual(wav[:4], b"RIFF")

    def test_builds_pack_with_manifest_hashes_and_scenes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            out = tmp_path / "audio-pack"
            write_synthetic_audio_1992(source)

            result = run_audio_1992_tool(source, out)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("audio_1992_digital=3", result.stdout)
            self.assertIn("audio_1992_pc_speaker=1", result.stdout)
            self.assertIn("audio_1992_midi=1", result.stdout)
            self.assertIn("audio_1992_mt32=1", result.stdout)
            self.assertIn("audio_1992_cues=6", result.stdout)
            self.assertIn("audio_1992_cenas=2", result.stdout)
            self.assertIn("audio_1992_sites=28", result.stdout)

            manifest = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
            audio = converter.carmen_audio_1992
            self.assertEqual(manifest["format"], audio.FORMAT_ID)
            self.assertEqual(manifest["format_version"], audio.FORMAT_VERSION)
            self.assertEqual(manifest["format"], "carmen-sandiego-1992-audio-pack")
            self.assertEqual(
                manifest["counts"],
                {
                    "digital": 3,
                    "pc_speaker": 1,
                    "midi": 1,
                    "mt32": 1,
                    "cues": 6,
                    "scenes": 2,
                    "call_sites": 28,
                    "outputs": 6,
                },
            )
            source_names = {entry["name"] for entry in manifest["source"]["files"]}
            self.assertEqual(
                source_names,
                {
                    "AUDIO.DAT",
                    "DIGISND.DAT",
                    "IBM_SND.DAT",
                    "MIDISND.DAT",
                    "MT32SND.DAT",
                    "CONFIG.DAT",
                    "SETUP.DAT",
                },
            )
            for entry in manifest["source"]["files"]:
                path = source / entry["name"]
                self.assertEqual(path.stat().st_size, entry["size"])
                self.assertEqual(sha256(path), entry["sha256"])

            output_paths = {entry["path"] for entry in manifest["outputs"]}
            generated_paths = {
                path.relative_to(out).as_posix()
                for path in out.rglob("*")
                if path.is_file() and path.name != "manifest.json"
            }
            self.assertEqual(output_paths, generated_paths)
            cue_paths = {entry["path"] for entry in manifest["cues"].values()}
            self.assertEqual(output_paths, cue_paths)
            for entry in manifest["outputs"]:
                path = out / entry["path"]
                self.assertTrue(path.is_file(), entry["path"])
                self.assertEqual(path.stat().st_size, entry["size"])
                self.assertEqual(sha256(path), entry["sha256"])

            self.assertEqual(manifest["aliases"]["key_beep"]["cue"], "digi_0")
            self.assertIn(
                "0x2E53", manifest["aliases"]["key_beep"]["evidence"]
            )
            self.assertNotIn("key_beep", manifest["unmapped_port_cues"])
            self.assertIn("flight", manifest["unmapped_port_cues"])
            self.assertIn("failure", manifest["unmapped_port_cues"])
            self.assertIn("suspect_fled", manifest["unmapped_port_cues"])
            self.assertIn("henchman", manifest["unmapped_port_cues"])
            self.assertEqual(
                manifest["scenes"]["scene_1"]["cues"], ["digi_7", "midi_20"]
            )
            self.assertEqual(
                manifest["scenes"]["scene_1"]["ids"], [7, 20]
            )
            self.assertEqual(manifest["scenes"]["scene_2"]["cues"], ["mt32_30"])
            self.assertEqual(
                manifest["scenes"]["scene_2"]["unresolved"], []
            )
            self.assertEqual(manifest["cues"]["digi_7"]["kind"], "digitized")
            self.assertEqual(manifest["cues"]["digi_7"]["sample_rate"], 11000)
            self.assertEqual(manifest["cues"]["ibm_7"]["kind"], "pc_speaker")
            self.assertEqual(manifest["cues"]["midi_20"]["kind"], "midi")
            self.assertEqual(manifest["cues"]["mt32_30"]["kind"], "mt32")
            self.assertEqual(
                manifest["container"]["audio_dat_groups"]["LSP"]["kind"],
                "cue-list",
            )
            self.assertEqual(
                manifest["container"]["audio_dat_groups"]["RCS"]["kind"],
                "opaque-script",
            )
            device = manifest["device_selection"]
            self.assertEqual(device["config"]["sound_code"], 3)
            self.assertEqual(device["config"]["sound_name"], "sblast")
            self.assertEqual(device["config"]["base_port"], 0x0220)
            self.assertEqual(device["setup"]["music_code"], 4)
            self.assertEqual(device["setup"]["music_name"], "covox")
            self.assertEqual(device["autodetect_order"], [3, 7, 5, 4, 9, 10, 6, 1])
            self.assertEqual(len(device["driver_table"]), 10)
            self.assertEqual(len(manifest["events"]["play_sites"]), 28)
            self.assertIsNone(manifest["renderer"]["soundfont"])
            self.assertEqual(
                manifest["renderer"]["kind"], converter.carmen_audio_1990.RENDERER_ID
            )

    def test_alias_is_omitted_when_target_cue_does_not_exist(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            out = tmp_path / "audio-pack"
            write_synthetic_audio_1992(source, with_key_beep=False)

            result = run_audio_1992_tool(source, out)
            self.assertEqual(result.returncode, 0, result.stderr)
            manifest = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["aliases"], {})
            self.assertFalse((out / "audio" / "digi_00000.wav.bin").exists())

    def test_manifest_is_independent_of_source_directory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source_a = root / "copia-a" / "source"
            source_b = root / "copia-b" / "outra-pasta"
            out_a = root / "pack-a"
            out_b = root / "pack-b"
            write_synthetic_audio_1992(source_a)
            write_synthetic_audio_1992(source_b)

            first = run_audio_1992_tool(source_a, out_a)
            second = run_audio_1992_tool(source_b, out_b)
            self.assertEqual(first.returncode, 0, first.stderr)
            self.assertEqual(second.returncode, 0, second.stderr)

            manifest_a = (out_a / "manifest.json").read_text(encoding="utf-8")
            manifest_b = (out_b / "manifest.json").read_text(encoding="utf-8")
            self.assertEqual(manifest_a, manifest_b)
            self.assertEqual(
                json.loads(manifest_a)["source"]["root"],
                converter.carmen_audio_1992.SOURCE_ID,
            )
            self.assertNotIn(str(root), manifest_a)

            def tree_hash(out: Path) -> dict[str, str]:
                return {
                    path.relative_to(out).as_posix(): sha256(path)
                    for path in out.rglob("*")
                    if path.is_file()
                }

            self.assertEqual(tree_hash(out_a), tree_hash(out_b))

    def test_rerun_is_byte_identical_and_clears_stale_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            out = tmp_path / "audio-pack"
            write_synthetic_audio_1992(source)

            first = run_audio_1992_tool(source, out)
            self.assertEqual(first.returncode, 0, first.stderr)
            first_manifest = (out / "manifest.json").read_bytes()
            first_hashes = {
                path.relative_to(out).as_posix(): sha256(path)
                for path in out.rglob("*")
                if path.is_file()
            }

            stale = out / "audio" / "stale.wav.bin"
            stale.write_bytes(b"not part of the pack")
            second = run_audio_1992_tool(source, out)
            self.assertEqual(second.returncode, 0, second.stderr)
            self.assertFalse(stale.exists())
            self.assertEqual((out / "manifest.json").read_bytes(), first_manifest)
            second_hashes = {
                path.relative_to(out).as_posix(): sha256(path)
                for path in out.rglob("*")
                if path.is_file()
            }
            self.assertEqual(second_hashes, first_hashes)

    def test_refuses_non_empty_output_without_own_manifest(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            write_synthetic_audio_1992(source)
            out = tmp_path / "audio-pack"
            out.mkdir()
            (out / "unrelated.txt").write_text("keep me", encoding="utf-8")

            result = run_audio_1992_tool(source, out)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("não vazio sem manifest", result.stderr)
            self.assertEqual(
                (out / "unrelated.txt").read_text(encoding="utf-8"), "keep me"
            )

    def test_missing_audio_source_files_have_clear_message(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            source = tmp_path / "source"
            source.mkdir()
            (source / "MIDISND.DAT").write_bytes(build_deluxe_dat([]))
            result = run_audio_1992_tool(source, tmp_path / "out")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("DIGISND.DAT", result.stderr)
            self.assertIn("IBM_SND.DAT", result.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)

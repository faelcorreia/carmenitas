#!/usr/bin/env python3
"""Leitor do container agrupado dos ``.DAT`` do Deluxe 1992.

O formato foi levantado por leitura dos containers originais (ver
``reference/1992/README.md`` e ``docs/1992-inventario.md``):

    header   : u32 trailer_offset + u16 trailer_length
    trailer  : u16 n_groups
               n_groups x { tag[4], u16 group_offset }   (offset relativo
                                                          ao inicio do trailer)
    grupo    : u16 count
               count x record de 11 bytes
                   { u16 id, u32 offset, u16 length, u16 type, u8 pad }
    payload  : bytes[offset : offset+length]
    checksum : 1 byte logo apos o payload;
               (sum(payload) + checksum) & 0xFF == 0xFF

Os payloads carregam um prefixo de 2 bytes cuja semantica depende do grupo
(``base=2`` no manifest); este leitor nao interpreta o prefixo. Ele so separa
container, grupos e registros. A semantica dos grupos/tags e pesquisada em
``reference/1992/README.md``.

O formato e' somente leitura. ``extract`` grava apenas em ``build/``,
``assets/extracted/`` ou fora do repositorio, porque o payload e' material do
original e nao pode ser versionado nem publicado.

Uso::

    python3 -I tools/decode_1992_dat.py list assets/originals/1992/COUNTRY.DAT
    python3 -I tools/decode_1992_dat.py list --json assets/originals/1992/*.DAT
    python3 -I tools/decode_1992_dat.py verify assets/originals/1992/CARMEN.DAT
    python3 -I tools/decode_1992_dat.py extract assets/originals/1992/ENDS.DAT \
        --group LRTS --out build/1992/ends-lrts
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

HEADER_SIZE = 6
GROUP_ENTRY_SIZE = 6
RECORD_SIZE = 11


class FormatError(Exception):
    """Container fora do formato agrupado de 1992."""


@dataclass(frozen=True)
class Record:
    record_id: int
    offset: int
    length: int
    record_type: int
    pad: int
    payload: bytes = field(repr=False)

    @property
    def prefix(self) -> bytes:
        """Os 2 bytes de prefixo observados em todos os payloads."""
        return self.payload[:2]

    def checksum_ok(self, data: bytes) -> bool:
        if self.offset + self.length >= len(data):
            return False
        trailer = data[self.offset + self.length]
        return (sum(self.payload) + trailer) & 0xFF == 0xFF


@dataclass
class Group:
    tag_raw: bytes
    offset: int
    records: list[Record]

    @property
    def tag(self) -> str:
        """Tag crua, sem NUL a direita."""
        return self.tag_raw.rstrip(b"\x00").decode("latin1")

    @property
    def reversed_tag(self) -> str:
        """Mnemônico com os bytes invertidos (ex.: ``LLIV`` -> ``VILL``)."""
        return self.tag_raw.rstrip(b"\x00")[::-1].decode("latin1")


@dataclass
class DatFile:
    path: Path
    size: int
    sha256: str
    trailer_offset: int
    trailer_length: int
    groups: list[Group]

    def group(self, tag: str) -> Group:
        wanted = tag.encode("latin1")
        for group in self.groups:
            if group.tag_raw.rstrip(b"\x00") == wanted:
                return group
        raise KeyError(f"grupo {tag!r} ausente em {self.path.name}")


def _u16(data: bytes, offset: int) -> int:
    if offset + 2 > len(data):
        raise FormatError(f"u16 fora do arquivo em 0x{offset:x}")
    return struct.unpack_from("<H", data, offset)[0]


def _u32(data: bytes, offset: int) -> int:
    if offset + 4 > len(data):
        raise FormatError(f"u32 fora do arquivo em 0x{offset:x}")
    return struct.unpack_from("<I", data, offset)[0]


def read_dat(data: bytes, path: Path | None = None) -> DatFile:
    """Le o container agrupado de 1992 a partir dos bytes."""
    if len(data) < HEADER_SIZE:
        raise FormatError("arquivo menor que o header de 6 bytes")
    trailer_offset = _u32(data, 0)
    trailer_length = _u16(data, 4)
    if trailer_length < 2:
        raise FormatError("trailer curto demais")
    if trailer_offset + trailer_length != len(data):
        raise FormatError(
            "trailer nao termina no fim do arquivo "
            f"(0x{trailer_offset:x}+0x{trailer_length:x} != 0x{len(data):x})"
        )
    trailer = data[trailer_offset : trailer_offset + trailer_length]
    n_groups = _u16(trailer, 0)
    if 2 + n_groups * GROUP_ENTRY_SIZE > len(trailer):
        raise FormatError(
            f"tabela de {n_groups} grupos nao cabe no trailer de {len(trailer)}"
        )

    groups: list[Group] = []
    for index in range(n_groups):
        base = 2 + index * GROUP_ENTRY_SIZE
        tag_raw = trailer[base : base + 4]
        group_offset = _u16(trailer, base + 4)
        if group_offset + 2 > len(trailer):
            raise FormatError(
                f"grupo {index} aponta para 0x{group_offset:x}, alem do trailer"
            )
        count = _u16(trailer, group_offset)
        table_end = group_offset + 2 + count * RECORD_SIZE
        if table_end > len(trailer):
            raise FormatError(
                f"grupo {tag_raw!r} tem {count} registros e passa do trailer"
            )
        records: list[Record] = []
        for item in range(count):
            rec = group_offset + 2 + item * RECORD_SIZE
            record_id, offset, length, record_type, pad = struct.unpack_from(
                "<HIHHB", trailer, rec
            )
            if offset + length > len(data):
                raise FormatError(
                    f"registro {record_id} do grupo {tag_raw!r} "
                    f"passa do arquivo (0x{offset:x}+0x{length:x})"
                )
            records.append(
                Record(
                    record_id=record_id,
                    offset=offset,
                    length=length,
                    record_type=record_type,
                    pad=pad,
                    payload=data[offset : offset + length],
                )
            )
        groups.append(Group(tag_raw=tag_raw, offset=group_offset, records=records))

    return DatFile(
        path=path or Path("<bytes>"),
        size=len(data),
        sha256=hashlib.sha256(data).hexdigest(),
        trailer_offset=trailer_offset,
        trailer_length=trailer_length,
        groups=groups,
    )


def read_path(path: Path) -> DatFile:
    return read_dat(path.read_bytes(), path)


def verify(dat: DatFile, data: bytes) -> tuple[int, int]:
    """Devolve (registros com checksum valido, total de registros)."""
    total = 0
    good = 0
    for group in dat.groups:
        for record in group.records:
            total += 1
            if record.checksum_ok(data):
                good += 1
    return good, total


def _summary(dat: DatFile, data: bytes) -> dict[str, object]:
    groups = []
    for group in dat.groups:
        ids = [record.record_id for record in group.records]
        groups.append(
            {
                "tag": group.tag,
                "tag_raw_hex": group.tag_raw.hex(),
                "reversed_tag": group.reversed_tag,
                "group_table_offset": group.offset,
                "count": len(group.records),
                "id_min": min(ids) if ids else None,
                "id_max": max(ids) if ids else None,
                "types": sorted({record.record_type for record in group.records}),
                "length_min": min((r.length for r in group.records), default=None),
                "length_max": max((r.length for r in group.records), default=None),
                "checksums_ok": sum(1 for r in group.records if r.checksum_ok(data)),
            }
        )
    return {
        "path": str(dat.path),
        "size": dat.size,
        "sha256": dat.sha256,
        "trailer_offset": dat.trailer_offset,
        "trailer_length": dat.trailer_length,
        "groups": groups,
    }


def _allowed_out(path: Path) -> bool:
    resolved = path.resolve()
    root = ROOT.resolve()
    try:
        relative = resolved.relative_to(root)
    except ValueError:
        return True
    if not relative.parts:
        return False
    if relative.parts[0] in ("build",):
        return True
    return relative.parts[:2] == ("assets", "extracted")


def _cmd_list(args: argparse.Namespace) -> int:
    summaries = []
    for path in args.paths:
        dat = read_path(path)
        summaries.append(_summary(dat, path.read_bytes()))
    if args.json:
        if len(summaries) == 1:
            print(json.dumps(summaries[0], indent=2, ensure_ascii=False))
        else:
            print(json.dumps(summaries, indent=2, ensure_ascii=False))
        return 0
    for summary in summaries:
        print(
            f"{summary['path']}: {summary['size']} bytes  "
            f"trailer=0x{summary['trailer_offset']:x}+{summary['trailer_length']}  "
            f"grupos={len(summary['groups'])}"
        )
        for group in summary["groups"]:
            print(
                "  {tag:4s} rev={reversed_tag:4s} n={count:3d} "
                "ids={id_min}..{id_max} types={types} "
                "len={length_min}..{length_max} checksum={checksums_ok}/{count}".format(
                    **group
                )
            )
    return 0


def _cmd_verify(args: argparse.Namespace) -> int:
    failed = 0
    for path in args.paths:
        data = path.read_bytes()
        dat = read_dat(data, path)
        good, total = verify(dat, data)
        status = "OK" if good == total else "FALHA"
        print(f"{path}: {good}/{total} checksums {status}")
        if good != total:
            failed += 1
    return 1 if failed else 0


def _cmd_extract(args: argparse.Namespace) -> int:
    out = args.out
    if not _allowed_out(out):
        raise SystemExit(
            "saida recusada: o payload e' material do original; grave apenas em "
            "build/, assets/extracted/ ou fora do repositorio"
        )
    dat = read_path(args.path)
    group = dat.group(args.group)
    out.mkdir(parents=True, exist_ok=True)
    limit = args.limit if args.limit is not None else len(group.records)
    if limit < 0:
        raise SystemExit("--limit nao pode ser negativo")
    written = 0
    for record in group.records[:limit]:
        target = out / f"{record.record_id:04d}.bin"
        target.write_bytes(record.payload)
        written += 1
    print(f"{written} registros do grupo {args.group} em {out}")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Le containers agrupados do Deluxe 1992 (somente leitura)."
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_list = sub.add_parser("list", help="lista grupos e registros")
    p_list.add_argument("paths", nargs="+", type=Path)
    p_list.add_argument("--json", action="store_true")
    p_list.set_defaults(func=_cmd_list)

    p_verify = sub.add_parser("verify", help="confere todos os checksums")
    p_verify.add_argument("paths", nargs="+", type=Path)
    p_verify.set_defaults(func=_cmd_verify)

    p_extract = sub.add_parser("extract", help="extrai payloads de um grupo")
    p_extract.add_argument("path", type=Path)
    p_extract.add_argument("--group", required=True)
    p_extract.add_argument("--out", required=True, type=Path)
    p_extract.add_argument("--limit", type=int)
    p_extract.set_defaults(func=_cmd_extract)

    args = parser.parse_args(argv)
    try:
        return args.func(args)
    except (FormatError, KeyError, OSError) as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

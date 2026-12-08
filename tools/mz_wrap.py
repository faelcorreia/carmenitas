#!/usr/bin/env python3
"""Wrap a flat, un-relocated DOS image in a minimal MZ header for REA/Ghidra.

REA's DOS lane uses Ghidra's MzLoader (x86:LE:16:Real Mode), so a flat base-0
image (the output of the project's unpackers) needs an MZ envelope before it
can be analyzed. This script writes a 0x200-byte header with no relocations
and the complete image as module. It never modifies the input image.

Entry/stack can be supplied explicitly:

    python3 -I tools/mz_wrap.py --image build/deluxe-1992/CARMEN_UNPACKED.BIN \
        --out build/rea/deluxe_wrapped.exe \
        --ip 0xB38A --cs 0xD3E --ss 0x241B --sp 0x1000

Or read from the packer's private 18-byte header in the packed EXE:

    python3 -I tools/mz_wrap.py --packed assets/originals/.../CARMEN.EXE \
        --private-offset 0x21F60 \
        --image build/deluxe-1992/CARMEN_UNPACKED.BIN \
        --out build/rea/deluxe_wrapped.exe

Private header (little-endian):

    +0 u16 ip   +2 u16 cs   +4 u16 load   +6 u16 hsize
    +8 u16 sp  +10 u16 ss  +12 u16 paras +14 u16 type
    +16 u16 signature (default 0x4252, "RB")

The image is assumed to be the module at load 0; if the private header reports
`load != 0`, pass `--ip/--cs/--ss/--sp` explicitly after resolving the entry in
the image. REA's MzLoader loads the module at segment 0x1000, so an image offset
`a` becomes the analysis address `0x10000 + a`.

The output is a derived artifact of the original game. Write it under build/
(or another ignored directory) and never publish or version it.
"""

from __future__ import annotations

import argparse
import struct
import sys
from pathlib import Path

MZ_HEADER_SIZE = 0x200
PRIVATE_HEADER_SIZE = 18


def _u16(data: bytes, offset: int) -> int:
    return struct.unpack_from("<H", data, offset)[0]


def _parse_private_header(
    data: bytes, module_offset: int, signature: int
) -> tuple[int, int, int, int, int]:
    start = MZ_HEADER_SIZE + module_offset
    if len(data) < start + PRIVATE_HEADER_SIZE:
        raise SystemExit("packed EXE is too short for the private header")
    ip, cs, load, _hsize, sp, ss = struct.unpack_from("<6H", data, start)
    found = _u16(data, start + 16)
    if found != signature:
        raise SystemExit(
            f"unexpected private header signature: {found:#06x} "
            f"(expected {signature:#06x})"
        )
    return ip, cs, load, ss, sp


def _checked_word(value: int, name: str) -> int:
    if not 0 <= value <= 0xFFFF:
        raise SystemExit(f"{name} fora de 16 bits: {value:#x}")
    return value


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Wrap a flat DOS image in a minimal MZ header for REA/Ghidra."
    )
    parser.add_argument("--image", required=True, type=Path, help="flat base-0 image")
    parser.add_argument("--out", required=True, type=Path, help="output MZ file")
    parser.add_argument("--packed", type=Path, help="packed EXE with the private header")
    parser.add_argument(
        "--private-offset",
        type=lambda value: int(value, 0),
        default=0x21F60,
        help="private header offset inside the packed module (default 0x21F60)",
    )
    parser.add_argument(
        "--signature",
        type=lambda value: int(value, 0),
        default=0x4252,
        help="private header signature (default 0x4252)",
    )
    parser.add_argument("--ip", type=lambda value: int(value, 0))
    parser.add_argument("--cs", type=lambda value: int(value, 0))
    parser.add_argument("--ss", type=lambda value: int(value, 0))
    parser.add_argument("--sp", type=lambda value: int(value, 0))
    args = parser.parse_args()

    module = args.image.read_bytes()
    if not module:
        raise SystemExit("empty image")

    if args.packed is not None:
        packed = args.packed.read_bytes()
        ip, cs, load, ss, sp = _parse_private_header(
            packed, args.private_offset, args.signature
        )
        if load != 0:
            raise SystemExit(
                f"private header reports load={load:#x}; pass --ip/--cs/--ss/--sp "
                "explicitly after resolving the entry in the image"
            )
    else:
        if None in (args.ip, args.cs, args.ss, args.sp):
            raise SystemExit(
                "without --packed, --ip/--cs/--ss/--sp are required"
            )
        ip, cs, ss, sp = args.ip, args.cs, args.ss, args.sp

    ip = _checked_word(ip, "ip")
    cs = _checked_word(cs, "cs")
    ss = _checked_word(ss, "ss")
    sp = _checked_word(sp, "sp")

    total = MZ_HEADER_SIZE + len(module)
    if total % 0x200 == 0:
        pages = total // 0x200
        last = 0
    else:
        pages = total // 0x200 + 1
        last = total % 0x200
    if pages > 0xFFFF:
        raise SystemExit("imagem grande demais para os campos de pagina do MZ")

    header = bytearray(MZ_HEADER_SIZE)
    struct.pack_into(
        "<14H",
        header,
        0,
        0x5A4D,  # e_magic
        last,  # e_cblp
        pages,  # e_cp
        0,  # e_crlc (no relocations)
        MZ_HEADER_SIZE // 16,  # e_cparhdr
        0x1000,  # e_minalloc
        0xFFFF,  # e_maxalloc
        ss,  # e_ss
        sp,  # e_sp
        0,  # e_csum
        ip,  # e_ip
        cs,  # e_cs
        0x1C,  # e_lfarlc
        0,  # e_ovno
    )
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes(bytes(header) + module)
    entry = cs * 16 + ip
    print(
        f"wrote {args.out} ({args.out.stat().st_size} bytes); "
        f"entry in image = {entry:#x}; analysis entry = {0x10000 + entry:#x}; "
        f"pages={pages} last={last}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Extract printable strings from the DOS executable or from the unpacked
flat image, mapping offsets to linear addresses.

Packed MZ image (header 0x200 bytes, load segment 0x1000):
    file_offset >= 0x200  ->  address = file_offset - 0x200 + 0x10000

Unpacked flat image (`--unpacked`):
    address = file_offset

Outputs:
    assets/extracted/1986/strings/carmen-exe-strings.tsv      (packed MZ)
    assets/extracted/1986/strings/unpacked-strings.tsv        (--unpacked)
"""
from __future__ import annotations

import argparse
from pathlib import Path

MZ_HEADER = 0x200
LOAD_LINEAR = 0x10000
MIN_LEN = 4
PRINTABLE = set(range(0x20, 0x7F)) | {0x09}


def to_address(offset: int) -> str:
    if offset < MZ_HEADER:
        return f"HEADER:0x{offset:03x}"
    return f"0x{LOAD_LINEAR + offset - MZ_HEADER:05x}"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("exe", type=Path)
    ap.add_argument("--out", type=Path, default=None)
    ap.add_argument("--min-len", type=int, default=MIN_LEN)
    ap.add_argument("--unpacked", action="store_true",
                    help="input is the flat unpacked image; addresses are offsets")
    args = ap.parse_args()

    data = args.exe.read_bytes()
    default_name = ("unpacked-strings.tsv" if args.unpacked
                    else "carmen-exe-strings.tsv")
    out = args.out or (Path(__file__).resolve().parents[1]
                       / "assets" / "extracted" / "1986" / "strings"
                       / default_name)
    out.parent.mkdir(parents=True, exist_ok=True)

    rows: list[tuple[int, str]] = []
    start = None
    for i, b in enumerate(data + b"\x00"):
        if b in PRINTABLE:
            if start is None:
                start = i
        else:
            if start is not None and i - start >= args.min_len:
                text = data[start:i].decode("latin-1").replace("\t", "\\t")
                rows.append((start, text))
            start = None

    with out.open("w", encoding="utf-8") as fh:
        fh.write("# file_offset\tlinear_address\tlength\tstring\n")
        for off, text in rows:
            address = f"0x{off:05x}" if args.unpacked else to_address(off)
            fh.write(f"0x{off:05x}\t{address}\t{len(text)}\t{text}\n")
    print(f"strings={len(rows)} out={out}")


if __name__ == "__main__":
    main()

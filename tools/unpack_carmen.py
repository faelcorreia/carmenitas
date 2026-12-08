#!/usr/bin/env python3
"""Statically unpack assets/originals/1986/CARMEN.EXE.

The distribution EXE is wrapped by a small self-relocating packer whose stub
lives at the end of the file. The stub reads a backwards RLE stream:

    [payload bytes...][count_lo][count_hi][cmd]

from high addresses down. cmd & 0xFE == 0xB0 fills `count` bytes with the
payload byte at `pos - 3`; cmd & 0xFE == 0xB2 copies `count` literal bytes.
Bit 0 of cmd means "apply the relocation table after this command".

The unpacked payload is a flat memory image of the original program. It is
written from its last byte down to its first byte, so the stream output is
reversed to recover image order.

One subtlety: the stub's destination starts one byte *below* the load segment
(base linear - 1), so the first decompressed byte lands outside the program
module (in the last byte before the load segment).  Therefore the module
image is `reverse(stream_output)[1:]`.  This was verified against the stub's
relocation table: entry `0xd2` in window `0x1000` must point at the immediate
of `mov ax,0` at module offset `0x100d2`, and that only holds for the shifted
image.  It also fixes every data reference in the program (suspect table,
attribute labels, message strings), all of which were off by one before.

This script never executes the target. Output:
    assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN
    assets/extracted/1986/unpacked/packed-metadata.json
    assets/extracted/1986/unpacked/relocations.json
"""
from __future__ import annotations

import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXE = ROOT / "assets" / "originals" / "1986" / "CARMEN.EXE"
OUT = ROOT / "assets" / "extracted" / "1986" / "unpacked"

MZ_HEADER = 0x200
LOAD_LINEAR = 0x10000
# Entry stub (MZ CS:IP = 0666:0012). The stub's private header begins 0x12
# bytes before the entry and the backwards stream starts at header+0x04.
ENTRY_LINEAR = LOAD_LINEAR + 0x6660 + 0x12  # 0x16672
STREAM_START = ENTRY_LINEAR - 0x20          # 0x16652, verified from scan
RELOC_TABLE = LOAD_LINEAR + 0x6660 + 0x12d  # 0x1678d


def linear_to_file(addr: int) -> int:
    return addr - LOAD_LINEAR + MZ_HEADER


def read(data: bytes, addr: int, size: int) -> bytes:
    off = linear_to_file(addr)
    if off < 0 or off + size > len(data):
        raise ValueError(f"read out of range: {addr:#x} size {size}")
    return data[off:off + size]


def parse_relocations(data: bytes) -> dict:
    """Parse the packer's custom relocation table.

    The table is a sequence of per-64KiB-window counts. After the count comes
    that many 16-bit offsets. The stub adds the load segment to the word at
    (load_segment + window):offset.
    """
    off = linear_to_file(RELOC_TABLE)
    p = off
    windows = []
    window = 0
    while window <= 0xF000:
        count = struct.unpack_from("<H", data, p)[0]
        p += 2
        offsets = []
        if count:
            offsets = list(struct.unpack_from(f"<{count}H", data, p))
            p += 2 * count
        windows.append({"window": window, "count": count, "offsets": offsets})
        window += 0x1000
    return {
        "table_linear": f"0x{RELOC_TABLE:05x}",
        "table_file_offset": f"0x{off:05x}",
        "table_end_file_offset": f"0x{p:05x}",
        "windows": windows,
        "note": (
            "The stub's entry offsets point at the opcode of mov ax,0 / mov dx,0; "
            "the relocated segment word is the immediate at offset+1. The raw "
            "image keeps those immediates as 0, which matches a flat image base "
            "of 0 used for static analysis."
        ),
    }


def unpack(data: bytes) -> tuple[bytes, list[dict]]:
    si = STREAM_START
    written = bytearray()
    commands: list[dict] = []
    while si >= LOAD_LINEAR:
        cmd = read(data, si, 1)[0]
        count = struct.unpack("<H", read(data, si - 2, 2))[0]
        if cmd & 0xFE == 0xB0:
            if si - 3 < LOAD_LINEAR:
                raise ValueError(f"fill header crosses image base at {si:#x}")
            fill = read(data, si - 3, 1)[0]
            written += bytes([fill]) * count
            commands.append({"addr": f"0x{si:05x}", "cmd": "fill",
                             "count": count, "value": fill})
            si -= 4
        elif cmd & 0xFE == 0xB2:
            # F27 (reference/screens-1986.md §9.7): o stub copia com DF=1 a
            # partir de si-3 (o byte "x" do cabeçalho entra no bloco), então
            # o bloco é [si-2-count, si-3] e o próximo comando começa em
            # start-1. Antes o bloco era [si-3-count, si-4], deslocado em 1 byte.
            start = si - 2 - count
            if start - 1 < LOAD_LINEAR - 1:
                raise ValueError(
                    f"literal crosses image base: addr {si:#x} count {count}")
            block = read(data, start, count)[::-1]
            written += block
            commands.append({"addr": f"0x{si:05x}", "cmd": "copy",
                             "count": count, "source": f"0x{start:05x}"})
            si = start - 1
        else:
            raise ValueError(f"unknown packer command {cmd:#02x} at {si:#05x}")
        # Bit 0 requests relocation. We leave the image unrelocated (base 0).
    if si != LOAD_LINEAR - 1:
        raise ValueError(f"stream ended at {si:#x}, expected {LOAD_LINEAR - 1:#x}")
    # F27 (§9.7): a escrita do stub produz um byte a mais que o módulo; o
    # último byte escrito (o mais alto em endereço, fora do segmento de código
    # que termina em 0x13a2e) é descartado. Com a decodificação corrigida, a
    # imagem tem 80431 bytes (0x13a2f), como o layout.
    image = bytes(written[::-1])[:-1]
    return image, commands


def main() -> None:
    data = EXE.read_bytes()
    if data[:2] != b"MZ":
        raise SystemExit("not an MZ executable")

    e_cblp, e_cp, e_crlc, e_cparhdr, e_minalloc, e_maxalloc, e_ss, e_sp, \
        e_csum, e_ip, e_cs, e_lfarlc, e_ovno = struct.unpack_from(
            "<HHHHHHHHHHHHH", data, 2)

    image, commands = unpack(data)
    relocs = parse_relocations(data)

    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "CARMEN_UNPACKED.BIN").write_bytes(image)
    meta = {
        "target": "assets/originals/1986/CARMEN.EXE",
        "packed_size": len(data),
        "unpacked_size": len(image),
        "mz_header": {
            "e_cblp": e_cblp, "e_cp": e_cp, "e_crlc": e_crlc,
            "e_cparhdr": e_cparhdr, "e_minalloc": e_minalloc,
            "e_maxalloc": e_maxalloc, "e_ss": f"0x{e_ss:04x}",
            "e_sp": f"0x{e_sp:04x}", "e_ip": f"0x{e_ip:04x}",
            "e_cs": f"0x{e_cs:04x}", "e_lfarlc": e_lfarlc, "e_ovno": e_ovno,
        },
        "stub_entry_linear": f"0x{ENTRY_LINEAR:05x}",
        "stream_start_linear": f"0x{STREAM_START:05x}",
        "commands": len(commands),
        "fill_commands": sum(1 for c in commands if c["cmd"] == "fill"),
        "copy_commands": sum(1 for c in commands if c["cmd"] == "copy"),
        "unpacked_image_base_for_static_analysis": "0x00000",
        "one_byte_shift": (
            "F27: copy blocks are [si-2-count, si-3] (DF=1 rep movs from "
            "si-3), next command at start-1; the image is the raw stream "
            "reversal without its last byte (the byte outside the module)."
        ),
        "original_entry": {
            "cs": "0x100d", "ip": "0x0000",
            "linear_if_base_zero": "0x100d0",
        },
        "layout_hypothesis": [
            "0x00000-0x0ffff  DGROUP (data + zero-filled BSS)",
            "0x10000-0x100cf  padding",
            "0x100d0-0x13a2e  code segment(s), entry at 0x100d0",
        ],
        "stream_commands": commands,
    }
    (OUT / "packed-metadata.json").write_text(json.dumps(meta, indent=2) + "\n")
    (OUT / "relocations.json").write_text(json.dumps(relocs, indent=2) + "\n")

    print(f"packed={len(data)} unpacked={len(image)} commands={len(commands)}")
    print(f"image={OUT / 'CARMEN_UNPACKED.BIN'}")
    print(f"entry=0x100d0 bytes={image[0x100d0:0x100e0].hex(' ')}")
    print(f"label table SEX: @0x{image.find(b'SEX: '):#x}"
          f"  suspect_count=0x{int.from_bytes(image[0x1b2:0x1b4], 'little'):x}"
          f"  carmen_ptr=0x{int.from_bytes(image[0x1b4:0x1b6], 'little'):04x}")
    # The relocation table must land on zero immediates in the module image.
    for w in relocs["windows"]:
        for off in w["offsets"]:
            target = (w["window"] << 4) + off
            value = int.from_bytes(image[target:target + 2], "little")
            if value != 0:
                raise SystemExit(
                    f"relocation target 0x{target:05x} is {value:#06x}, not zero")
    print(f"relocations={sum(w['count'] for w in relocs['windows'])} all-zero "
          f"(image base 0)")
    for needle in (b"Carmen Sandiego", b"CARMEN.DAT", b".CIT",
                   b"WHERE IN THE WORLD"):
        print(f"{needle!r}: {image.find(needle):#x}")


if __name__ == "__main__":
    main()

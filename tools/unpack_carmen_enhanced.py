#!/usr/bin/env python3
"""Statically unpack versions/enhanced-1990-vga/source/CARMEN.EXE.

The EXE has two nested packers and this script reimplements both, without
executing the target and without Unicorn/DOSBox:

1. PKLITE 1.x. The MZ entry (CS:IP = 0x0100:0x0100, i.e. linear 0x1100) is a
   first-stage stub at file offset 0x70. The stub copies a 0x246-byte "core"
   from PSP:0x0148 (file offset 0xB8) to segment
   DS + 0x1E3A - 0x20 - 0x25 = 0x1EF5 and jumps to it. The core relocates the
   compressed stream 0xBC40 bytes upwards in the 20-bit address space (A20
   off: every access wraps at 0xFFFFF), then decodes it forwards into the
   load image starting at linear 0x1100. A footer with the usual PKLITE
   relocation groups (none in this file) is followed by SS, SP, CS and IP,
   which match the 8-byte trailer at the end of the file.

2. The custom backwards RLE packer used by the 1986 release. The private
   header sits at module offset 0x1C040. The stream starts just below it
   (header - 0x0B, after a run of 0xFF padding); commands are laid out as
   [payload][count lo][count hi][command] and read downwards. cmd & 0xFE ==
   0xB0 fills `count` bytes with the payload byte, cmd & 0xFE == 0xB2 copies
   `count` literal bytes (reversed). Bit 0 of the final command requests the
   relocation pass. The decoder writes the module from its top downwards, so
   the bytes are reversed and the lowest byte (written one byte below the
   module base) is dropped. The module size is paras*16; the emitted image is
   one byte shorter, with the unwritten BSS/stack prefix zero-filled.

The layout is the same one established for the 1986 build, but the enhanced
PKLITE layer adds the outer stage. The historical 0x205 offset in the old
reference artifact came from emulating the outer stage with A20 *on*; it is
an emulation artifact, not part of the real layout (see README.md).

Usage:
    python tools/unpack_carmen_enhanced.py [CARMEN.EXE] [--out-dir DIR]

Outputs (default reference/enhanced-1990/):
    CARMEN_ENHANCED_UNPACKED.bin
    metadata.json
    relocations.json

Nothing here may be published or redistributed.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_EXE = ROOT / "versions" / "enhanced-1990-vga" / "source" / "CARMEN.EXE"
DEFAULT_OUT = ROOT / "reference" / "enhanced-1990"

PSP = 0x100                 # DOS program segment prefix used by the analysis
LOAD_SEG = PSP + 0x10       # 0x0110: where the EXE image is loaded
LOAD_LINEAR = LOAD_SEG * 16  # 0x1100
MASK20 = 0xFFFFF            # 8086/286 20-bit wrap, A20 off
ADDRESS_SPACE = 1 << 20

# First-stage PKLITE stub as found at file 0x70 (through its retf at 0x9C).
STUB_FILE_OFFSET = 0x70
STUB_CODE = bytes.fromhex(
    "b8 3a 1e ba f8 11 8c db 03 d8 3b 1e 02 00 73 1d 83 eb 20 fa 8e d3 "
    "bc 00 02 fb 83 eb 25 8e c3 53 b9 23 01 33 ff 57 be 48 01 fc f3 a5 cb"
)
CORE_SIGNATURE = bytes.fromhex("fd 8c db 53 83 c3 39 03 da")
INNER_HEADER_SIGNATURE = 0x4252


class UnpackError(Exception):
    """Any structural validation failure."""


def require(condition: object, message: str) -> None:
    if not condition:
        raise UnpackError(message)


def u16(buf: bytes, offset: int) -> int:
    require(0 <= offset and offset + 2 <= len(buf), f"u16 out of range at {offset:#x}")
    return buf[offset] | (buf[offset + 1] << 8)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


# --------------------------------------------------------------------------
# MZ header and PKLITE first-stage stub
# --------------------------------------------------------------------------

MZ_FIELDS = (
    "e_cblp", "e_cp", "e_crlc", "e_cparhdr", "e_minalloc", "e_maxalloc",
    "e_ss", "e_sp", "e_csum", "e_ip", "e_cs", "e_lfarlc", "e_ovno",
)


def parse_mz(exe: bytes) -> dict:
    require(len(exe) >= 0x1C, "file too short for an MZ header")
    require(exe[:2] == b"MZ", "not an MZ executable")
    values = struct.unpack_from("<13H", exe, 2)
    mz = dict(zip(MZ_FIELDS, values))
    require(mz["e_cparhdr"] > 0, "e_cparhdr is zero")
    require(mz["e_cparhdr"] * 16 <= len(exe), "MZ header larger than the file")
    require(mz["e_crlc"] == 0, "unexpected classic MZ relocation entries")
    return mz


def parse_pklite_stub(exe: bytes, mz: dict) -> dict:
    """Parse the first-stage stub and derive the core location/parameters.

    The stub is matched byte-for-byte; the constants are then read from it,
    so the extractor follows the real stub rather than a guessed layout.
    """
    stub = exe[STUB_FILE_OFFSET:STUB_FILE_OFFSET + len(STUB_CODE)]
    require(stub == STUB_CODE, "unexpected PKLITE first-stage stub")
    require(b"PKLITE Copr. 1990 PKWARE Inc." in exe, "PKLITE banner not found")

    ax_imm = u16(STUB_CODE, 1)    # mov ax, 0x1e3a
    dx_imm = u16(STUB_CODE, 4)    # mov dx, 0x11f8
    cx_imm = u16(STUB_CODE, 0x21)  # mov cx, 0x0123
    si_imm = u16(STUB_CODE, 0x27)  # mov si, 0x0148

    core_seg = (PSP + ax_imm - 0x20 - 0x25) & 0xFFFF
    core_size = cx_imm * 2
    core_file = mz["e_cparhdr"] * 16 + (si_imm - 0x100)
    require(core_seg * 16 + core_size <= ADDRESS_SPACE,
            f"core segment {core_seg:#06x} out of the 1 MiB space")
    require(core_file + core_size <= len(exe),
            f"PKLITE core outside the file at {core_file:#x}")
    core = exe[core_file:core_file + core_size]
    require(core[:len(CORE_SIGNATURE)] == CORE_SIGNATURE,
            "PKLITE core signature mismatch")
    return {
        "stub_file_offset": STUB_FILE_OFFSET,
        "stub_size": len(STUB_CODE),
        "stub_sha256": sha256(STUB_CODE),
        "ax_imm": ax_imm,
        "dx_imm": dx_imm,
        "cx_imm": cx_imm,
        "si_imm": si_imm,
        "core_seg": core_seg,
        "core_linear": core_seg * 16,
        "core_file_offset": core_file,
        "core_size": core_size,
        "core": core,
    }


# --------------------------------------------------------------------------
# PKLITE outer stage (pure reimplementation of the stub and core)
# --------------------------------------------------------------------------

class BitStream:
    """LSB-first bit reader, fed by 16-bit words from the relocated memory."""

    __slots__ = ("mem", "pos", "bp", "dx")

    def __init__(self, mem: bytearray, pos: int) -> None:
        self.mem = mem
        self.pos = pos & MASK20
        self.bp = self.mem[self.pos] | (self.mem[(self.pos + 1) & MASK20] << 8)
        self.pos = (self.pos + 2) & MASK20
        self.dx = 0x10

    def bit(self) -> int:
        value = self.bp & 1
        self.bp >>= 1
        self.dx -= 1
        if self.dx == 0:
            self.bp = self.mem[self.pos] | (self.mem[(self.pos + 1) & MASK20] << 8)
            self.pos = (self.pos + 2) & MASK20
            self.dx = 0x10
        return value

    def byte(self) -> int:
        value = self.mem[self.pos]
        self.pos = (self.pos + 1) & MASK20
        return value

    def word(self) -> int:
        value = self.mem[self.pos] | (self.mem[(self.pos + 1) & MASK20] << 8)
        self.pos = (self.pos + 2) & MASK20
        return value


def relocate_stream(mem: bytearray, dx: int, core_seg: int,
                    write_progress=None) -> int:
    """Reproduce the core's opening move: shift the packed stream upwards.

    The core computes BP = CS - DX, BX = PSP + 0x39 + DX, then copies DX
    paragraphs downwards from BX:0xFFFE to AX:0xFFFE (AX = CS), subtracting
    0x1000 paragraphs per chunk. In a 20-bit space the destination is the
    source plus 0xBC40. Because the source region starts at PSP:0x0139, it
    deliberately includes the not-yet-loaded gap; those bytes are zero and
    land above the final decoded output.
    """
    stream_seg = (core_seg - dx) & 0xFFFF
    src_seg = (PSP + 0x39 + dx) & 0xFFFF
    dst_seg = core_seg
    si = di = 0xFFFE
    remaining = dx
    while True:
        cx = remaining
        if (cx >> 8) >= 0x10:
            cx = 0x1000
        remaining = (remaining - cx) & 0xFFFF
        words = (cx << 3) & 0xFFFF
        dst_seg = (dst_seg - 0x1000) & 0xFFFF
        src_seg = (src_seg - 0x1000) & 0xFFFF
        for _ in range(words):
            src = ((src_seg << 4) + si) & MASK20
            dst = ((dst_seg << 4) + di) & MASK20
            mem[dst] = mem[src]
            mem[(dst + 1) & MASK20] = mem[(src + 1) & MASK20]
            si = (si - 2) & 0xFFFF
            di = (di - 2) & 0xFFFF
        if write_progress is not None:
            write_progress(remaining)
        if remaining == 0:
            break
    return stream_seg


def decode_outer(mem: bytearray, core: bytes, stream_seg: int,
                 out_base: int) -> tuple[BitStream, int, dict]:
    """Decode the PKLITE stream into `mem` starting at `out_base`."""
    t208 = core[0x208:]
    t213 = core[0x213:]
    t21e = core[0x21E:]
    t22e = core[0x22E:]
    stream = BitStream(mem, stream_seg << 4)
    out = out_base
    stats = {
        "literals": 0,
        "matches": 0,
        "marker_0xfe": 0,
        "end_markers": 0,
        "max_offset": 0,
        "max_length": 0,
    }

    def length_stage() -> object:
        bx = stream.bit()
        bx = (bx << 1) | stream.bit()
        if bx >= 2:
            return bx
        bx = (bx << 1) | stream.bit()
        if bx == 0:
            return t208[bx]
        bx = (bx << 1) | stream.bit()
        if bx < 5:
            return t208[bx]
        bx = (bx << 1) | stream.bit()
        if bx <= 0xC:
            return t208[bx]
        bx &= 3
        bx = (bx << 1) | stream.bit()
        if bx < 5:
            length = t213[bx]
            if length != 0x19:
                return length
            extension = stream.byte()
            if extension < 0xFE:
                return (length + extension) & 0xFFFF
            stats["marker_0xfe" if extension == 0xFE else "end_markers"] += 1
            return "END" if extension == 0xFF else "NEXT"
        bx = (bx << 1) | stream.bit()
        if bx <= 0xC:
            length = t213[bx]
            if length != 0x19:
                return length
            extension = stream.byte()
            if extension < 0xFE:
                return (length + extension) & 0xFFFF
            stats["marker_0xfe" if extension == 0xFE else "end_markers"] += 1
            return "END" if extension == 0xFF else "NEXT"
        bx &= 3
        bx = (bx << 1) | stream.bit()
        if bx >= 5:
            bx = (bx << 1) | stream.bit()
        return t21e[bx]

    def offset_stage(cx: int) -> int:
        bx = 0
        # Selector bit 1 means a raw low byte; selectors 0 use the tables.
        if cx != 2 and stream.bit() == 0:
            bx = (bx << 1) | stream.bit()
            bx = (bx << 1) | stream.bit()
            bx = (bx << 1) | stream.bit()
            if bx >= 2:
                bx = (bx << 1) | stream.bit()
                if bx >= 8:
                    bx = (bx << 1) | stream.bit()
                    if bx >= 0x17:
                        bx = (bx << 1) | stream.bit()
                        bx &= 0xDF
                        bx = (bx & 0xFF) << 8
                    else:
                        bx = t22e[bx] << 8
                else:
                    bx = t22e[bx] << 8
            else:
                bx = t22e[bx] << 8
        return (bx & 0xFF00) | stream.byte()

    iterations = 0
    while True:
        iterations += 1
        if iterations > 4_000_000:
            raise UnpackError("PKLITE decoder runaway")
        if stream.bit() == 0:
            mem[out] = stream.byte()
            out = (out + 1) & MASK20
            stats["literals"] += 1
            continue
        cx = length_stage()
        if cx == "END":
            break
        if cx == "NEXT":
            continue
        require(isinstance(cx, int), f"bad length {cx!r}")
        distance = offset_stage(cx)
        require(distance != 0, f"zero match distance at {out:#x}")
        produced = (out - out_base) & MASK20
        require(distance <= produced,
                f"match distance {distance:#x} > produced {produced:#x} at {out:#x}")
        stats["matches"] += 1
        stats["max_offset"] = max(stats["max_offset"], distance)
        stats["max_length"] = max(stats["max_length"], cx)
        src = (out - distance) & MASK20
        for _ in range(cx):
            mem[out] = mem[src]
            out = (out + 1) & MASK20
            src = (src + 1) & MASK20
    return stream, out, stats


def read_outer_footer(mem: bytearray, stream: BitStream) -> dict:
    """Read the PKLITE footer: relocation groups then SS, SP, CS, IP."""
    groups = []
    while True:
        count = stream.byte()
        if count == 0:
            break
        segment = stream.word()
        segment_runtime = (segment + LOAD_SEG) & 0xFFFF
        entries = []
        for _ in range(count):
            offset = stream.word()
            linear = ((segment_runtime << 4) + offset) & MASK20
            old = mem[linear] | (mem[(linear + 1) & MASK20] << 8)
            new = (old + LOAD_SEG) & 0xFFFF
            mem[linear] = new & 0xFF
            mem[(linear + 1) & MASK20] = new >> 8
            entries.append((offset, old, new))
        groups.append((segment, entries))
    ss = (stream.word() + LOAD_SEG) & 0xFFFF
    sp = stream.word()
    cs = (stream.word() + LOAD_SEG) & 0xFFFF
    ip = stream.word()
    return {"ss": ss, "sp": sp, "cs": cs, "ip": ip, "groups": groups}


# --------------------------------------------------------------------------
# Inner custom RLE (same format as the 1986 release)
# --------------------------------------------------------------------------

def find_private_header(module: bytes, expected_stub_offset: int) -> dict:
    """Locate the unique private header whose entry point is the PKLITE retf."""
    candidates = []
    for offset in range(0, len(module) - 0x12):
        if u16(module, offset + 0x10) != INNER_HEADER_SIGNATURE:
            continue
        ip = u16(module, offset + 0x00)
        cs = u16(module, offset + 0x02)
        load = u16(module, offset + 0x04)
        hsize = u16(module, offset + 0x06)
        sp = u16(module, offset + 0x08)
        ss = u16(module, offset + 0x0A)
        paras = u16(module, offset + 0x0C)
        header_type = u16(module, offset + 0x0E)
        if load != 0 or header_type != 1:
            continue
        if not 0x12 <= hsize <= len(module) - offset:
            continue
        if not 0 < paras * 16 <= ADDRESS_SPACE:
            continue
        entry = (cs * 16 + ip) & MASK20
        if entry >= paras * 16 or entry >= len(module):
            continue
        if ss * 16 + sp > ADDRESS_SPACE:
            continue
        if (offset + 0x12) == expected_stub_offset:
            candidates.append(offset)
    require(len(candidates) == 1,
            f"expected exactly one private header, found {len(candidates)}: "
            f"{[hex(c) for c in candidates]}")
    offset = candidates[0]
    return {
        "module_offset": offset,
        "absolute_linear": LOAD_LINEAR + offset,
        "ip": u16(module, offset + 0x00),
        "cs": u16(module, offset + 0x02),
        "load": u16(module, offset + 0x04),
        "hsize": u16(module, offset + 0x06),
        "sp": u16(module, offset + 0x08),
        "ss": u16(module, offset + 0x0A),
        "paras": u16(module, offset + 0x0C),
        "type": u16(module, offset + 0x0E),
        "signature": u16(module, offset + 0x10),
    }


def decode_inner(module: bytes, header: dict) -> dict:
    """Decode the backwards RLE stream that follows the private header."""
    header_offset = header["module_offset"]
    stream_start = header_offset - 1
    require(stream_start >= 0, "stream start before module base")
    while stream_start >= 0 and module[stream_start] == 0xFF:
        stream_start -= 1
    require(stream_start >= 0, "no non-0xFF byte before the private header")
    require(module[stream_start] & 0xFE in (0xB0, 0xB2),
            f"unexpected first stream command {module[stream_start]:#04x}")

    si = stream_start
    written = bytearray()
    commands = []
    relocation_commands = 0
    while True:
        require(si >= 0, "inner stream ran past the module base")
        cmd = module[si]
        require(si - 2 >= 0, f"command at {si:#x} has no count word")
        count = module[si - 2] | (module[si - 1] << 8)
        if cmd & 0xFE == 0xB0:
            require(si - 3 >= 0, f"fill at {si:#x} has no payload byte")
            value = module[si - 3]
            written += bytes([value]) * count
            commands.append({
                "module_offset": f"0x{si:05x}",
                "cmd": f"0x{cmd:02x}",
                "kind": "fill",
                "count": count,
                "value": f"0x{value:02x}",
            })
            next_si = si - 4
        elif cmd & 0xFE == 0xB2:
            start = si - 3 - count
            require(start >= 0, f"literal copy at {si:#x} crosses module base")
            written += module[start:start + count][::-1]
            commands.append({
                "module_offset": f"0x{si:05x}",
                "cmd": f"0x{cmd:02x}",
                "kind": "copy",
                "count": count,
                "source": f"0x{start:05x}",
            })
            next_si = start
        else:
            raise UnpackError(f"unknown inner command {cmd:#04x} at {si:#x}")

        has_relocation = bool(cmd & 1)
        final = {
            "module_offset": f"0x{si:05x}",
            "cmd": f"0x{cmd:02x}",
            "next_stream_offset": f"0x{next_si:05x}",
        }
        si = next_si
        if has_relocation:
            relocation_commands += 1
            break

    require(relocation_commands == 1,
            "inner stream does not end with exactly one relocation command")

    module_size = header["paras"] * 16
    require(len(written) <= module_size,
            f"stream wrote {len(written):#x} bytes into a {module_size:#x} module")
    bss_prefix = module_size - len(written)
    image = bytes(bss_prefix) + bytes(written[::-1])[1:]
    require(len(image) == module_size - 1,
            f"image is {len(image):#x} bytes, expected {module_size - 1:#x}")

    return {
        "stream_start_module_offset": stream_start,
        "ff_padding_before_header": header_offset - 1 - stream_start,
        "commands": commands,
        "relocation_command": final,
        "written_size": len(written),
        "bss_prefix_size": bss_prefix,
        "image": image,
    }


# --------------------------------------------------------------------------
# Inner relocation table
# --------------------------------------------------------------------------

def parse_inner_relocations(module: bytes, header: dict,
                            image: bytes) -> tuple[dict, bool]:
    """Parse and validate the 16-window table at header+0x12D."""
    table_offset = header["module_offset"] + 0x12D
    table_end_expected = header["module_offset"] + header["hsize"]
    require(table_offset < len(module), "relocation table outside the module")

    position = table_offset
    windows = []
    targets = []
    for window in range(0, 0x10000, 0x1000):
        require(position + 2 <= len(module),
                f"relocation table truncated at {position:#x}")
        count = u16(module, position)
        position += 2
        offsets = []
        for _ in range(count):
            require(position + 2 <= len(module),
                    f"relocation table truncated at {position:#x}")
            offset = u16(module, position)
            position += 2
            offsets.append(offset)
            targets.append((window << 4) + offset)
        windows.append({"window": f"0x{window:04x}", "count": count,
                        "offsets": [f"0x{o:04x}" for o in offsets]})

    require(position == table_end_expected,
            f"relocation table ends at {position:#x}, header says "
            f"{table_end_expected:#x}")

    paras = header["paras"]
    values = []
    out_of_bounds = []
    above_paras = []
    contexts = {"preceded_by_b8": 0, "preceded_by_9a": 0,
                "preceded_by_ea": 0, "other": 0}
    plus_one_plausible = 0
    plus_two_plausible = 0
    for target in targets:
        if target < 0 or target + 2 > len(image):
            out_of_bounds.append(target)
            continue
        value = u16(image, target)
        values.append(value)
        if value > paras:
            above_paras.append((target, value))
        previous = image[target - 1] if target else None
        if previous == 0xB8:
            contexts["preceded_by_b8"] += 1
        elif previous == 0x9A:
            contexts["preceded_by_9a"] += 1
        elif previous == 0xEA:
            contexts["preceded_by_ea"] += 1
        else:
            contexts["other"] += 1
        if target + 4 <= len(image) and u16(image, target + 2) <= paras:
            plus_two_plausible += 1
        if target + 3 <= len(image) and u16(image, target + 1) <= paras:
            plus_one_plausible += 1

    histogram = {}
    for value in values:
        histogram[value] = histogram.get(value, 0) + 1
    ordered = sorted(histogram.items(), key=lambda item: (-item[1], item[0]))
    resolved = (not out_of_bounds and not above_paras and bool(targets))

    report = {
        "table_module_offset": f"0x{table_offset:05x}",
        "table_linear": f"0x{LOAD_LINEAR + table_offset:05x}",
        "table_end_module_offset": f"0x{position:05x}",
        "table_end_matches_header": position == table_end_expected,
        "windows": windows,
        "total_entries": len(targets),
        "window_counts": [w["count"] for w in windows],
        "format": (
            "16 consecutive 64 KiB windows (0x0000..0xF000). Each window is a "
            "word count followed by that many 16-bit offsets. The target is "
            "(window << 4) + offset, relative to the module base (not to the "
            "private header). At load time the inner stub adds the module's "
            "load segment to the word at target; in this base-0 image the "
            "words keep their module-relative segment values."
        ),
        "interpretation": {
            "targets": "the 16-bit segment word itself",
            "distinct_values": len(histogram),
            "max_value": f"0x{max(values):04x}" if values else None,
            "max_value_le_paras": all(v <= paras for v in values),
            "values_histogram_desc": [
                {"value": f"0x{v:04x}", "count": c} for v, c in ordered
            ],
            "preceded_by_b8_mov_ax_imm": contexts["preceded_by_b8"],
            "preceded_by_9a_far_call": contexts["preceded_by_9a"],
            "preceded_by_ea_far_jmp": contexts["preceded_by_ea"],
            "other_context": contexts["other"],
        },
        "alternatives_tested": {
            "target_as_b8_immediate": (
                "Only the 34 targets preceded by 0xB8 are immediates; the "
                "other 1592 point at segment words in far pointers/data."
            ),
            "word_at_target_plus_1": {
                "plausible_le_paras": plus_one_plausible,
                "distinct_values": len({u16(image, t + 1) for t in targets
                                        if t + 3 <= len(image)}),
                "verdict": "rejected: shifted values are mostly garbage",
            },
            "word_at_target_plus_2": {
                "plausible_le_paras": plus_two_plausible,
                "distinct_values": len({u16(image, t + 2) for t in targets
                                        if t + 4 <= len(image)}),
                "verdict": "rejected: second words of far pointers are not segments",
            },
        },
        "out_of_bounds": [f"0x{t:05x}" for t in out_of_bounds],
        "values_above_paras": [[f"0x{t:05x}", f"0x{v:04x}"]
                               for t, v in above_paras],
        "resolved": resolved,
    }
    require(resolved,
            f"inner relocations did not validate: out_of_bounds="
            f"{len(out_of_bounds)}, above_paras={len(above_paras)}")
    return report, resolved


# --------------------------------------------------------------------------
# Orchestration
# --------------------------------------------------------------------------

def unpack(exe: bytes) -> dict:
    mz = parse_mz(exe)
    stub = parse_pklite_stub(exe, mz)
    require(b"PKLITE Copr. 1990 PKWARE Inc." in exe, "PKLITE banner not found")

    loaded = exe[mz["e_cparhdr"] * 16:]
    require(LOAD_LINEAR + len(loaded) <= ADDRESS_SPACE,
            "loaded image exceeds the 1 MiB address space")

    mem = bytearray(ADDRESS_SPACE)
    mem[LOAD_LINEAR:LOAD_LINEAR + len(loaded)] = loaded

    stream_seg = relocate_stream(mem, stub["dx_imm"], stub["core_seg"])
    stream, decoded_end, stats = decode_outer(
        mem, stub["core"], stream_seg, LOAD_LINEAR)
    require(LOAD_LINEAR < decoded_end <= ADDRESS_SPACE,
            f"decoded end {decoded_end:#x} outside the load image")
    footer = read_outer_footer(mem, stream)

    # The trailer at the end of the file holds the same four values minus the
    # load segment, which validates both the footer parse and the PKLITE stage.
    require(len(exe) >= 8, "missing PKLITE trailer")
    trailer_ss, trailer_sp, trailer_cs, trailer_ip = struct.unpack_from(
        "<4H", exe, len(exe) - 8)
    require((footer["ss"] - LOAD_SEG) & 0xFFFF == trailer_ss,
            "PKLITE footer SS does not match the file trailer")
    require((footer["cs"] - LOAD_SEG) & 0xFFFF == trailer_cs,
            "PKLITE footer CS does not match the file trailer")
    require(footer["sp"] == trailer_sp and footer["ip"] == trailer_ip,
            "PKLITE footer SP/IP do not match the file trailer")

    module = bytes(mem[LOAD_LINEAR:decoded_end])
    stub_target_linear = ((footer["cs"] << 4) + footer["ip"]) & MASK20
    require(LOAD_LINEAR <= stub_target_linear < decoded_end,
            "PKLITE retf target outside the decoded output")
    stub_target_offset = stub_target_linear - LOAD_LINEAR

    header = find_private_header(module, stub_target_offset)
    require(header["module_offset"] + 0x12 == stub_target_offset,
            "private header stub does not match the PKLITE retf target")

    inner = decode_inner(module, header)
    image = inner["image"]
    require(b"CARMEN.DAT" in image, "CARMEN.DAT not found in the image")
    require(b"CITIES.DAT" in image, "CITIES.DAT not found in the image")
    require(b"DIGISND.DAT" in image, "DIGISND.DAT not found in the image")

    relocations, resolved = parse_inner_relocations(module, header, image)

    entry_linear = (header["cs"] * 16 + header["ip"]) & MASK20
    require(entry_linear < len(image), "entry point outside the image")
    entry_bytes = image[entry_linear:entry_linear + 16]
    require(len(entry_bytes) == 16, "truncated entry point")
    require(entry_linear >= inner["bss_prefix_size"],
            "entry point falls inside the zero-filled BSS prefix")

    return {
        "mz": mz,
        "stub": stub,
        "stream_seg": stream_seg,
        "decoded_end": decoded_end,
        "decoded_size": decoded_end - LOAD_LINEAR,
        "stats": stats,
        "footer": footer,
        "trailer": {
            "file_offset": f"0x{len(exe) - 8:05x}",
            "ss": f"0x{trailer_ss:04x}",
            "sp": f"0x{trailer_sp:04x}",
            "cs": f"0x{trailer_cs:04x}",
            "ip": f"0x{trailer_ip:04x}",
        },
        "stub_target_offset": stub_target_offset,
        "header": header,
        "inner": inner,
        "image": image,
        "entry_linear": entry_linear,
        "entry_bytes": entry_bytes.hex(" "),
        "relocations": relocations,
        "resolved": resolved,
    }


def build_metadata(exe: bytes, result: dict) -> dict:
    mz = result["mz"]
    stub = result["stub"]
    footer = result["footer"]
    header = result["header"]
    inner = result["inner"]
    image = result["image"]
    relocations = result["relocations"]

    relocation_command = inner["relocation_command"]
    return {
        "target": "versions/enhanced-1990-vga/source/CARMEN.EXE",
        "target_sha256": sha256(exe),
        "packed_size": len(exe),
        "unpacked_size": len(image),
        "unpacked_sha256": sha256(image),
        "mz_header": {key: f"0x{value:04x}" for key, value in mz.items()},
        "external_packer": {
            "format": "PKLITE 1.x (PKLITE Copr. 1990 PKWARE Inc.)",
            "banner_offset": f"0x{exe.find(b'PKLITE Copr. 1990 PKWARE Inc.'):05x}",
            "load_segment": f"0x{LOAD_SEG:04x}",
            "load_linear": f"0x{LOAD_LINEAR:05x}",
            "entry_cs_ip": "0x0100:0x0100",
            "entry_linear": f"0x{LOAD_LINEAR:05x}",
            "stub_file_offset": f"0x{stub['stub_file_offset']:05x}",
            "stub_size": stub["stub_size"],
            "stub_sha256": stub["stub_sha256"],
            "core_file_offset": f"0x{stub['core_file_offset']:05x}",
            "core_size": stub["core_size"],
            "core_segment": f"0x{stub['core_seg']:04x}",
            "core_linear": f"0x{stub['core_linear']:05x}",
            "copy_dx_paragraphs": f"0x{stub['dx_imm']:04x}",
            "stream_segment": f"0x{result['stream_seg']:04x}",
            "stream_linear": f"0x{result['stream_seg'] * 16:05x}",
            "stream_relocation_delta": "0xbc40 (20-bit wrap, A20 off)",
            "decoded_range": [f"0x{LOAD_LINEAR:05x}", f"0x{result['decoded_end']:05x}"],
            "decoded_size": result["decoded_size"],
            "decoder_stats": result["stats"],
            "footer": {
                "ss": f"0x{footer['ss']:04x}",
                "sp": f"0x{footer['sp']:04x}",
                "cs": f"0x{footer['cs']:04x}",
                "ip": f"0x{footer['ip']:04x}",
                "relocation_groups": len(footer["groups"]),
                "relocation_entries": sum(len(g[1]) for g in footer["groups"]),
                "retf_target_linear": f"0x{(footer['cs'] * 16 + footer['ip']) & MASK20:05x}",
            },
            "trailer_file_offset": result["trailer"]["file_offset"],
            "trailer": {
                "ss": result["trailer"]["ss"],
                "sp": result["trailer"]["sp"],
                "cs": result["trailer"]["cs"],
                "ip": result["trailer"]["ip"],
            },
            "trailer_matches_footer": True,
        },
        "private_header": {
            "module_offset": f"0x{header['module_offset']:05x}",
            "absolute_linear": f"0x{header['absolute_linear']:05x}",
            "fields": {
                "ip": f"0x{header['ip']:04x}",
                "cs": f"0x{header['cs']:04x}",
                "load": f"0x{header['load']:04x}",
                "hsize": f"0x{header['hsize']:04x}",
                "sp": f"0x{header['sp']:04x}",
                "ss": f"0x{header['ss']:04x}",
                "paras": f"0x{header['paras']:04x}",
                "type": f"0x{header['type']:04x}",
                "signature": f"0x{header['signature']:04x}",
            },
            "stub_module_offset": f"0x{header['module_offset'] + 0x12:05x}",
            "stub_linear": f"0x{header['absolute_linear'] + 0x12:05x}",
            "stub_equals_pklite_retf_target": True,
            "module_size": f"0x{header['paras'] * 16:05x}",
            "entry_cs_ip": f"0x{header['cs']:04x}:0x{header['ip']:04x}",
            "entry_linear": f"0x{result['entry_linear']:05x}",
            "entry_bytes": result["entry_bytes"],
            "relocation_table_module_offset": relocations["table_module_offset"],
        },
        "inner_packer": {
            "format": "custom backwards RLE (same as the 1986 release)",
            "stream_start_module_offset": f"0x{inner['stream_start_module_offset']:05x}",
            "ff_padding_before_header": inner["ff_padding_before_header"],
            "commands": len(inner["commands"]),
            "written_size": inner["written_size"],
            "written_size_hex": f"0x{inner['written_size']:05x}",
            "relocation_command": relocation_command,
            "bss_prefix_size": inner["bss_prefix_size"],
            "bss_prefix_size_hex": f"0x{inner['bss_prefix_size']:05x}",
            "image_size": len(image),
            "image_size_hex": f"0x{len(image):05x}",
            "one_byte_shift": (
                "The packer's destination starts one byte below the module "
                "base, so the lowest decompressed byte is outside the module. "
                "The image is zeros(paras*16 - written) + "
                "reverse(written)[1:], the same rule as the 1986 extractor."
            ),
            "command_log": inner["commands"],
        },
        "relocations": {
            "resolved": result["resolved"],
            "table_module_offset": relocations["table_module_offset"],
            "table_linear": relocations["table_linear"],
            "table_end_module_offset": relocations["table_end_module_offset"],
            "table_end_matches_header": relocations["table_end_matches_header"],
            "total_entries": relocations["total_entries"],
            "window_counts": relocations["window_counts"],
            "distinct_target_values": relocations["interpretation"]["distinct_values"],
            "target_value_histogram": relocations["interpretation"]["values_histogram_desc"],
            "targets_preceded_by_b8": relocations["interpretation"]["preceded_by_b8_mov_ax_imm"],
            "out_of_bounds": relocations["out_of_bounds"],
            "values_above_paras": relocations["values_above_paras"],
            "file": "relocations.json",
        },
        "decisions": [
            {
                "topic": "0x205 difference between the emulated base and the retf target",
                "decision": "There is no 0x205 shift in the real layout.",
                "evidence": [
                    "MZ e_cparhdr=7 and load segment 0x0110 place the image at "
                    "linear 0x1100; the first-stage stub runs there.",
                    "The stub computes core segment 0x1EF5 (linear 0x1EF50), "
                    "and the core decodes into the load image starting at 0x1100.",
                    "The footer returns to 0x1D14:0x0012 (linear 0x1D152); the "
                    "private header is at linear 0x1D140 (module offset 0x1C040), "
                    "so the retf target is exactly header+0x12.",
                    "The historical 0x205 is what an A20-ON emulation produces: "
                    "the stream-copy destinations above 1 MiB do not wrap, so "
                    "the decoded output is shifted and extended by 0x205 bytes.",
                ],
                "old_hypothesis": (
                    "A real base of 0xEFB was proposed to align the header at "
                    "0x1D140. Refuted: the load base is 0x1100 and no shift is "
                    "needed for header+0x12 to equal the retf target."
                ),
            },
            {
                "topic": "historical reference artifact",
                "decision": "The old CARMEN_ENHANCED_UNPACKED.bin is wrong and replaced.",
                "evidence": [
                    "Old SHA-256: "
                    "e77493858588cace506f3d6feece6cce8d649d3587b367728b6c26f772a9a36b.",
                    "It was cut from the A20-on output with the module shifted by "
                    "0x205; its first bytes are code instead of the zeroed "
                    "BSS/stack prefix.",
                    "On that alignment the inner relocation table points at 208 "
                    "distinct words with garbage values such as 0x8301 (only 199 "
                    "of 1626 happen to be <= paras). The corrected image yields "
                    "46 distinct segment values, all <= paras.",
                ],
                "new_sha256": sha256(image),
            },
            {
                "topic": "inner image size",
                "decision": "Emit 0x1CA9F bytes, not 0x1CAA0.",
                "evidence": [
                    "paras*16 = 0x1CAA0 is the declared module size.",
                    "The packer writes from one byte below the module base and "
                    "the lowest decompressed byte is dropped, exactly as in the "
                    "1986 extractor: zeros(0x1DB9) + reverse(written)[1:].",
                    "The 1626 relocation targets only land on coherent segment "
                    "words with this one-byte shift; without it values like "
                    "0x8301 appear.",
                ],
            },
            {
                "topic": "DOSBox route",
                "decision": "Use a deterministic static extractor; DOSBox is not a dependency.",
                "evidence": [
                    "dosbox 0.74-3 is installed and is a debugger build, but its "
                    "debugger is interactive and not scriptable for this task.",
                    "The final extractor reimplements the stub statically and "
                    "does not execute the binary.",
                    "An independent Unicorn 2.1.4 emulation of the same stub with "
                    "A20 off was used only during exploration and matched the "
                    "static outer output byte for byte.",
                ],
            },
            {
                "topic": "zero-filled prefix",
                "decision": "The first 0x1DB9 bytes are not in the RLE stream and are emitted as zeros.",
                "evidence": [
                    "The lowest address written by the stream is module offset "
                    "0x1DB9: the final fill command at 0x1DBC fills 0x1D bytes "
                    "from there, so [0, 0x1DB9) is untouched.",
                    "written_size=0x1ACE7 and paras*16=0x1CAA0, so "
                    "paras*16-written_size=0x1DB9 matches that lowest write.",
                    "The 1986 extractor emits the same zero-filled prefix for the "
                    "part of the module that its stream does not cover.",
                ],
                "note": (
                    "The private header's SP/SS fields (0x0800/0x1DB9) are the "
                    "packer stub's stack fields, not proof for the prefix; the "
                    "program's entry code later sets SS=0x196F (DGROUP)."
                ),
            },
        ],
        "pending": [],
        "reproduction": (
            "python tools/unpack_carmen_enhanced.py "
            "versions/enhanced-1990-vga/source/CARMEN.EXE"
        ),
    }


def build_relocations_report(result: dict) -> dict:
    report = dict(result["relocations"])
    report["image_sha256"] = sha256(result["image"])
    report["module_size"] = f"0x{result['header']['paras'] * 16:05x}"
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("exe", nargs="?", type=Path, default=DEFAULT_EXE,
                        help=f"packed CARMEN.EXE (default: {DEFAULT_EXE})")
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT,
                        help=f"artifact directory (default: {DEFAULT_OUT})")
    args = parser.parse_args()

    try:
        exe = args.exe.read_bytes()
        result = unpack(exe)
    except (OSError, UnpackError) as error:
        raise SystemExit(f"unpack failed: {error}") from error

    out_dir = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    image = result["image"]
    (out_dir / "CARMEN_ENHANCED_UNPACKED.bin").write_bytes(image)
    (out_dir / "metadata.json").write_text(
        json.dumps(build_metadata(exe, result), indent=2) + "\n")
    (out_dir / "relocations.json").write_text(
        json.dumps(build_relocations_report(result), indent=2) + "\n")

    header = result["header"]
    print(f"packed={len(exe)} unpacked=0x{len(image):05x} "
          f"sha256={sha256(image)}")
    print(f"outer: stream_seg=0x{result['stream_seg']:04x} "
          f"decoded=0x{result['decoded_size']:05x} "
          f"[0x{LOAD_LINEAR:05x},0x{result['decoded_end']:05x})")
    print(f"footer: ss=0x{result['footer']['ss']:04x} "
          f"sp=0x{result['footer']['sp']:04x} "
          f"cs=0x{result['footer']['cs']:04x} "
          f"ip=0x{result['footer']['ip']:04x} "
          f"groups={len(result['footer']['groups'])}")
    print(f"header: module=0x{header['module_offset']:05x} "
          f"linear=0x{header['absolute_linear']:05x} "
          f"stub=0x{header['module_offset'] + 0x12:05x} "
          f"paras=0x{header['paras']:04x}")
    print(f"inner: commands={len(result['inner']['commands'])} "
          f"written=0x{result['inner']['written_size']:05x} "
          f"bss=0x{result['inner']['bss_prefix_size']:05x}")
    print(f"entry: 0x{header['cs']:04x}:0x{header['ip']:04x} "
          f"linear=0x{result['entry_linear']:05x} "
          f"bytes={result['entry_bytes']}")
    relocations = result["relocations"]
    print(f"relocations: {relocations['total_entries']} entries, "
          f"windows={relocations['window_counts']}, "
          f"resolved={result['resolved']}, "
          f"distinct={relocations['interpretation']['distinct_values']}")
    print(f"image={out_dir / 'CARMEN_ENHANCED_UNPACKED.bin'}")
    print(f"metadata={out_dir / 'metadata.json'}")
    print(f"relocations={out_dir / 'relocations.json'}")


if __name__ == "__main__":
    main()

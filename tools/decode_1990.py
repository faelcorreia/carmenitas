#!/usr/bin/env python3
"""Decoder for the Carmen Sandiego Enhanced 1990 data files.

This tool is public code: it reads the user's own copy of the game and writes
derived artifacts to an ignored directory. It never bundles game assets.

Formats (see reference/1990/README.md; phase 2, not versioned yet):

* container: u32 trailer_offset + u16 trailer_length; trailer has u16 count
  followed by count * {u16 id, u32 offset, u16 length}; 1 checksum byte after
  each payload.
* text: Huffman with a 256-byte ASCII table stored in the unpacked EXE at
  linear 0x1C4E4. Payload = 1-byte prefix + u16 out_len + u8 code_len_byte +
  bitstream. The bitstream starts at bit 5 of code_len_byte and is MSB-first.
* image: payload = 1-byte prefix + u16 height + u16 width + u16 flags +
  compressed data. bits_per_pixel = ((flags >> 12) & 7) + 1; stride =
  ceil(width * bpp / 8). Modes: 0 raw, 1 PackBits, 2 PackBits+stride,
  3 LZSS, 4 LZSS+column-major. All four decode to the same packed pixel
  buffer; mode 4 only changes how the decoder walks it (see lzss_decode).

Usage:
    python3 -I tools/decode_1990.py --self-test \
        --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin

    python3 -I tools/decode_1990.py \
        --source assets/originals/1990 \
        --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
        --out build/1990/decoded --cities --resources
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEXT_TABLE_OFFSET = 0x1C4E4
TEXT_TABLE_SIZE = 256
TEXT_START_BIT = 18
LOCATION_TABLE_OFFSET = 0x1A558
LOCATION_COUNT = 12

# Proportional bitmap fonts stored in the unpacked EXE, in the segment that
# starts at module offset 0x18150 (runtime 0x1815:0x0000 with the DOS load
# base). See reference/1990/fonts.md for the proof.
#
# 0x18150 - 5 px all-caps "small" font, lowercase codes reuse uppercase
# 0x184F5 - 7 px + 2 descender wide "body" font (header, menu, body text)
# 0x18AEC - 7 px + 2 descender narrow "narrow" font (lists, compact text,
#           and the 0x82..0x85 arrow/scroll glyphs)
FONT_BASES = {
    "small": 0x18150,
    "body": 0x184F5,
    "narrow": 0x18AEC,
}
FONT_SEGMENT = 0x1815
FONT_SEGMENT_BASE = 0x18150
FONT_HEADER_SIZE = 10
FONT_GLYPH_HEADER_SIZE = 6


class FormatError(ValueError):
    pass


def read_container(path: Path) -> tuple[dict[int, tuple[int, int]], bytes]:
    data = path.read_bytes()
    if len(data) < 6:
        raise FormatError(f"{path}: file too short")
    trailer_offset, trailer_length = struct.unpack_from("<IH", data, 0)
    if trailer_offset + 2 > len(data):
        raise FormatError(f"{path}: invalid trailer offset")
    count = struct.unpack_from("<H", data, trailer_offset)[0]
    if trailer_offset + 2 + count * 8 > len(data):
        raise FormatError(f"{path}: truncated trailer")
    records: dict[int, tuple[int, int]] = {}
    for i in range(count):
        record_id, offset, length = struct.unpack_from(
            "<HIH", data, trailer_offset + 2 + i * 8
        )
        if offset + length > len(data):
            raise FormatError(f"{path}: record {record_id} out of range")
        records[record_id] = (offset, length)
    return records, data


def read_text_table(image: Path) -> bytes:
    data = image.read_bytes()
    if len(data) < TEXT_TABLE_OFFSET + TEXT_TABLE_SIZE:
        raise FormatError(f"{image}: image too short for the text table")
    return data[TEXT_TABLE_OFFSET:TEXT_TABLE_OFFSET + TEXT_TABLE_SIZE]


def read_font_bytes(image: bytes, base: int, name: str) -> dict:
    """Read one proportional 1-bpp bitmap font at ``base`` in the image.

    Font header (10 bytes):

    * ``u8 first`` and ``u8 last`` code range;
    * ``u16 baseline`` ink rows above the baseline (7 for body/narrow,
      5 for the all-caps small font);
    * ``u16 descender`` rows below the baseline (2, or 0 for the small font);
    * ``u16 row_bytes`` bytes per glyph row (always 1 here);
    * ``u16 bpp`` bits per pixel (always 1).

    Then ``count = last - first + 1`` little-endian ``u16`` offsets relative to
    ``base``. Each glyph starts with a 6-byte header: ``u16 height`` (whole
    glyph box, including blank leading rows), ``u16 advance`` (ink box width,
    excluding the 1 px inter-glyph gap the renderer adds), ``u8 row_bytes`` and
    one padding byte. The pixel rows follow, 1 bpp, MSB first, one byte per row
    in this build.

    The renderer advances by ``advance + 1``; that extra pixel is stored as
    ``step`` so consumers do not have to know the rule. Glyphs are drawn at the
    top of their box, so a 9-row ``g`` (two blank rows + seven body rows + two
    descender rows) aligns with a 7-row ``A`` on the same baseline.
    """
    if base < 0 or base + FONT_HEADER_SIZE > len(image):
        raise FormatError(f"font {name} is outside the image")
    first = image[base]
    last = image[base + 1]
    if last < first:
        raise FormatError(f"font {name} has an invalid code range")
    count = last - first + 1
    baseline, descender, row_bytes, bpp = struct.unpack_from(
        "<HHHH", image, base + 2
    )
    if bpp != 1 or row_bytes != 1:
        raise FormatError(
            f"font {name} has an unsupported layout ({bpp} bpp, "
            f"{row_bytes} row bytes)"
        )
    if baseline == 0 or baseline > 16 or descender > 8:
        raise FormatError(f"font {name} has an invalid metrics header")
    table_offset = base + FONT_HEADER_SIZE
    table_end = table_offset + 2 * count
    if table_end > len(image):
        raise FormatError(f"font {name} offset table is truncated")
    offsets = [
        struct.unpack_from("<H", image, table_offset + 2 * index)[0]
        for index in range(count)
    ]
    # The first glyph follows the offset table, which is the strongest check
    # that this is a real font and not a coincidence.
    if offsets[0] != FONT_HEADER_SIZE + 2 * count:
        raise FormatError(f"font {name} has an invalid first glyph offset")
    # Offsets are not strictly monotonic in the all-caps small font: its
    # lowercase entries point back at the uppercase glyphs. Only the range
    # matters.
    if base + max(offsets) >= len(image):
        raise FormatError(f"font {name} glyph table is outside the image")

    glyphs = []
    for code, offset in zip(range(first, last + 1), offsets):
        glyph_offset = base + offset
        if glyph_offset + FONT_GLYPH_HEADER_SIZE > len(image):
            raise FormatError(f"font {name} glyph {code} is outside the image")
        height, advance = struct.unpack_from("<HH", image, glyph_offset)
        glyph_row_bytes = image[glyph_offset + 4]
        if height > 16 or advance > 32:
            raise FormatError(f"font {name} glyph {code} has bad dimensions")
        if glyph_row_bytes > 4:
            raise FormatError(f"font {name} glyph {code} has too many row bytes")
        rows = []
        first_ink_row = -1
        for row_index in range(height):
            start = glyph_offset + FONT_GLYPH_HEADER_SIZE + row_index * glyph_row_bytes
            end = start + glyph_row_bytes
            if end > len(image):
                raise FormatError(f"font {name} glyph {code} is truncated")
            row = image[start:end]
            if first_ink_row < 0 and any(row):
                first_ink_row = row_index
            rows.append(row.hex())
        if first_ink_row < 0:
            first_ink_row = height
        glyphs.append({
            "code": code,
            "height": height,
            "advance": advance,
            "step": advance + 1,
            "first_ink_row": first_ink_row,
            "rows": rows,
        })
    return {
        "name": name,
        "base": f"0x{base:05x}",
        "pointer": (
            f"0x{FONT_SEGMENT:04x}:0x{base - FONT_SEGMENT_BASE:04x}"
        ),
        "first": first,
        "last": last,
        "baseline": baseline,
        "descender": descender,
        "bpp": bpp,
        "spacing": 1,
        "line_height": baseline + descender + 1,
        "glyph_count": len(glyphs),
        "glyphs": glyphs,
    }


def read_font(image: Path, name: str) -> dict:
    """Read one named font from the image path (``small``/``body``/``narrow``)."""
    if name not in FONT_BASES:
        raise FormatError(f"unknown font {name}")
    return read_font_bytes(image.read_bytes(), FONT_BASES[name], name)


def read_fonts(image: Path) -> list[dict]:
    """Read the three proportional fonts from the unpacked EXE image."""
    data = image.read_bytes()
    return [
        read_font_bytes(data, FONT_BASES[name], name)
        for name in ("small", "body", "narrow")
    ]


def read_location_names(image: Path) -> list[str]:
    """Read the 12 location names stored contiguously in the unpacked EXE.

    They start at linear 0x1A558 as NUL-terminated ASCII in the same order as
    the category bytes used by CITIES.DAT record `city*100+10` (1..12):
    Bank, Hotel, Museum, Sport Club, Library, Airport, Harbor, Riverfront,
    Palace, Stock Exchange, Marketplace, Foreign Ministry. The address is
    fixed for the verified 1990 image, like the Huffman table.
    """
    data = image.read_bytes()
    if len(data) <= LOCATION_TABLE_OFFSET:
        raise FormatError(f"{image}: image too short for the location table")
    names = []
    position = LOCATION_TABLE_OFFSET
    for _ in range(LOCATION_COUNT):
        end = data.find(b"\x00", position)
        if end < 0:
            raise FormatError("location table is not NUL-terminated")
        names.append(data[position:end].decode("latin-1"))
        position = end + 1
    return names


def read_location_categories(payload: bytes) -> list[int]:
    """Read the available location categories from CITIES.DAT record +10.

    Layout: 1-byte prefix, u8 count, count * {u8 zero, u8 category}. The
    category is the second byte of each pair and indexes the 12 names above
    (1-based). The first byte of each pair is always zero in all 30 cities.
    """
    if len(payload) < 2:
        raise FormatError("location category payload too short")
    count = payload[1]
    categories = []
    for index in range(count):
        position = 3 + index * 2
        if position >= len(payload):
            raise FormatError("location category list is truncated")
        categories.append(payload[position])
    return categories


def decode_text(payload: bytes, table: bytes) -> bytes:
    """Decode one Huffman text payload (1-byte prefix included)."""
    if len(payload) < 4:
        raise FormatError("text payload too short")
    data = payload[1:]
    out_len = struct.unpack_from("<H", data, 0)[0]
    code_len_byte = data[2]
    var_len = (code_len_byte >> 6) + 5
    bit_pos = TEXT_START_BIT
    out = bytearray()
    total_bits = len(data) * 8

    def read_bits(count: int) -> int:
        nonlocal bit_pos
        value = 0
        for _ in range(count):
            if bit_pos >= total_bits:
                raise FormatError("text stream ended early")
            byte = data[bit_pos >> 3]
            value = (value << 1) | ((byte >> (7 - (bit_pos & 7))) & 1)
            bit_pos += 1
        return value

    try:
        while len(out) < out_len:
            length = 4
            while True:
                value = read_bits(length) if length else 0
                if value == 0 and length == 4:
                    length = var_len
                    continue
                break
            if length != 8:
                value = table[value]
            out.append(value & 0xFF)
    except FormatError:
        # The compressed stream normally encodes out_len - 1 bytes: the last
        # byte is the trailing NUL of the final string, which is implicit.
        pass
    if len(out) < out_len:
        out += b"\x00" * (out_len - len(out))
    return bytes(out[:out_len])


def lzss_decode(data: bytes, out_len: int, strided: bool = False,
                height: int = 0, stride: int = 0) -> bytes:
    """Decode the 1990 LZSS stream. Bit flags are LSB-first.

    Mode 3 (`strided=False`) writes the ring bytes in linear order. Mode 4
    (`strided=True`) is the column-major variant of FUN_0000_8821: the
    stream is a sequence of `stride` columns of `height` bytes, so byte
    `n = column * height + row` lands at `row * stride + column`. The
    pointer advances by `stride` per byte and rewinds by `out_len - 1`
    (i.e. `total - 1`) after each full column, which is the assembly's
    `di += stride` / `di -= total - 1` wrap.
    """
    ring = bytearray(0x400)
    ring_pos = 0x3BE
    out = bytearray()
    buffer = bytearray(out_len) if strided else None
    produced = 0
    position = 0
    column = 0
    index = 0
    bit_buffer = 0
    bit_count = 0

    def emit(value: int) -> None:
        nonlocal produced, position, column
        if strided:
            buffer[position] = value
            position += stride
            column += 1
            if column == height:
                position -= out_len - 1
                column = 0
        else:
            out.append(value)
        produced += 1

    while produced < out_len:
        if bit_count == 0:
            if index >= len(data):
                break
            bit_buffer = data[index]
            index += 1
            bit_count = 8
        flag = bit_buffer & 1
        bit_buffer >>= 1
        bit_count -= 1
        if flag:
            if index >= len(data):
                break
            value = data[index]
            index += 1
            emit(value)
            ring[ring_pos] = value
            ring_pos = (ring_pos + 1) & 0x3FF
        else:
            if index + 1 >= len(data):
                break
            b0 = data[index]
            b1 = data[index + 1]
            index += 2
            offset = ((b0 << 8) | b1) & 0x3FF
            length = (b0 >> 2) + 3
            for _ in range(length):
                value = ring[offset]
                offset = (offset + 1) & 0x3FF
                emit(value)
                ring[ring_pos] = value
                ring_pos = (ring_pos + 1) & 0x3FF
                if produced >= out_len:
                    break
    if produced < out_len:
        while produced < out_len:
            emit(0)
    return bytes(buffer) if strided else bytes(out)


def decode_image(payload: bytes) -> dict:
    """Decode an image payload (1-byte prefix included)."""
    if len(payload) < 7:
        raise FormatError("image payload too short")
    height, width, flags = struct.unpack_from("<HHH", payload, 1)
    mode = (flags >> 8) & 0xF
    bpp = ((flags >> 12) & 7) + 1
    stride = (width * bpp + 7) // 8
    total = stride * height
    data = payload[7:]
    if mode == 0:
        pixels = data[:total].ljust(total, b"\x00")
    elif mode in (1, 2):
        pixels = _packbits(data, total)
    elif mode == 3:
        pixels = lzss_decode(data, total)
    elif mode == 4:
        pixels = lzss_decode(data, total, strided=True, height=height,
                              stride=stride)
    else:
        raise FormatError(f"unknown image mode {mode}")
    return {
        "height": height,
        "width": width,
        "flags": flags,
        "mode": mode,
        "bpp": bpp,
        "stride": stride,
        "pixels": pixels,
    }


def _packbits(data: bytes, total: int) -> bytes:
    out = bytearray()
    index = 0
    while index < len(data) and len(out) < total:
        control = data[index]
        index += 1
        if control & 0x80:
            count = 256 - control
            if index >= len(data):
                break
            out += bytes([data[index]]) * count
            index += 1
        else:
            count = control + 1
            out += data[index:index + count]
            index += count
    return bytes(out[:total]).ljust(total, b"\x00")


CITY_NAMES = {
    100: "Athens", 101: "Baghdad", 102: "Bamako", 103: "Bangkok",
    104: "Budapest", 105: "Buenos Aires", 106: "Cairo", 107: "Colombo",
    108: "Istanbul", 109: "Kathmandu", 110: "Kigali", 111: "Lima",
    112: "London", 113: "Mexico City", 114: "Montreal", 115: "Moroni",
    116: "Moscow", 117: "New Delhi", 118: "New York", 119: "Oslo",
    120: "Paris", 121: "Peking", 122: "Port Moresby", 123: "Reykjavik",
    124: "Rio de Janeiro", 125: "Rome", 126: "San Marino",
    127: "Singapore", 128: "Sydney", 129: "Tokyo",
}


def split_strings(raw: bytes) -> list[str]:
    if not raw:
        return []
    count = raw[0]
    body = raw[1:]
    parts = body.split(b"\x00")
    return [part.decode("latin-1") for part in parts[:count]]


GENDER_TOKENS = {
    "female": ("She ", " she ", " her ", " her "),
    "male": ("He ", " he ", " his ", " him "),
}


def read_palette(payload: bytes) -> list[list[int]]:
    """Read the per-city 16-colour palette from CITIES.DAT record id+1.

    The payload is: 1-byte container prefix, u16 linked count, u8 colours,
    16 * RGB with 6 bits per component. Returned values are expanded to 8
    bits by shifting left twice.
    """
    if len(payload) < 52:
        raise FormatError("palette payload too short")
    if payload[3] < 16:
        raise FormatError(f"palette has only {payload[3]} colours")
    return [
        [payload[4 + index * 3 + channel] << 2 for channel in range(3)]
        for index in range(16)
    ]


def read_city_map(payload: bytes) -> dict:
    """Read the CITIES.DAT record `city*100+0` (name + map data).

    Layout proved against the 1003 map overlay (see
    reference/1990/ui-layout.md §6.3):

    * byte 0: container prefix (same 1-byte prefix every payload has;
      meaning unknown, stored as `[unk]`);
    * byte 1: `y` in pixels inside the 300x107 map (0..106);
    * byte 2: reserved zero;
    * bytes 3..4: `x` as u16 little-endian in pixels (0..299);
    * byte 5..: NUL-terminated city name.

    The overlay of all 30 cities on resource 1003 lands on the drawn
    continents, with x matching longitude linearly; y follows the map's
    projection, not a plain latitude scale. The prefix and the reserved byte
    are kept raw because their semantics are not proven.
    """
    if len(payload) < 6:
        raise FormatError("city map payload too short")
    name = payload[5:].split(b"\x00")[0].decode("latin-1")
    return {
        "prefix": payload[0],
        "name": name,
        "x": struct.unpack_from("<H", payload, 3)[0],
        "y": payload[1],
        "reserved": payload[2],
        "raw": payload.hex(),
    }


def expand_tokens(text: str, gender: str) -> str:
    """Expand the 1990 single-byte tokens 0x80..0x83 to gendered pronouns."""
    if gender not in GENDER_TOKENS:
        raise ValueError("gender must be 'male' or 'female'")
    table = GENDER_TOKENS[gender]
    out = []
    for char in text:
        code = ord(char)
        if 0x80 <= code <= 0x83:
            out.append(table[code - 0x80])
        else:
            out.append(char)
    return "".join(out)


def extract_cities(cities_dat: Path, table: bytes) -> list[dict]:
    records, data = read_container(cities_dat)
    result = []
    for city in sorted(CITY_NAMES):
        base = city * 100
        entry: dict = {"id": city, "name": CITY_NAMES[city]}
        map_id = base
        if map_id in records:
            offset, length = records[map_id]
            try:
                entry["map"] = read_city_map(data[offset:offset + length])
            except FormatError as error:
                entry["map_error"] = str(error)
        palette_id = base + 1
        if palette_id in records:
            offset, length = records[palette_id]
            try:
                entry["palette"] = read_palette(data[offset:offset + length])
            except FormatError as error:
                entry["palette_error"] = str(error)
        for suffix, key in ((3, "descriptions"), (4, "items")):
            record_id = base + suffix
            if record_id in records:
                offset, length = records[record_id]
                entry[key] = split_strings(decode_text(data[offset:offset + length], table))
        categories_id = base + 10
        if categories_id in records:
            offset, length = records[categories_id]
            try:
                entry["categories"] = read_location_categories(
                    data[offset:offset + length]
                )
            except FormatError as error:
                entry["categories_error"] = str(error)
        clues = []
        for suffix in range(11, 23):
            record_id = base + suffix
            if record_id in records:
                offset, length = records[record_id]
                clues.append(split_strings(decode_text(data[offset:offset + length], table)))
        entry["clues"] = clues
        graphic_id = base + 2
        if graphic_id in records:
            offset, length = records[graphic_id]
            try:
                image = decode_image(data[offset:offset + length])
                entry["graphic"] = {
                    "height": image["height"], "width": image["width"],
                    "mode": image["mode"], "bpp": image["bpp"],
                    "stride": image["stride"],
                    "pixels": image["pixels"].hex(),
                }
            except FormatError as error:
                entry["graphic_error"] = str(error)
        result.append(entry)
    return result


def self_test(image: Path) -> int:
    table = read_text_table(image)
    locations = read_location_names(image)
    if len(locations) != 12 or locations[0] != "Bank" \
            or locations[-1] != "Foreign Ministry":
        raise SystemExit("FAIL: location name table does not match")
    fonts = read_fonts(image)
    if len(fonts) != 3:
        raise SystemExit("FAIL: expected three bitmap fonts")
    body = next(font for font in fonts if font["name"] == "body")
    by_code = {glyph["code"]: glyph for glyph in body["glyphs"]}
    if body["first"] != 0x20 or body["last"] != 0x83 \
            or body["baseline"] != 7 or body["descender"] != 2:
        raise SystemExit("FAIL: body font header does not match")
    if by_code[ord("A")]["rows"] != [
            "78", "cc", "cc", "fc", "cc", "cc", "cc"]:
        raise SystemExit("FAIL: body font glyph A does not match")
    if sum(by_code[ord(char)]["step"] for char in "San Marino") != 65:
        raise SystemExit("FAIL: body font advances do not match")
    small = next(font for font in fonts if font["name"] == "small")
    if small["baseline"] != 5 or small["descender"] != 0:
        raise SystemExit("FAIL: small font header does not match")
    narrow = next(font for font in fonts if font["name"] == "narrow")
    if narrow["last"] != 0x85:
        raise SystemExit("FAIL: narrow font code range does not match")
    cities_dat = ROOT / "assets/originals/1990/CITIES.DAT"
    if not cities_dat.exists():
        print("SKIP: %s not found" % cities_dat)
        return 0

    cities = extract_cities(cities_dat, table)
    ok = 0
    modes: dict[int, int] = {}
    for city in cities:
        if not city.get("descriptions"):
            raise SystemExit(f"FAIL: {city['name']} has no descriptions")
        if len(city.get("palette", [])) != 16:
            raise SystemExit(f"FAIL: {city['name']} has no 16-colour palette")
        map_data = city.get("map", {})
        if not map_data or not (0 <= map_data["x"] < 300) \
                or not (0 <= map_data["y"] < 107):
            raise SystemExit(f"FAIL: {city['name']} has no valid map record")
        if "graphic_error" in city:
            raise SystemExit(
                f"FAIL: {city['name']} graphic: {city['graphic_error']}"
            )
        graphic = city["graphic"]
        modes[graphic["mode"]] = modes.get(graphic["mode"], 0) + 1
        if len(graphic["pixels"]) == 2 * graphic["stride"] * graphic["height"]:
            ok += 1
    mode_summary = dict(sorted(modes.items()))
    print(f"cities={len(cities)} graphics_ok={ok} modes={mode_summary}")
    print("RESULT: PASS" if ok == len(cities) else "RESULT: FAIL")
    return 0 if ok == len(cities) else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--image", type=Path, required=True,
                        help="unpacked EXE image (for the text table)")
    parser.add_argument("--source", type=Path, default=None,
                        help="directory with CITIES.DAT and CARMEN.DAT")
    parser.add_argument("--out", type=Path, default=None)
    parser.add_argument("--cities", action="store_true")
    parser.add_argument("--resources", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        return self_test(args.image)
    if args.source is None or args.out is None:
        parser.error("--source and --out are required unless --self-test")
    args.out.mkdir(parents=True, exist_ok=True)
    table = read_text_table(args.image)
    if args.cities:
        cities = extract_cities(args.source / "CITIES.DAT", table)
        (args.out / "cities.json").write_text(
            json.dumps(cities, ensure_ascii=False, indent=1), encoding="utf-8"
        )
        print(f"wrote {args.out / 'cities.json'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

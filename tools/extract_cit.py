#!/usr/bin/env python3
"""Extract the 30 DOS *.CIT city resource files to readable JSON.

Format recovered from the 1986 Broderbund release (assets/originals/1986/*.CIT).

File layout
-----------
    u32 trailer_offset
    u16 trailer_length
    <record area, starting at offset 6>
    <trailer directory at trailer_offset>

The trailer is:

    u16 reserved (0)
    u16 record_count
    record_count * { u16 record_id; u32 payload_offset; u16 payload_length }

The directory is indexed by `record_id`.  A record's payload is followed by a
one-byte additive checksum: the low 8 bits of the sum of every payload byte.
This was confirmed against the loader at 0x1384f in the unpacked image, which
looks up an id in this table, seeks to the 32-bit offset, reads the payload and
compares the next byte with the additive checksum.

Record ids
----------
    1    city metadata:  u16 map_a, u16 map_b, NUL-terminated city name
    2    graphics:       u16 field1, u16 field2, u16 field3, compressed data
    3    descriptions:   NUL-separated long city descriptions
    4    items:          NUL-separated souvenir/item names
    100  category list:  u16 count followed by `count` category ids
    101+ clue templates: category = record_id - 100; NUL-separated strings

The city name also lives in record 1; the two u16 fields are map coordinates
(map_a grows southwards, map_b grows eastwards from roughly the dateline).

This script only reads the data.  It never executes the original program.
Output is internal research material; do not redistribute the extracted text
or graphics as a substitute for the original game data.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SRC = ROOT / "assets" / "originals" / "1986"
DEFAULT_OUT = ROOT / "assets" / "extracted" / "1986" / "cit"

TRAILER_HEADER = struct.Struct("<HH")
TRAILER_ENTRY = struct.Struct("<HIH")
RECORD_PREFIX = struct.Struct("<H")
CITY_PREFIX = struct.Struct("<HH")


def latin1(raw: bytes) -> str:
    return raw.decode("latin-1")


def split_nul_strings(raw: bytes) -> list[str]:
    """Split a NUL-separated string block, dropping the trailing empty part."""
    parts = raw.split(b"\0")
    if parts and parts[-1] == b"":
        parts.pop()
    return [latin1(p) for p in parts]


def parse_file(path: Path) -> dict:
    data = path.read_bytes()
    if len(data) < 10:
        raise ValueError(f"{path.name}: file too short")

    trailer_offset, trailer_length = struct.unpack_from("<IH", data, 0)
    trailer_end = trailer_offset + trailer_length
    if trailer_offset > len(data) or trailer_end > len(data):
        raise ValueError(f"{path.name}: trailer outside file")

    reserved, record_count = TRAILER_HEADER.unpack_from(data, trailer_offset)
    expected_length = TRAILER_HEADER.size + record_count * TRAILER_ENTRY.size
    if expected_length != trailer_length:
        raise ValueError(
            f"{path.name}: trailer length {trailer_length} does not match "
            f"header {expected_length} for {record_count} records")
    if reserved != 0:
        raise ValueError(f"{path.name}: unexpected trailer reserved word "
                         f"{reserved:#06x}")

    entries: list[dict] = []
    pos = trailer_offset + TRAILER_HEADER.size
    for _ in range(record_count):
        record_id, offset, length = TRAILER_ENTRY.unpack_from(data, pos)
        entries.append({"record_id": record_id, "offset": offset,
                        "length": length})
        pos += TRAILER_ENTRY.size

    if not entries:
        raise ValueError(f"{path.name}: empty trailer")
    if len({e["record_id"] for e in entries}) != len(entries):
        raise ValueError(f"{path.name}: duplicate record ids")
    if len({e["offset"] for e in entries}) != len(entries):
        raise ValueError(f"{path.name}: duplicate record offsets")

    records: list[dict] = []
    for entry in entries:
        start = entry["offset"]
        length = entry["length"]
        end = start + length + 1  # payload plus checksum byte
        if start < 6 or end > trailer_offset:
            raise ValueError(
                f"{path.name}: record {entry['record_id']} outside record area")
        payload = data[start:start + length]
        checksum = data[start + length]
        actual_checksum = sum(payload) & 0xFF
        if checksum != actual_checksum:
            raise ValueError(
                f"{path.name}: record {entry['record_id']} checksum "
                f"{checksum:#04x} != {actual_checksum:#04x}")
        declared_count = RECORD_PREFIX.unpack_from(payload, 0)[0]
        rec = {
            "record_id": entry["record_id"],
            "offset": start,
            "end": end,
            "payload_length": length,
            "checksum": checksum,
            "declared_count": declared_count,
        }
        rec.update(parse_payload(path, entry["record_id"], payload,
                                 declared_count))
        records.append(rec)

    # Records are contiguous and in directory order in every known file.
    ordered = sorted(records, key=lambda r: r["offset"])
    for a, b in zip(ordered, ordered[1:]):
        if a["end"] != b["offset"]:
            raise ValueError(
                f"{path.name}: gap/overlap between records "
                f"{a['record_id']} and {b['record_id']}")

    city_rec = next((r for r in records if r["record_id"] == 1), None)
    if city_rec is None:
        raise ValueError(f"{path.name}: missing city metadata record")

    graphics_rec = next((r for r in records if r["record_id"] == 2), None)
    if graphics_rec is None:
        raise ValueError(f"{path.name}: missing graphics record")

    return {
        "source_file": path.name,
        "file_size": len(data),
        "encoding": "latin-1",
        "header": {
            "trailer_offset": trailer_offset,
            "trailer_length": trailer_length,
            "trailer_reserved": reserved,
            "trailer_record_count": record_count,
        },
        "city": city_rec["city"],
        "records": records,
        # Convenience views for consumers that do not want to scan records.
        "descriptions": next(r["descriptions"] for r in records
                             if r["record_id"] == 3),
        "items": next(r["items"] for r in records if r["record_id"] == 4),
        "available_clue_categories": next(
            r["category_ids"] for r in records if r["record_id"] == 100),
        "clues": {
            str(r["category"]): r["templates"]
            for r in records if r["kind"] == "clue_templates"
        },
        "graphics": graphics_rec["graphics"],
    }


def parse_payload(path: Path, record_id: int, payload: bytes,
                  declared_count: int) -> dict:
    body = payload[2:]
    if record_id == 1:
        map_a, map_b = CITY_PREFIX.unpack_from(payload, 0)
        nul = payload.index(0, CITY_PREFIX.size)
        name = latin1(payload[CITY_PREFIX.size:nul])
        leftover = payload[nul + 1:]
        if leftover:
            raise ValueError(f"{path.name}: city metadata leftover {leftover!r}")
        return {"kind": "city_metadata",
                "city": {"name": name,
                         "map_a": map_a, "map_b": map_b}}

    if record_id == 2:
        if len(payload) < 6:
            raise ValueError(f"{path.name}: graphics payload too short")
        f1, f2, f3 = struct.unpack_from("<HHH", payload, 0)
        compressed = payload[6:]
        return {
            "kind": "graphics",
            "graphics": {
                "field1": f1,
                "field2": f2,
                "field3": f3,
                "compressed_offset_in_file": None,  # filled by main()
                "compressed_length": len(compressed),
                "compressed_sha256": hashlib.sha256(compressed).hexdigest(),
                "raw_payload_sha256": hashlib.sha256(payload).hexdigest(),
                "raw_payload_base64": base64.b64encode(payload).decode("ascii"),
            },
        }

    if record_id == 3:
        strings = split_nul_strings(body)
        return {"kind": "descriptions", "descriptions": strings,
                "actual_count": len(strings)}

    if record_id == 4:
        strings = split_nul_strings(body)
        return {"kind": "items", "items": strings,
                "actual_count": len(strings)}

    if record_id == 100:
        if len(body) != declared_count * 2:
            raise ValueError(
                f"{path.name}: category list has {len(body)} bytes, "
                f"declared {declared_count} u16 values")
        ids = list(struct.unpack_from(f"<{declared_count}H", body))
        return {"kind": "clue_categories", "category_ids": ids}

    if 101 <= record_id <= 112:
        strings = split_nul_strings(body)
        return {"kind": "clue_templates", "category": record_id - 100,
                "templates": strings, "actual_count": len(strings)}

    return {
        "kind": "unknown",
        "raw_body_hex": body.hex(),
        "raw_body_base64": base64.b64encode(body).decode("ascii"),
    }


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--src", type=Path, default=DEFAULT_SRC)
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = ap.parse_args()

    src: Path = args.src
    out: Path = args.out
    cities_dir = out / "cities"
    graphics_dir = out / "graphics"
    cities_dir.mkdir(parents=True, exist_ok=True)
    graphics_dir.mkdir(parents=True, exist_ok=True)

    files = sorted(src.glob("*.CIT"))
    if not files:
        raise SystemExit(f"no .CIT files under {src}")

    index = {"source": str(src), "city_count": len(files), "cities": []}
    for path in files:
        parsed = parse_file(path)
        city_name = parsed["city"]["name"]
        stem = path.stem

        graphics = parsed["graphics"]
        gfx_payload = base64.b64decode(graphics["raw_payload_base64"])
        gfx_name = f"{stem}.bin"
        (graphics_dir / gfx_name).write_bytes(gfx_payload)
        graphics["raw_payload_file"] = f"graphics/{gfx_name}"
        graphics["raw_payload_length"] = len(gfx_payload)
        # compressed data starts after the 6-byte record prefix, plus the
        # 2-byte declared-count prefix at the very start of the payload.
        graphics["compressed_offset_in_file"] = (
            next(r["offset"] for r in parsed["records"]
                 if r["record_id"] == 2) + 6)

        (cities_dir / f"{stem}.json").write_text(
            json.dumps(parsed, indent=2, ensure_ascii=False) + "\n",
            encoding="utf-8")

        index["cities"].append({
            "file": f"cities/{stem}.json",
            "source": path.name,
            "city": city_name,
            "map_a": parsed["city"]["map_a"],
            "map_b": parsed["city"]["map_b"],
            "description_count": len(parsed["descriptions"]),
            "item_count": len(parsed["items"]),
            "clue_categories": parsed["available_clue_categories"],
            "clue_category_count": len(parsed["clues"]),
            "clue_template_count": sum(len(v) for v in parsed["clues"].values()),
            "graphics": {
                "file": graphics["raw_payload_file"],
                "length": graphics["raw_payload_length"],
                "compressed_length": graphics["compressed_length"],
                "sha256": graphics["raw_payload_sha256"],
            },
        })

    index["totals"] = {
        "clue_templates": sum(c["clue_template_count"] for c in index["cities"]),
        "graphics_bytes": sum(c["graphics"]["length"] for c in index["cities"]),
    }
    (out / "index.json").write_text(
        json.dumps(index, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"cities={len(files)} out={out}")
    print(f"clue_templates={index['totals']['clue_templates']} "
          f"graphics_bytes={index['totals']['graphics_bytes']}")


if __name__ == "__main__":
    main()

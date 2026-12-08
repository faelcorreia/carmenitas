#!/usr/bin/env python3
"""Build a resource pack for Carmen Sandiego Enhanced 1990.

Public code. It reads the user's own copy of the game and writes derived
artifacts to an ignored directory; it never bundles game assets.

The pack is intentionally separate from the 1986 pack. It contains the 30
cities (text + illustration + record-0 map point), the 21 full-screen BMPs,
the per-city 16-colour palettes read from CITIES.DAT record city*100+1, the
UI image groups of CARMEN.DAT (1000, 1100, 1200, 1300, 1400, 1500, 1600,
2000, 2100, 2200-2500 and 3000), each rendered with its own N00 palette, the
three proportional bitmap fonts embedded in the unpacked EXE (fonts.json), the
sign-on/assignment/roster/Hall UI strings read from the ASCII block of that
image (strings.json), the witness/clue tables (clue_strings.json), the CRIME
screen labels and result messages (computer_strings.json), the ten villain
dossier records and labels (dossier_strings.json), the About credits plus
the Game > New prompt (about_strings.json), the epilogue/outcome block
(outcome_strings.json), the save-resume question (resume_strings.json) and the
12x5 case attribute thresholds (attribute_thresholds.json).

Usage:
    python3 -I tools/build_resource_pack_1990.py \
        --source assets/originals/1990 \
        --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
        --out build/1990/pack
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import decode_1990 as decoder  # noqa: E402

PACK_FORMAT = "carmen-sandiego-1990-resource-pack"
PACK_VERSION = 1
CITY_IDS = list(range(100, 130))

# UI groups in CARMEN.DAT (§6.2 of reference/1990/ui-layout.md). Each group
# starts with a 99-byte 16-colour palette (id N00); the images N01.. use it.
UI_GROUPS = (1000, 1100, 1200, 1300, 1400, 1500, 1600, 2000, 2100, 2200,
             2300, 2400, 2500, 3000)

GROUP_PREFIX = {
    1000: "ui",
    1100: "witness_portrait",
    1200: "location_icon",
    1300: "villain_portrait",
    1400: "suspect_body",
    1500: "weapon",
    1600: "outcome",
    2000: "splash",
    2100: "title",
    2200: "acme_facade",
    2300: "acme_facade",
    2400: "acme_facade",
    2500: "acme_facade",
    3000: "hall_frame",
}

# Documented exceptions inside a group; everything else gets the group prefix.
RESOURCE_NAMES = {
    1001: "desk_printer",
    1002: "monitor",
    1003: "world_map",
    2001: "splash_logo",
}

# Ids 1004-1008 are the 33x23 city button icons (HIDE/SEE/DEPART/?/CRIME,
# proven in item 19). Ids 2002-2005 are 15x20 overlays whose use is still
# `[unk]`; they are not the "Wait..." ellipsis (the pixels are sparse dots and
# growing crosses) and not the mouse cursor (the captures show the BIOS arrow).
for _index in range(1004, 1009):
    RESOURCE_NAMES[_index] = "icon"
for _index in range(2002, 2006):
    RESOURCE_NAMES[_index] = "overlay"

# Sign-on/assignment strings. The block is plain ASCII terminated by NUL in the
# unpacked EXE (not Huffman); offsets come from `build/1990/ui/strings-1990.tsv`
# and are documented here so the pack never depends on that derived inventory.
# `sign_on_new_here` is the only string that embeds a second line: the original
# stores "Are you new here?\r(Y/N) " as one entry; the builder splits it.
# Witness/clue strings. Each block is a count byte followed by that many
# NUL-terminated ASCII entries (and 0x80..0x83 gender tokens inside the
# attribute phrases). Offsets are file offsets in the unpacked image; the
# role list is 12 locations x 3 roles, in the same order as `locations.json`.
#
# The 36 roles are the same table used by the capture: category 6 (Airport)
# role 3 is "Baggage clerk", whose witness uses portrait 1118.
CLUE_ROLES_COUNT_OFFSET = 0x1A5CA
CLUE_GENERIC_COUNT_OFFSET = 0x1A798
CLUE_AT_PREVIOUS_COUNT_OFFSET = 0x1AAD6
CLUE_AT_SUSPECT_COUNT_OFFSET = 0x1AD0C
CLUE_ROLE_COUNT = 36
CLUE_GENERIC_COUNT = 12
CLUE_AT_PREVIOUS_COUNT = 8
CLUE_AT_SUSPECT_COUNT = 4

# Attribute phrase offsets (the text after the count/offset tables; 0x80..0x83
# are the original gender tokens). The nesting mirrors the 1986
# `attribute_phrases`: 5 attributes (hobby, hair, feature, vehicle, food) with
# one list per value. Values whose 1986 cell is "That's all I know." reuse
# CLUE_ATTRIBUTE_GENERIC_OFFSET; the raw block stores the string once.
CLUE_ATTRIBUTE_GENERIC_OFFSET = 0x199A4
CLUE_ATTRIBUTE_OFFSETS = {
    # hobby: tennis, generic, mountain climbing, generic, generic, croquet
    "hobby": [
        [0x1993E, 0x19960, 0x19985],
        [],
        [0x199B8, 0x199D5, 0x199F5],
        [],
        [],
        [0x19A14, 0x19A32, 0x19A4F],
    ],
    # hair: brown, blond, red, black
    "hair": [[0x19A76], [0x19A87], [0x19A98], [0x19AA7]],
    # feature: generic, ring, tattoo, generic, jewelry
    "feature": [
        [],
        [0x19AC2, 0x19AD7, 0x19AEC],
        [0x19B05, 0x19B1F, 0x19B3A],
        [],
        [0x19B4F, 0x19B63, 0x19B81],
    ],
    # vehicle: convertible, limousine, generic, motorcycle
    "vehicle": [
        [0x19BAC, 0x19BC6, 0x19BDE],
        [0x19C01, 0x19C1C, 0x19C30],
        [],
        [0x19C43, 0x19C5C, 0x19C74],
    ],
    # food: seafood, Mexican food
    "food": [[0x19C90], [0x19CAA, 0x19CC8]],
}

# Attribute threshold table of the 1990 case. Unlike the 1986 image, which
# stores five attribute rows of twelve u16 category values, the 1990 image
# stores one byte per cell in category-major order: row = location (1..12),
# column = attribute (hobby, hair, feature, vehicle, food). The witness
# function reads byte[DS:0x26A9 + 5*category + attribute] at 0x12C88; the DS
# base 0x196F0 (entry code, see metadata.json) maps category 1 attribute 0 to
# file offset 0x1BD9E, so 0x26A9 + 5 is the real array base. The 60 used cells
# are exact multiples of 8 in 0..64 and are the transpose of the 1986
# `attribute_thresholds` (reference/1990/README.md §5.10). The bytes before
# 0x1BD9E belong to the ` him ` pronoun string and are never read.
ATTRIBUTE_THRESHOLD_OFFSET = 0x1BD9E
ATTRIBUTE_THRESHOLD_ROWS = 12
ATTRIBUTE_THRESHOLD_COLUMNS = 5

# Dossier records of the 10 villains (G4). The EXE stores a table of ten u16
# offsets at 0x19D91; the offsets are relative to the data segment base
# 0x196F0 (the entry code sets DS=0x196F, see metadata.json), so record 0 is
# 0x196F0+0x06B5 = 0x19DA5. Each record is eight NUL-terminated ASCII fields in
# the label order below; fields have no fixed size. The eight labels are
# contiguous at 0x1B00E ("Name\0Sex\0Occupation\0...\0Other") and the ten short
# dropdown names are contiguous at 0x1B311 (the first entry starts with a tab).
DOSSIER_TABLE_OFFSET = 0x19D91
DOSSIER_DS_BASE = 0x196F0
DOSSIER_LABEL_OFFSET = 0x1B00E
DOSSIER_MENU_OFFSET = 0x1B311
DOSSIER_COUNT = 10
DOSSIER_FIELD_COUNT = 8
DOSSIER_RECORD_KEYS = (
    "name",
    "sex",
    "occupation",
    "hobby",
    "hair_color",
    "auto",
    "feature",
    "other",
)

# Computer/warrant strings: the form labels, READY. and the result messages of
# the CRIME screen. The block is plain ASCII terminated by NUL in the unpacked
# image (`0x1AE50`..`0x1AF1A`, see `reference/1990/ui-layout.md` §3.8); the
# inner CRs are structural (line breaks) and the builder keeps them. The
# original prints READY. when the computer opens (FUN_0000_df8f) and the result
# after the last field is computed (FUN_0000_e001).
COMPUTER_STRING_OFFSETS = {
    "compute": 0x1AE50,
    "sex": 0x1AE58,
    "hobby": 0x1AE5C,
    "hair": 0x1AE62,
    "feature": 0x1AE67,
    "vehicle": 0x1AE6F,
    "ready": 0x1AE7B,
    "wait": 0x1AE83,
    "eliminated": 0x1AE8D,
    # 0x1AEC9 stores the same line with a leading CR; the pack keeps the text
    # and the shell composes the paragraph break.
    "no_warrant": 0x1AECA,
    "suspect_one": 0x1AEE7,
    # 0x1AEF4 is the tail of the `suspect_one` template; kept because the
    # decompilation references it directly.
    "issued": 0x1AEF4,
    "suspects": 0x1AF1A,
}

# About Carmen dialog and the Game > New prompt (G5). The credit block is plain
# ASCII/NUL in the unpacked EXE (`0x1974C`..`0x19847`); the title/version block
# follows it and the next-case prompt lives near the epilogue strings. The
# copyright keeps the original 0x7F glyph (the body/narrow font renders it),
# so the builder escapes it as \u007f in the JSON.
ABOUT_STRING_OFFSETS = {
    "about_design_label": 0x1974C,
    "about_programming_label": 0x19754,
    "about_graphic_artists_label": 0x19761,
    "about_music_sound_label": 0x19772,
    "about_product_manager_label": 0x19781,
    "about_design_names": 0x19792,
    "about_programming_names": 0x197AF,
    "about_graphic_artists_names": 0x197BE,
    "about_music_sound_names": 0x197DF,
    "about_product_manager_names": 0x197EA,
    "about_title": 0x197FA,
    "about_version": 0x19821,
    "about_copyright": 0x19834,
    "next_case_prompt": 0x1BCCD,
}

# Options menu (G6). The menu block at 0x1B1F1 encodes each item as
# "/<letter><scancode><label>" (and "!<glyph>" for the check prefix); these
# offsets point at the visible labels, so the pack never carries the control
# bytes. 0x1B237 is "/J$Joystick", hence the label starts at 0x1B23A. The
# joystick message box text and its "Ok" button live at 0x1AA6D/0x1AA5E.
OPTIONS_STRING_OFFSETS = {
    "options": 0x1B224,
    "sound": 0x1B231,
    "joystick": 0x1B23A,
    "joystick_error": 0x1AA6D,
    "ok": 0x1AA5E,
}

# Outcome/epilogue strings (G3). The block at 0x1B894..0x1BD2E is plain
# ASCII/NUL in the unpacked EXE; the original prints each entry on the paper
# with a leading CR and word-wraps it (`FUN_1000_40ea` -> `FUN_0000_b8f`).
# Offsets point at the first visible character (the leading CR is not part of
# the text; the shell adds the paragraph break). The number words are the
# contiguous One..Ten table at 0x1BCEC used by the success countdown.
OUTCOME_STRING_OFFSETS = {
    "timeout_header": 0x1B894,
    "timeout_bad_news": 0x1B8AD,
    "timeout_text": 0x1B8BB,
    "chase_headline": 0x1B924,
    "no_warrant_interpol": 0x1B93D,
    "caught_up": 0x1B94E,
    "no_warrant_text": 0x1B96C,
    "gang_escaped": 0x1B9A8,
    "wrong_interpol": 0x1B9EA,
    "trailed": 0x1B9FB,
    "wrong_warrant": 0x1BA1C,
    "false_arrest": 0x1BA48,
    "better_luck": 0x1BA7D,
    "success_police": 0x1BAA8,
    "success_loot": 0x1BAE2,
    "success_thanks": 0x1BB31,
    "success_record": 0x1BB72,
    "promotion": 0x1BB9F,
    "new_rank": 0x1BBCC,
    "case_singular": 0x1BBE4,
    "case_plural": 0x1BBE9,
    "countdown": 0x1BBF0,
    "carmen_fantastic": 0x1BC19,
    "carmen_caught": 0x1BC26,
    "carmen_hof": 0x1BC88,
    "number_one": 0x1BCEC,
    "number_two": 0x1BCF0,
    "number_three": 0x1BCF4,
    "number_four": 0x1BCFA,
    "number_five": 0x1BCFF,
    "number_six": 0x1BD04,
    "number_seven": 0x1BD08,
    "number_eight": 0x1BD0E,
    "number_nine": 0x1BD14,
    "number_ten": 0x1BD19,
}

# Save resume prompt (G8/item 20). The three plain ASCII/NUL strings sit after
# the sign-on block in the unpacked EXE: the question at 0x1B6D7, the "(Y/N)"
# suffix at 0x1B71A and the failed-resume notice at 0x1B722. The capture
# `probe43` proves the question is printed on the sign-on paper with the same
# Yes/No buttons of the New prompt.
RESUME_STRING_OFFSETS = {
    "resume_prompt": 0x1B6D7,
    "resume_yes_no": 0x1B71A,
    "resume_failed": 0x1B722,
}

UI_STRING_OFFSETS = {
    "headquarters": 0x1B106,
    # Menu/roster/Hall texts of the 1990 EXE. The roster title and columns are
    # the ones drawn by the modal captured in `probe14/05_hall`; the Hall title
    # and the empty message are the banner/message of resource 3001. The 1986
    # program strings are not reused here: the 1990 EXE stores its own block.
    "roster_title": 0x1B293,
    "roster_name": 0x1B490,
    "roster_rank": 0x1B495,
    "roster_cases": 0x1B49A,
    "hall_title": 0x1B286,
    "hall_empty": 0x1B464,
    "sign_on_prompt_head": 0x1B4A7,
    "sign_on_prompt_tail": 0x1B4BE,
    "sign_on_no_record": 0x1B620,
    "sign_on_new_here": 0x1B655,
    "sign_on_yes_no": 0x1B667,
    "sign_on_retry_prompt": 0x1B66F,
    "sign_on_identified": 0x1B69B,
    "sign_on_rank": 0x1B6BB,
    "assignment_flash": 0x1B75B,
    "assignment_treasure_stolen": 0x1B76B,
    "assignment_treasure": 0x1B78F,
    "assignment_suspect_male": 0x1B7B8,
    "assignment_suspect_female": 0x1B7BD,
    "assignment_suspect_template": 0x1B7C5,
    "assignment_header": 0x1B7F6,
    "assignment_track": 0x1B818,
    "assignment_deadline": 0x1B84F,
    "assignment_good_luck": 0x1B880,
    "footer_continue_line1": 0x1BD1D,
    "footer_continue_line2": 0x1BD2E,
    "pronoun_she": 0x1BD70,
    "pronoun_she_lower": 0x1BD75,
    "pronoun_her_possessive": 0x1BD7B,
    "pronoun_her_objective": 0x1BD81,
    "pronoun_he": 0x1BD8C,
    "pronoun_his": 0x1BD91,
    "pronoun_him": 0x1BD97,
    # ACME poster of the intro (G10). The two lines are plain ASCII/NUL next
    # to the sign-on/roster block; the capture `probe2/c_t32` draws them above
    # and below facade 2201. The poster itself is item 19.
    "intro_caper": 0x19874,
    "intro_crack": 0x1989C,
}


# 1990 rank thresholds (solved cases): `FUN_1000_0e3c` compares a solved count
# with the u16 tables at DS:0x1CDC/0x1CDE (file 0x1B3CC/0x1B3CE). The six
# values are the five rank starts plus the next threshold of Ace Detective:
# Rookie 0, Sleuth 1, Private Eye 5, Investigator 12, Ace 20, next 30. This is
# the 1990 progression; the 1986 per-case `rank_levels` table is different and
# is not reused by the 1990 bridge. DS:0x1CDC is rank only: the 1990 travel
# hours come from `FUN_0000_ecc2` (`min((|dx|+|dy|+1)/40 + 2, 7)`), not this
# table.
RANK_THRESHOLDS_OFFSET = 0x1B3CC
RANK_THRESHOLD_COUNT = 6


def read_rank_thresholds(image: Path) -> dict:
    data = image.read_bytes()
    if RANK_THRESHOLDS_OFFSET + RANK_THRESHOLD_COUNT * 2 > len(data):
        raise SystemExit("rank threshold table outside the image")
    thresholds = list(
        struct.unpack_from("<6H", data, RANK_THRESHOLDS_OFFSET)
    )
    if thresholds != [0, 1, 5, 12, 20, 30]:
        raise SystemExit(f"unexpected 1990 rank thresholds: {thresholds!r}")
    return {"thresholds": thresholds}


def read_ui_strings(image: Path) -> dict[str, str]:
    """Read the sign-on/assignment strings by their documented offsets.

    The pack stores cleaned single-line text (no NUL, no trailing CR, no outer
    spaces); the shell wraps it. The pronoun entries keep their inner spaces at
    the call site because the templates already carry them.
    """
    data = image.read_bytes()
    strings: dict[str, str] = {}
    for key, offset in UI_STRING_OFFSETS.items():
        if offset <= 0 or offset >= len(data):
            raise SystemExit(f"string offset outside the image: {key}")
        end = data.find(b"\x00", offset)
        if end < 0:
            raise SystemExit(f"unterminated UI string: {key}")
        raw = data[offset:end].decode("ascii")
        strings[key] = raw.strip("\r ")
    new_here = strings["sign_on_new_here"].split("\r")
    strings["sign_on_new_here"] = new_here[0].strip()
    strings["footer_continue_line1"] = (
        strings["footer_continue_line1"].split("\r")[0].strip()
    )
    strings["sign_on_prompt"] = (
        strings["sign_on_prompt_head"] + " " + strings["sign_on_prompt_tail"]
    )
    return strings


def read_about_strings(image: Path) -> dict[str, str]:
    """Read the About dialog and Game > New prompt strings (G5).

    The About credit block is plain ASCII/NUL in the unpacked EXE. The inner
    CR of two-name lines is kept as the line separator; the copyright keeps the
    original 0x7F glyph, escaped as ``\\u007f`` by the JSON writer.
    """
    data = image.read_bytes()
    strings: dict[str, str] = {}
    for key, offset in ABOUT_STRING_OFFSETS.items():
        if offset <= 0 or offset >= len(data):
            raise SystemExit(f"about string offset outside the image: {key}")
        end = data.find(b"\x00", offset)
        if end < 0:
            raise SystemExit(f"unterminated about string: {key}")
        strings[key] = data[offset:end].decode("latin-1").strip("\r")
    # The title/version/copyright block is one CR-separated NUL string in the
    # EXE; the dialog draws each line at its own y. Keep the first line for the
    # title and the version, and the whole copyright line.
    for key in ("about_title", "about_version"):
        strings[key] = strings[key].split("\r", 1)[0]
    return strings


def read_resume_strings(image: Path) -> dict[str, str]:
    """Read the save-resume question and notices (G8/item 20).

    The three entries are plain ASCII/NUL in the unpacked EXE. Trailing CRs
    and the space after ``(Y/N)`` are dropped; the shell wraps the question on
    the paper and draws the suffix as its own line.
    """
    data = image.read_bytes()
    strings: dict[str, str] = {}
    for key, offset in RESUME_STRING_OFFSETS.items():
        if offset <= 0 or offset >= len(data):
            raise SystemExit(f"resume string offset outside the image: {key}")
        end = data.find(b"\x00", offset)
        if end < 0:
            raise SystemExit(f"unterminated resume string: {key}")
        strings[key] = data[offset:end].decode("ascii").strip("\r ")
    # 0x1B6D7 and 0x1B71A are two offsets inside the same NUL-terminated
    # block: "...erased)?\r(Y/N) \0". The question is the first line; the
    # "(Y/N)" suffix is drawn separately, like the sign-on dialog.
    strings["resume_prompt"] = strings["resume_prompt"].split("\r", 1)[0].strip()
    return strings


def read_computer_strings(image: Path) -> dict[str, str]:
    """Read the CRIME screen labels and messages by their documented offsets.

    Trailing CRs are dropped; inner CRs stay because they are the line breaks of
    the printed messages (`Suspect:\\r%s\\r\\rYou now have...`).
    """
    data = image.read_bytes()
    strings: dict[str, str] = {}
    for key, offset in COMPUTER_STRING_OFFSETS.items():
        if offset <= 0 or offset >= len(data):
            raise SystemExit(f"computer string offset outside the image: {key}")
        end = data.find(b"\x00", offset)
        if end < 0:
            raise SystemExit(f"unterminated computer string: {key}")
        strings[key] = data[offset:end].decode("ascii").rstrip("\r")
    return strings


def read_options_strings(image: Path) -> dict[str, str]:
    """Read the Options dropdown labels and the joystick message box (G6).

    The labels are plain ASCII/NUL in the unpacked EXE. The menu control bytes
    before them (accelerator scancode and the 0x80 check prefix) are not part
    of the visible text and are skipped by pointing at the label itself.
    """
    data = image.read_bytes()
    strings: dict[str, str] = {}
    for key, offset in OPTIONS_STRING_OFFSETS.items():
        if offset <= 0 or offset >= len(data):
            raise SystemExit(f"options string offset outside the image: {key}")
        end = data.find(b"\x00", offset)
        if end < 0:
            raise SystemExit(f"unterminated options string: {key}")
        strings[key] = data[offset:end].decode("ascii").strip("\r ")
    return strings


def read_outcome_strings(image: Path) -> dict[str, str]:
    """Read the epilogue/outcome strings and the number words (G3).

    Each entry is NUL-terminated ASCII. Inner CRs are structural line breaks
    kept as-is (`chase_headline` = "There goes\\rthe suspect!"); the leading CR
    that the original's printer consumes as a paragraph break is outside the
    documented offset and is re-added by the shell between blocks.
    """
    data = image.read_bytes()
    strings: dict[str, str] = {}
    for key, offset in OUTCOME_STRING_OFFSETS.items():
        if offset <= 0 or offset >= len(data):
            raise SystemExit(f"outcome string offset outside the image: {key}")
        end = data.find(b"\x00", offset)
        if end < 0:
            raise SystemExit(f"unterminated outcome string: {key}")
        strings[key] = data[offset:end].decode("ascii").strip("\r")
    return strings


def _read_nul_string(data: bytes, offset: int) -> str:
    if offset <= 0 or offset >= len(data):
        raise SystemExit(f"clue string offset outside the image: {offset:#x}")
    end = data.find(b"\x00", offset)
    if end < 0:
        raise SystemExit(f"unterminated clue string at {offset:#x}")
    return data[offset:end].decode("latin-1")


def _read_sequential_strings(
    data: bytes, offset: int, count: int
) -> list[str]:
    result: list[str] = []
    position = offset
    for _index in range(count):
        value = _read_nul_string(data, position)
        result.append(value)
        position += len(value.encode("latin-1")) + 1
    return result


def read_dossier_strings(image: Path) -> dict:
    """Read the 10 villain dossier records and their labels.

    The record table at 0x19D91 holds ten u16 offsets relative to the DS base
    0x196F0. Each record is eight NUL-terminated fields (no fixed width), in
    the same order as the eight labels at 0x1B00E. The short names used by the
    Dossiers dropdown and the card title are read from the contiguous block at
    0x1B311; the first one carries a leading tab that the menu does not show.
    """
    data = image.read_bytes()
    labels = _read_sequential_strings(
        data, DOSSIER_LABEL_OFFSET, DOSSIER_FIELD_COUNT
    )
    if labels != ["Name", "Sex", "Occupation", "Hobby", "Hair Color",
                   "Auto", "Feature", "Other"]:
        raise SystemExit(f"unexpected dossier labels: {labels!r}")
    menu_names = [
        value.lstrip("\t ")
        for value in _read_sequential_strings(
            data, DOSSIER_MENU_OFFSET, DOSSIER_COUNT
        )
    ]
    records: list[dict[str, str]] = []
    table_end = DOSSIER_TABLE_OFFSET + DOSSIER_COUNT * 2
    if table_end > len(data):
        raise SystemExit("dossier record table outside the image")
    for index in range(DOSSIER_COUNT):
        relative = struct.unpack_from(
            "<H", data, DOSSIER_TABLE_OFFSET + index * 2
        )[0]
        record: dict[str, str] = {}
        position = DOSSIER_DS_BASE + relative
        for key in DOSSIER_RECORD_KEYS:
            value = _read_nul_string(data, position)
            record[key] = value
            position += len(value.encode("latin-1")) + 1
        records.append(record)
    return {
        "labels": labels,
        "menu_names": menu_names,
        "records": records,
        "field_count": DOSSIER_FIELD_COUNT,
    }


def _read_counted_strings(
    data: bytes, count_offset: int, expected: int
) -> list[str]:
    if count_offset <= 0 or count_offset >= len(data):
        raise SystemExit(f"clue count offset outside the image: {count_offset:#x}")
    count = data[count_offset]
    if count != expected:
        raise SystemExit(
            f"clue block at {count_offset:#x}: expected {expected}, got {count}"
        )
    result: list[str] = []
    position = count_offset + 1
    for _index in range(count):
        value = _read_nul_string(data, position)
        result.append(value)
        position += len(value.encode("latin-1")) + 1
    return result


def _read_attribute_phrases(data: bytes) -> list[list[list[str]]]:
    generic = _read_nul_string(data, CLUE_ATTRIBUTE_GENERIC_OFFSET)
    order = ("hobby", "hair", "feature", "vehicle", "food")
    result: list[list[list[str]]] = []
    for key in order:
        group: list[list[str]] = []
        for offsets in CLUE_ATTRIBUTE_OFFSETS[key]:
            if offsets:
                group.append([_read_nul_string(data, offset) for offset in offsets])
            else:
                group.append([generic])
        result.append(group)
    return result


def read_attribute_thresholds(image: Path) -> dict:
    """Read the 12x5 attribute thresholds of the 1990 case.

    The table is category-major (12 rows of 5 bytes) at 0x1BD9E; see the
    constants above for the address proof and the equivalence with the 1986
    attribute-major table. Writing the table in the image layout keeps the
    provenance explicit; the Godot bridge transposes it back.
    """
    data = image.read_bytes()
    end = (
        ATTRIBUTE_THRESHOLD_OFFSET
        + ATTRIBUTE_THRESHOLD_ROWS * ATTRIBUTE_THRESHOLD_COLUMNS
    )
    if end > len(data):
        raise SystemExit("attribute threshold table outside the image")
    rows: list[list[int]] = []
    for row_index in range(ATTRIBUTE_THRESHOLD_ROWS):
        start = ATTRIBUTE_THRESHOLD_OFFSET + row_index * ATTRIBUTE_THRESHOLD_COLUMNS
        row = list(data[start:start + ATTRIBUTE_THRESHOLD_COLUMNS])
        for column, value in enumerate(row):
            if value > 64 or value % 8 != 0:
                raise SystemExit(
                    "unexpected 1990 attribute threshold %d at %#x"
                    % (value, start + column)
                )
        rows.append(row)
    return {
        "rows": ATTRIBUTE_THRESHOLD_ROWS,
        "columns": ATTRIBUTE_THRESHOLD_COLUMNS,
        "thresholds": rows,
    }


def read_clue_strings(image: Path) -> dict:
    """Read the witness/clue strings from their documented 1990 offsets.

    The attribute phrases keep the original 0x80..0x83 gender tokens; the
    Godot loader converts them to @0..@3. The generic attribute phrase is
    stored once and reused for the values whose 1986 cell is the same sentence.
    """
    data = image.read_bytes()
    role_flat = _read_counted_strings(
        data, CLUE_ROLES_COUNT_OFFSET, CLUE_ROLE_COUNT
    )
    roles = [role_flat[index:index + 3] for index in range(0, len(role_flat), 3)]
    return {
        "at_previous_city": _read_counted_strings(
            data, CLUE_AT_PREVIOUS_COUNT_OFFSET, CLUE_AT_PREVIOUS_COUNT
        ),
        "at_suspect_city": _read_counted_strings(
            data, CLUE_AT_SUSPECT_COUNT_OFFSET, CLUE_AT_SUSPECT_COUNT
        ),
        "generic": _read_counted_strings(
            data, CLUE_GENERIC_COUNT_OFFSET, CLUE_GENERIC_COUNT
        ),
        "roles": roles,
        "attribute_phrases": _read_attribute_phrases(data),
    }


def resource_name(resource_id: int) -> str:
    if resource_id in RESOURCE_NAMES:
        return RESOURCE_NAMES[resource_id]
    group = resource_id - resource_id % 100
    return GROUP_PREFIX.get(group, "resource")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_bytes(path: Path, data: bytes) -> dict:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return {"size": len(data), "sha256": hashlib.sha256(data).hexdigest()}


def unpack_4bpp(pixels: bytes, width: int, height: int,
                stride: int = 0) -> bytes:
    """Desempacota 4 bpp respeitando o stride da imagem.

    O stride é ``ceil(width / 2)`` bytes por linha. Quando ``width`` é ímpar
    sobra um nibble de padding no fim de cada linha (o logo 2001 tem 245 px e
    stride 123); ler os nibbles em sequência desloca a imagem uma coluna por
    linha. Por isso a linha é recortada pelo stride antes de virar pixels.
    """
    if stride <= 0:
        stride = (width + 1) // 2
    out = bytearray(width * height)
    for y in range(height):
        row = pixels[y * stride:(y + 1) * stride]
        index = y * width
        end = index + width
        for value in row:
            if index >= end:
                break
            out[index] = (value >> 4) & 0x0F
            index += 1
            if index < end:
                out[index] = value & 0x0F
                index += 1
    return bytes(out)


def unpack_1bpp(pixels: bytes, width: int, height: int,
                stride: int = 0) -> bytes:
    """Desempacota 1 bpp respeitando o stride ``ceil(width / 8)``."""
    if stride <= 0:
        stride = (width + 7) // 8
    out = bytearray(width * height)
    for y in range(height):
        row = pixels[y * stride:(y + 1) * stride]
        index = y * width
        for byte_index in range(len(row)):
            value = row[byte_index]
            for bit in range(7, -1, -1):
                x = byte_index * 8 + (7 - bit)
                if x >= width:
                    break
                out[index + x] = (value >> bit) & 1
    return bytes(out)


def image_png(pixels: bytes, width: int, height: int, bpp: int,
              palette: list[list[int]], stride: int = 0) -> bytes:
    try:
        from PIL import Image
    except ImportError as error:  # pragma: no cover - environment dependent
        raise SystemExit("Pillow is required to write PNGs") from error
    if bpp == 4:
        indices = unpack_4bpp(pixels, width, height, stride)
    elif bpp == 1:
        indices = unpack_1bpp(pixels, width, height, stride)
    elif bpp == 8:
        if stride <= 0 or stride == width:
            indices = pixels[:width * height]
        else:
            indices = b"".join(
                pixels[y * stride:y * stride + width]
                for y in range(height)
            )
    else:
        raise SystemExit(f"unsupported bpp {bpp}")
    image = Image.frombytes("P", (width, height), indices)
    flat = [channel for color in palette[:16] for channel in color]
    image.putpalette(flat + [0] * (768 - len(flat)))
    import io
    buffer = io.BytesIO()
    image.save(buffer, format="PNG", optimize=False)
    return buffer.getvalue()


def build(source: Path, image: Path, out: Path) -> int:
    out.mkdir(parents=True, exist_ok=True)
    table = decoder.read_text_table(image)

    records, cities_data = decoder.read_container(source / "CITIES.DAT")
    cities = []
    palettes = {}
    files = {}
    for city_id in CITY_IDS:
        base = city_id * 100
        entry = {"id": city_id, "name": decoder.CITY_NAMES[city_id]}
        map_id = base
        if map_id in records:
            offset, length = records[map_id]
            entry["map"] = decoder.read_city_map(
                cities_data[offset:offset + length]
            )
        palette_offset, palette_length = records[base + 1]
        palette = decoder.read_palette(
            cities_data[palette_offset:palette_offset + palette_length]
        )
        entry["palette"] = palette
        palettes[str(city_id)] = palette
        for suffix, key in ((3, "descriptions"), (4, "items")):
            record_id = base + suffix
            if record_id in records:
                offset, length = records[record_id]
                entry[key] = decoder.split_strings(
                    decoder.decode_text(cities_data[offset:offset + length], table)
                )
            else:
                entry[key] = []
        categories_id = base + 10
        if categories_id in records:
            offset, length = records[categories_id]
            entry["categories"] = decoder.read_location_categories(
                cities_data[offset:offset + length]
            )
        else:
            entry["categories"] = []
        clues = []
        for suffix in range(11, 23):
            record_id = base + suffix
            if record_id not in records:
                continue
            offset, length = records[record_id]
            clues.append(decoder.split_strings(
                decoder.decode_text(cities_data[offset:offset + length], table)
            ))
        entry["clues"] = clues
        graphic_id = base + 2
        if graphic_id not in records:
            entry["graphic_error"] = "missing graphic record"
            cities.append(entry)
            continue
        offset, length = records[graphic_id]
        graphic = decoder.decode_image(cities_data[offset:offset + length])
        png = image_png(
            graphic["pixels"], graphic["width"], graphic["height"],
            graphic["bpp"], palette, graphic.get("stride", 0),
        )
        target = out / "graphics/cities" / f"{city_id:03d}.png.bin"
        files[str(target.relative_to(out))] = write_bytes(target, png)
        entry["graphic"] = {
            "path": str(target.relative_to(out)),
            "width": graphic["width"], "height": graphic["height"],
            "bpp": graphic["bpp"], "mode": graphic["mode"],
        }
        cities.append(entry)

    files["cities.json"] = write_bytes(
        out / "cities.json",
        json.dumps(cities, ensure_ascii=False, indent=1).encode("utf-8"),
    )
    files["palettes.json"] = write_bytes(
        out / "palettes.json", json.dumps(palettes, indent=1).encode("utf-8")
    )
    locations = decoder.read_location_names(image)
    files["locations.json"] = write_bytes(
        out / "locations.json",
        json.dumps(locations, ensure_ascii=False, indent=1).encode("utf-8"),
    )
    fonts = decoder.read_fonts(image)
    files["fonts.json"] = write_bytes(
        out / "fonts.json",
        json.dumps(fonts, ensure_ascii=False, indent=1).encode("utf-8"),
    )
    strings = read_ui_strings(image)
    files["strings.json"] = write_bytes(
        out / "strings.json",
        json.dumps(strings, ensure_ascii=False, indent=1, sort_keys=True).encode(
            "utf-8"
        ),
    )
    about_strings = read_about_strings(image)
    about_json = json.dumps(
        about_strings, ensure_ascii=False, indent=1, sort_keys=True
    ).replace("\x7f", "\\u007f")
    files["about_strings.json"] = write_bytes(
        out / "about_strings.json", about_json.encode("utf-8")
    )
    clue_strings = read_clue_strings(image)
    files["clue_strings.json"] = write_bytes(
        out / "clue_strings.json",
        json.dumps(clue_strings, ensure_ascii=False, indent=1).encode("utf-8"),
    )
    computer_strings = read_computer_strings(image)
    files["computer_strings.json"] = write_bytes(
        out / "computer_strings.json",
        json.dumps(computer_strings, ensure_ascii=False, indent=1,
                   sort_keys=True).encode("utf-8"),
    )
    dossier_strings = read_dossier_strings(image)
    files["dossier_strings.json"] = write_bytes(
        out / "dossier_strings.json",
        json.dumps(dossier_strings, ensure_ascii=False, indent=1).encode(
            "utf-8"
        ),
    )
    options_strings = read_options_strings(image)
    files["options_strings.json"] = write_bytes(
        out / "options_strings.json",
        json.dumps(options_strings, ensure_ascii=False, indent=1,
                   sort_keys=True).encode("utf-8"),
    )
    outcome_strings = read_outcome_strings(image)
    files["outcome_strings.json"] = write_bytes(
        out / "outcome_strings.json",
        json.dumps(outcome_strings, ensure_ascii=False, indent=1,
                   sort_keys=True).encode("utf-8"),
    )
    resume_strings = read_resume_strings(image)
    files["resume_strings.json"] = write_bytes(
        out / "resume_strings.json",
        json.dumps(resume_strings, ensure_ascii=False, indent=1,
                   sort_keys=True).encode("utf-8"),
    )
    rank_thresholds = read_rank_thresholds(image)
    files["rank_thresholds.json"] = write_bytes(
        out / "rank_thresholds.json",
        json.dumps(rank_thresholds, indent=1).encode("utf-8"),
    )
    attribute_thresholds = read_attribute_thresholds(image)
    files["attribute_thresholds.json"] = write_bytes(
        out / "attribute_thresholds.json",
        json.dumps(attribute_thresholds, indent=1).encode("utf-8"),
    )
    clue_string_count = (
        len(clue_strings["at_previous_city"])
        + len(clue_strings["at_suspect_city"])
        + len(clue_strings["generic"])
        + sum(len(group) for group in clue_strings["roles"])
        + sum(len(value) for group in clue_strings["attribute_phrases"]
              for value in group)
    )
    dossier_string_count = (
        len(dossier_strings["labels"])
        + len(dossier_strings["menu_names"])
        + sum(len(record) for record in dossier_strings["records"])
    )

    resources_records, resources_data = decoder.read_container(
        source / "CARMEN.DAT"
    )
    resources = []
    for group in UI_GROUPS:
        if group not in resources_records:
            raise SystemExit(f"missing palette group {group} in CARMEN.DAT")
        offset, length = resources_records[group]
        palette = decoder.read_palette(resources_data[offset:offset + length])
        for resource_id in range(group + 1, group + 100):
            if resource_id not in resources_records:
                continue
            offset, length = resources_records[resource_id]
            decoded = decoder.decode_image(
                resources_data[offset:offset + length]
            )
            png = image_png(
                decoded["pixels"], decoded["width"], decoded["height"],
                decoded["bpp"], palette, decoded.get("stride", 0),
            )
            target = out / "resources" / f"{resource_id}.png.bin"
            files[str(target.relative_to(out))] = write_bytes(target, png)
            resources.append({
                "id": resource_id,
                "group": group,
                "name": resource_name(resource_id),
                "width": decoded["width"],
                "height": decoded["height"],
                "bpp": decoded["bpp"],
                "mode": decoded["mode"],
                "path": str(target.relative_to(out)),
            })
    files["resources.json"] = write_bytes(
        out / "resources.json",
        json.dumps(resources, ensure_ascii=False, indent=1).encode("utf-8"),
    )

    screens = []
    for bmp in sorted(source.glob("CARMEN*.BMP")):
        try:
            from PIL import Image
        except ImportError as error:  # pragma: no cover
            raise SystemExit("Pillow is required to write PNGs") from error
        converted = Image.open(bmp).convert("RGB")
        import io
        buffer = io.BytesIO()
        converted.save(buffer, format="PNG")
        target = out / "screens" / f"{bmp.stem.lower()}.png.bin"
        files[str(target.relative_to(out))] = write_bytes(target, buffer.getvalue())
        screens.append({
            "name": bmp.stem.lower(),
            "path": str(target.relative_to(out)),
            "width": converted.width, "height": converted.height,
        })
    files["screens.json"] = write_bytes(
        out / "screens.json", json.dumps(screens, indent=1).encode("utf-8")
    )

    manifest = {
        "format": PACK_FORMAT,
        "version": PACK_VERSION,
        "source": {
            "cities_dat": sha256(source / "CITIES.DAT"),
            "carmen_dat": sha256(source / "CARMEN.DAT"),
            "image": sha256(image),
            "bmp_count": len(screens),
        },
        "palette_pending": False,
        "palettes": "palettes.json",
        "resources": "resources.json",
        "locations": "locations.json",
        "fonts": "fonts.json",
        "strings": "strings.json",
        "about_strings": "about_strings.json",
        "clue_strings": "clue_strings.json",
        "computer_strings": "computer_strings.json",
        "dossier_strings": "dossier_strings.json",
        "options_strings": "options_strings.json",
        "outcome_strings": "outcome_strings.json",
        "resume_strings": "resume_strings.json",
        "rank_thresholds": "rank_thresholds.json",
        "attribute_thresholds": "attribute_thresholds.json",
        "counts": {
            "cities": len(cities),
            "screens": len(screens),
            "resources": len(resources),
            "locations": len(locations),
            "fonts": len(fonts),
            "strings": len(strings),
            "about_strings": len(about_strings),
            "clue_strings": clue_string_count,
            "computer_strings": len(computer_strings),
            "dossiers": len(dossier_strings["records"]),
            "dossier_strings": dossier_string_count,
            "options_strings": len(options_strings),
            "outcome_strings": len(outcome_strings),
            "resume_strings": len(resume_strings),
            "rank_thresholds": len(rank_thresholds["thresholds"]),
            "attribute_thresholds": len(attribute_thresholds["thresholds"]),
        },
        "files": files,
    }
    (out / "manifest.json").write_text(
        json.dumps(manifest, indent=1), encoding="utf-8"
    )
    print(f"pack: {out} cities={len(cities)} screens={len(screens)} "
          f"palettes={len(palettes)} resources={len(resources)} "
          f"locations={len(locations)} fonts={len(fonts)} "
          f"strings={len(strings)} clue_strings={clue_string_count} "
          f"about_strings={len(about_strings)} "
          f"computer_strings={len(computer_strings)} "
          f"dossiers={len(dossier_strings['records'])} "
          f"dossier_strings={dossier_string_count} "
          f"options_strings={len(options_strings)} "
          f"outcome_strings={len(outcome_strings)} "
          f"resume_strings={len(resume_strings)} "
          f"rank_thresholds={len(rank_thresholds['thresholds'])} "
          f"attribute_thresholds={len(attribute_thresholds['thresholds'])}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--image", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    return build(args.source, args.image, args.out)


if __name__ == "__main__":
    sys.exit(main())

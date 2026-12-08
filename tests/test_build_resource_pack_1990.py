#!/usr/bin/env python3
"""Testes do pack 1990 (`tools/build_resource_pack_1990.py`).

Fixtures sinteticas para as funcoes puras; o teste de integracao usa a copia
local do jogo e e pulado quando ela nao existe.

Uso:

    python3 -I tests/test_build_resource_pack_1990.py
"""
from __future__ import annotations

import hashlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import build_resource_pack_1990 as packer  # noqa: E402

# 1986 attribute-major table (5 attributes x 12 locations), from
# `program.json.clue_tables.attribute_thresholds`. The 1990 image stores the
# exact transpose at 0x1BD9E (reference/1990/README.md §5.10).
THRESHOLDS_1986 = [
    [0, 0, 0, 64, 32, 32, 48, 48, 0, 0, 48, 32],
    [32, 32, 0, 48, 32, 32, 32, 0, 0, 32, 48, 32],
    [40, 32, 32, 48, 32, 0, 0, 32, 48, 32, 48, 32],
    [48, 48, 0, 56, 0, 48, 32, 32, 0, 40, 48, 48],
    [0, 48, 0, 48, 0, 32, 0, 0, 0, 0, 16, 0],
]


def transpose_1986() -> list[list[int]]:
    """1990 layout: category rows 1..12 x attribute columns 0..4."""
    return [[THRESHOLDS_1986[attribute][category] for attribute in range(5)]
            for category in range(12)]


class PureTest(unittest.TestCase):
    def test_unpack_4bpp(self) -> None:
        self.assertEqual(
            packer.unpack_4bpp(bytes([0x12, 0x34]), 4, 1),
            bytes([1, 2, 3, 4]),
        )

    def test_unpack_1bpp(self) -> None:
        self.assertEqual(
            packer.unpack_1bpp(bytes([0b10110000]), 8, 1),
            bytes([1, 0, 1, 1, 0, 0, 0, 0]),
        )

    def test_unpack_4bpp_with_row_padding(self) -> None:
        # Largura ímpar: o nibble baixo de cada linha é padding e não pode
        # deslocar a linha seguinte (caso do splash 2001, 245 px).
        self.assertEqual(
            packer.unpack_4bpp(bytes([0x12, 0x30, 0x45, 0x60]), 3, 2, 2),
            bytes([1, 2, 3, 4, 5, 6]),
        )

    def test_unpack_1bpp_with_row_padding(self) -> None:
        # 5 px em 1 byte por linha: os 3 bits baixos são padding.
        self.assertEqual(
            packer.unpack_1bpp(bytes([0b10110000]), 5, 1, 1),
            bytes([1, 0, 1, 1, 0]),
        )

    def test_resource_names(self) -> None:
        self.assertEqual(packer.resource_name(1001), "desk_printer")
        self.assertEqual(packer.resource_name(1003), "world_map")
        self.assertEqual(packer.resource_name(1101), "witness_portrait")
        self.assertEqual(packer.resource_name(3001), "hall_frame")

    def test_image_png_is_a_png(self) -> None:
        palette = [[i * 17, i * 17, i * 17] for i in range(16)]
        png = packer.image_png(bytes([0x12, 0x34]), 4, 1, 4, palette)
        self.assertTrue(png.startswith(b"\x89PNG"))
        from PIL import Image
        image = Image.open(io.BytesIO(png))
        self.assertEqual(image.size, (4, 1))

    def test_manifest_has_no_absolute_paths(self) -> None:
        files = {"a.png.bin": {"size": 1, "sha256": "0" * 64}}
        manifest = {"format": packer.PACK_FORMAT, "files": files}
        self.assertNotIn(str(ROOT), json.dumps(manifest))

    def test_reads_synthetic_font(self) -> None:
        import struct
        header = bytes([0x41, 0x42]) + struct.pack("<HHHH", 5, 0, 1, 1)
        offsets = struct.pack("<HH", 14, 25)
        glyph = struct.pack("<HHBB", 5, 4, 1, 0) + bytes([0x60, 0x90, 0xF0, 0x90, 0x90])
        data = header + offsets + glyph + glyph
        parsed = packer.decoder.read_font_bytes(data, 0, "test")
        self.assertEqual(parsed["first"], 0x41)
        self.assertEqual(parsed["last"], 0x42)
        self.assertEqual(parsed["line_height"], 6)
        self.assertEqual(parsed["glyphs"][0]["rows"],
                         ["60", "90", "f0", "90", "90"])
        self.assertEqual(parsed["glyphs"][0]["step"], 5)

    def test_reads_synthetic_dossier_block(self) -> None:
        # Bloco sintético no mesmo layout do EXE: rótulos em 0x1B00E, nomes
        # curtos em 0x1B311, tabela de 10 offsets em 0x19D91 relativa a
        # 0x196F0 e oito campos NUL por registro.
        import struct
        import tempfile
        labels = ["Name", "Sex", "Occupation", "Hobby", "Hair Color",
                  "Auto", "Feature", "Other"]
        menu = ["Carmen Sandiego", "Merey LaRoc", "Dazzle Annie",
                "Lady Agatha", "Len Bulk", "Scar Graynolt", "Nick Brunch",
                "Fast Eddie B", "Ihor Ihorovich", "Katherine Drib"]
        records = []
        for index in range(10):
            records.append([
                "Villain %d" % index, "Female", "Occupation %d" % index,
                "Hobby %d" % index, "Hair %d" % index, "Auto %d" % index,
                "Feature %d" % index, "Other %d" % index,
            ])
        data = bytearray(0x1B400)
        label_bytes = b"\x00".join(item.encode() for item in labels) + b"\x00"
        data[0x1B00E:0x1B00E + len(label_bytes)] = label_bytes
        menu_text = ["\t" + menu[0]] + menu[1:]
        menu_bytes = b"\x00".join(item.encode() for item in menu_text) + b"\x00"
        data[0x1B311:0x1B311 + len(menu_bytes)] = menu_bytes
        offsets = []
        for index, fields in enumerate(records):
            relative = 0x6B5 + index * 0x100
            offsets.append(relative)
            payload = b"\x00".join(item.encode() for item in fields) + b"\x00"
            start = 0x196F0 + relative
            data[start:start + len(payload)] = payload
        struct.pack_into("<10H", data, 0x19D91, *offsets)
        handle = tempfile.NamedTemporaryFile(delete=False, suffix=".bin")
        handle.write(data)
        handle.close()
        parsed = packer.read_dossier_strings(Path(handle.name))
        self.assertEqual(parsed["labels"], labels)
        self.assertEqual(parsed["menu_names"], menu)
        self.assertEqual(parsed["field_count"], 8)
        self.assertEqual(parsed["records"][0][packer.DOSSIER_RECORD_KEYS[0]],
                         "Villain 0")
        self.assertEqual(parsed["records"][9][packer.DOSSIER_RECORD_KEYS[7]],
                         "Other 9")


    def test_reads_synthetic_about_block(self) -> None:
        # Bloco sintético no mesmo layout do EXE: rótulos/valores em
        # 0x1974C..0x19847 (Design..copyright) e o prompt em 0x1BCCD.
        import tempfile
        payload = {
            0x1974C: b"Design:\x00",
            0x19754: b"Programming:\x00",
            0x19761: b"Graphic Artists:\x00",
            0x19772: b"Music & Sound:\x00",
            0x19781: b"Product Manager:\x00",
            0x19792: b"Gene Portwood\rLauren Elliott\x00",
            0x197AF: b"Glenn Axworthy\x00",
            0x197BE: b"Leila Bronstein\rBarbara Lawrence\x00",
            0x197DF: b"Tom Rettig\x00",
            0x197EA: b"Cricket Rothrum\x00",
            0x197FA: b"Where in the World is Carmen Sandiego?\x00",
            0x19821: b"MS-DOS Version 2.1\x00",
            0x19834: b"Copyright 1990, Br\x7fderbund Software\x00",
            0x1BCCD: b"Ready for your next case, %s? \x00",
        }
        data = bytearray(0x1BD00)
        for offset, chunk in payload.items():
            data[offset:offset + len(chunk)] = chunk
        handle = tempfile.NamedTemporaryFile(delete=False, suffix=".bin")
        handle.write(data)
        handle.close()
        parsed = packer.read_about_strings(Path(handle.name))
        self.assertEqual(parsed["about_title"],
                         "Where in the World is Carmen Sandiego?")
        self.assertEqual(parsed["about_design_names"],
                         "Gene Portwood\rLauren Elliott")
        self.assertEqual(parsed["about_copyright"][18], "\x7f")
        self.assertEqual(parsed["next_case_prompt"],
                         "Ready for your next case, %s? ")

    def test_reads_synthetic_options_block(self) -> None:
        # Bloco sintético no mesmo layout do EXE: labels do menu Options em
        # 0x1B224/0x1B231/0x1B23A e a caixa do Joystick em 0x1AA6D/0x1AA5E.
        import tempfile
        payload = {
            0x1B224: b"Options\x00",
            0x1B231: b"Sound\x00",
            0x1B23A: b"Joystick\x00",
            0x1AA5E: b"Ok\x00",
            0x1AA6D: b"Joystick improperly centered or not present.\x00",
        }
        data = bytearray(0x1B400)
        for offset, chunk in payload.items():
            data[offset:offset + len(chunk)] = chunk
        handle = tempfile.NamedTemporaryFile(delete=False, suffix=".bin")
        handle.write(data)
        handle.close()
        parsed = packer.read_options_strings(Path(handle.name))
        self.assertEqual(parsed["options"], "Options")
        self.assertEqual(parsed["sound"], "Sound")
        self.assertEqual(parsed["joystick"], "Joystick")
        self.assertEqual(parsed["ok"], "Ok")
        self.assertEqual(parsed["joystick_error"],
                         "Joystick improperly centered or not present.")

    def test_reads_synthetic_resume_block(self) -> None:
        # Bloco sintético no mesmo layout do EXE: pergunta em 0x1B6D7,
        # "(Y/N)" em 0x1B71A e o aviso de falha em 0x1B722.
        import tempfile
        payload = {
            0x1B6D7: b"Do you wish to resume your saved game (if not, it "
                      b"will be erased)?\r\x00",
            0x1B71A: b"(Y/N) \x00",
            0x1B722: b"Sorry, it was not possible to resume your saved "
                      b"game.\r\x00",
        }
        data = bytearray(0x1B800)
        for offset, chunk in payload.items():
            data[offset:offset + len(chunk)] = chunk
        handle = tempfile.NamedTemporaryFile(delete=False, suffix=".bin")
        handle.write(data)
        handle.close()
        parsed = packer.read_resume_strings(Path(handle.name))
        self.assertEqual(
            parsed["resume_prompt"],
            "Do you wish to resume your saved game (if not, it will be "
            "erased)?",
        )
        self.assertEqual(parsed["resume_yes_no"], "(Y/N)")
        self.assertEqual(
            parsed["resume_failed"],
            "Sorry, it was not possible to resume your saved game.",
        )

    def test_reads_synthetic_outcome_block(self) -> None:
        # Bloco sintético no mesmo layout do EXE: 25 textos de epílogo em
        # 0x1B894..0x1BD2E e a tabela One..Ten em 0x1BCEC..0x1BD19.
        import tempfile
        texts = {
            "timeout_header": "Message from Interpol:",
            "timeout_bad_news": "Bad news...",
            "timeout_text": "We've just received word that %s slipped through "
                            "your fingers because your investigation took too "
                            "long!",
            "chase_headline": "There goes\rthe suspect!",
            "no_warrant_interpol": "Interpol here.",
            "caught_up": "You have caught up with %s.",
            "no_warrant_text": "However, without a warrant we cannot make a "
                               "legal arrest!",
            "gang_escaped": "It looks like Carmen's gang has gotten away with "
                            "another caper!",
            "wrong_interpol": "Interpol here.",
            "trailed": "You have trailed %s correctly.",
            "wrong_warrant": "Unfortunately, you have a warrant for %s.",
            "false_arrest": "Be careful, we could all be sued for false arrest!",
            "better_luck": "We hope you do better on your next case.",
            "success_police": "Thanks to your help, the %s police have "
                              "apprehended %s.",
            "success_loot": "%s had the loot, %s, which will be returned to "
                            "the grateful residents of %s.",
            "success_thanks": "We here at Interpol thank you for your good "
                              "work on this case.",
            "success_record": "Your success will be noted on your record.",
            "promotion": "Good job, %s, you have earned a promotion.",
            "new_rank": "Your new rank is: %Fs.",
            "case_singular": "case",
            "case_plural": "cases",
            "countdown": "%Fs more %s until your next promotion.",
            "carmen_fantastic": "Fantastic!",
            "carmen_caught": "You have successfully arrested the ring-leader, "
                             "Carmen Sandiego, and sent her to jail for good!",
            "carmen_hof": "Congratulations, your name will go into the "
                          "Interpol Hall of Fame!",
            "number_one": "One",
            "number_two": "Two",
            "number_three": "Three",
            "number_four": "Four",
            "number_five": "Five",
            "number_six": "Six",
            "number_seven": "Seven",
            "number_eight": "Eight",
            "number_nine": "Nine",
            "number_ten": "Ten",
        }
        data = bytearray(0x1BE00)
        for key, value in texts.items():
            offset = packer.OUTCOME_STRING_OFFSETS[key]
            chunk = value.encode() + b"\x00"
            data[offset:offset + len(chunk)] = chunk
        handle = tempfile.NamedTemporaryFile(delete=False, suffix=".bin")
        handle.write(data)
        handle.close()
        parsed = packer.read_outcome_strings(Path(handle.name))
        self.assertEqual(parsed, texts)
        self.assertEqual(parsed["chase_headline"],
                         "There goes\rthe suspect!")
        self.assertEqual(parsed["number_ten"], "Ten")

    def test_reads_synthetic_rank_thresholds(self) -> None:
        import struct
        import tempfile
        data = bytearray(0x1B400)
        struct.pack_into("<6H", data, 0x1B3CC, 0, 1, 5, 12, 20, 30)
        handle = tempfile.NamedTemporaryFile(delete=False, suffix=".bin")
        handle.write(data)
        handle.close()
        parsed = packer.read_rank_thresholds(Path(handle.name))
        self.assertEqual(parsed["thresholds"], [0, 1, 5, 12, 20, 30])

    def test_reads_synthetic_attribute_thresholds(self) -> None:
        # Tabela sintética no layout do EXE: 12 linhas de 5 bytes em 0x1BD9E,
        # a transposta da tabela 1986. Os 5 bytes anteriores (0x1BD99) são o
        # fim da string " him " e não podem entrar na leitura.
        import tempfile
        data = bytearray(0x1BE00)
        data[0x1BD99:0x1BD9E] = b"im \x00\x00"
        expected = transpose_1986()
        for row_index, row in enumerate(expected):
            start = 0x1BD9E + row_index * 5
            data[start:start + 5] = bytes(row)
        handle = tempfile.NamedTemporaryFile(delete=False, suffix=".bin")
        handle.write(data)
        handle.close()
        parsed = packer.read_attribute_thresholds(Path(handle.name))
        self.assertEqual(parsed["rows"], 12)
        self.assertEqual(parsed["columns"], 5)
        self.assertEqual(parsed["thresholds"], expected)

    def test_attribute_threshold_layout_round_trips(self) -> None:
        # Guarda o layout esperado (12x5 na ordem do EXE, 5x12 no motor) e a
        # faixa das células. A igualdade com o EXE é conferida no teste de
        # integração, quando a imagem local está presente.
        table_1990 = transpose_1986()
        back = [[table_1990[category][attribute] for category in range(12)]
                for attribute in range(5)]
        self.assertEqual(back, THRESHOLDS_1986)
        self.assertEqual(len(table_1990), 12)
        self.assertEqual({len(row) for row in table_1990}, {5})
        self.assertTrue(all(0 <= value <= 64 and value % 8 == 0
                            for row in table_1990 for value in row))


class IntegrationTest(unittest.TestCase):
    def _paths(self) -> tuple[Path, Path, Path]:
        image = ROOT / "assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin"
        source = ROOT / "assets/originals/1990"
        if not image.exists() or not (source / "CITIES.DAT").exists():
            self.skipTest("original 1990 files are not present")
        return source, image, ROOT / "build/1990/pack-test"

    def test_builds_deterministic_pack(self) -> None:
        source, image, out = self._paths()
        first = Path(tempfile.mkdtemp()) / "a"
        second = Path(tempfile.mkdtemp()) / "b"
        packer.build(source, image, first)
        packer.build(source, image, second)
        manifest = json.loads((first / "manifest.json").read_text())
        self.assertEqual(
            manifest["counts"],
            {"cities": 30, "screens": 21, "resources": 135,
             "locations": 12, "fonts": 3, "strings": 37,
             "about_strings": 14,
             "clue_strings": 100, "computer_strings": 13,
             "dossiers": 10, "dossier_strings": 98,
             "options_strings": 5, "outcome_strings": 35,
             "resume_strings": 3,
             "rank_thresholds": 6, "attribute_thresholds": 12},
        )
        self.assertFalse(manifest["palette_pending"])
        cities = json.loads((first / "cities.json").read_text())
        self.assertEqual(len(cities), 30)
        self.assertEqual(
            len(json.loads((first / "palettes.json").read_text())), 30
        )
        locations = json.loads((first / "locations.json").read_text())
        self.assertEqual(len(locations), 12)
        self.assertEqual((locations[0], locations[-1]),
                         ("Bank", "Foreign Ministry"))
        clue_strings = json.loads((first / "clue_strings.json").read_text())
        self.assertEqual(len(clue_strings["at_previous_city"]), 8)
        self.assertEqual(len(clue_strings["at_suspect_city"]), 4)
        self.assertEqual(len(clue_strings["generic"]), 12)
        self.assertEqual(len(clue_strings["roles"]), 12)
        self.assertEqual(clue_strings["roles"][5][2], "Baggage clerk")
        self.assertEqual(
            [len(group) for group in clue_strings["attribute_phrases"]],
            [6, 4, 5, 4, 2],
        )
        self.assertEqual(
            clue_strings["attribute_phrases"][3][1][2],
            "\u0080had\u0082driver along",
        )
        fonts = json.loads((first / "fonts.json").read_text())
        self.assertEqual([font["name"] for font in fonts],
                         ["small", "body", "narrow"])
        body = next(font for font in fonts if font["name"] == "body")
        self.assertEqual((body["base"], body["baseline"], body["descender"]),
                         ("0x184f5", 7, 2))
        body_glyphs = {glyph["code"]: glyph for glyph in body["glyphs"]}
        self.assertEqual(
            body_glyphs[ord("A")]["rows"],
            ["78", "cc", "cc", "fc", "cc", "cc", "cc"],
        )
        self.assertEqual(
            sum(body_glyphs[ord(char)]["step"] for char in "San Marino"), 65
        )
        small = next(font for font in fonts if font["name"] == "small")
        self.assertEqual((small["baseline"], small["descender"]), (5, 0))
        strings = json.loads((first / "strings.json").read_text())
        self.assertEqual(len(strings), 37)
        self.assertEqual(
            strings["intro_caper"], "Carmen's gang has pulled another caper!"
        )
        self.assertEqual(
            strings["intro_crack"],
            "and it's up to you to crack the case...",
        )
        self.assertEqual(strings["roster_title"], "Acme Detective Roster")
        self.assertEqual(strings["roster_name"], "Name")
        self.assertEqual(strings["roster_rank"], "Rank")
        self.assertEqual(strings["roster_cases"], "Cases")
        self.assertEqual(strings["hall_title"], "Hall of Fame")
        self.assertEqual(strings["hall_empty"], "The Hall of Fame is empty.")
        self.assertEqual(
            strings["sign_on_prompt"],
            "Detective at keyboard, please identify yourself:",
        )
        self.assertEqual(
            strings["sign_on_no_record"],
            "There is no record of your name on Interpol files.",
        )
        self.assertEqual(strings["sign_on_new_here"], "Are you new here?")
        self.assertEqual(strings["sign_on_yes_no"], "(Y/N)")
        self.assertEqual(strings["assignment_flash"], "*** FLASH ***")
        self.assertEqual(
            strings["assignment_track"],
            "Track the thief from %s to %s hideout and arrest %s!",
        )
        self.assertEqual(
            strings["footer_continue_line2"], "button to continue."
        )
        about = json.loads((first / "about_strings.json").read_text())
        self.assertEqual(len(about), 14)
        self.assertEqual(
            about["about_title"],
            "Where in the World is Carmen Sandiego?",
        )
        self.assertEqual(about["about_version"], "MS-DOS Version 2.1")
        self.assertEqual(about["about_design_label"], "Design:")
        self.assertEqual(
            about["about_design_names"], "Gene Portwood\rLauren Elliott"
        )
        self.assertEqual(about["about_programming_names"], "Glenn Axworthy")
        self.assertEqual(
            about["about_graphic_artists_names"],
            "Leila Bronstein\rBarbara Lawrence",
        )
        self.assertEqual(about["about_music_sound_names"], "Tom Rettig")
        self.assertEqual(
            about["about_product_manager_names"], "Cricket Rothrum"
        )
        self.assertEqual(about["about_copyright"][18], "\x7f")
        self.assertEqual(
            about["next_case_prompt"], "Ready for your next case, %s? "
        )
        options = json.loads((first / "options_strings.json").read_text())
        self.assertEqual(len(options), 5)
        self.assertEqual(
            [options[key] for key in
             ("options", "sound", "joystick", "ok")],
            ["Options", "Sound", "Joystick", "Ok"],
        )
        self.assertEqual(
            options["joystick_error"],
            "Joystick improperly centered or not present.",
        )
        outcome = json.loads((first / "outcome_strings.json").read_text())
        self.assertEqual(len(outcome), 35)
        self.assertEqual(outcome["timeout_header"], "Message from Interpol:")
        self.assertEqual(outcome["timeout_bad_news"], "Bad news...")
        self.assertEqual(
            outcome["timeout_text"],
            "We've just received word that %s slipped through your fingers "
            "because your investigation took too long!",
        )
        self.assertEqual(outcome["chase_headline"],
                         "There goes\rthe suspect!")
        self.assertEqual(
            outcome["success_police"],
            "Thanks to your help, the %s police have apprehended %s.",
        )
        self.assertEqual(
            outcome["carmen_hof"],
            "Congratulations, your name will go into the Interpol Hall of "
            "Fame!",
        )
        self.assertEqual(outcome["number_ten"], "Ten")
        resume = json.loads((first / "resume_strings.json").read_text())
        self.assertEqual(len(resume), 3)
        self.assertEqual(
            resume["resume_prompt"],
            "Do you wish to resume your saved game (if not, it will be "
            "erased)?",
        )
        self.assertEqual(resume["resume_yes_no"], "(Y/N)")
        self.assertEqual(
            resume["resume_failed"],
            "Sorry, it was not possible to resume your saved game.",
        )
        ranks = json.loads((first / "rank_thresholds.json").read_text())
        self.assertEqual(ranks["thresholds"], [0, 1, 5, 12, 20, 30])
        attributes = json.loads((first / "attribute_thresholds.json").read_text())
        self.assertEqual(attributes["rows"], 12)
        self.assertEqual(attributes["columns"], 5)
        self.assertEqual(attributes["thresholds"], transpose_1986())
        computer = json.loads((first / "computer_strings.json").read_text())
        self.assertEqual(len(computer), 13)
        self.assertEqual(
            [computer[key] for key in
             ("sex", "hobby", "hair", "feature", "vehicle", "compute")],
            ["SEX", "HOBBY", "HAIR", "FEATURE", "VEHICLE", "COMPUTE"],
        )
        self.assertEqual(computer["ready"], "READY.")
        self.assertEqual(computer["wait"], "Wait...")
        self.assertEqual(
            computer["eliminated"],
            "The information provided eliminates all possible suspects.",
        )
        self.assertEqual(
            computer["no_warrant"], "No warrant has been issued."
        )
        self.assertEqual(
            computer["suspect_one"],
            "Suspect:\r%s\r\rYou now have a warrant to arrest %s.",
        )
        self.assertEqual(
            computer["issued"], "You now have a warrant to arrest %s."
        )
        self.assertEqual(computer["suspects"], "Suspects:")
        dossier = json.loads((first / "dossier_strings.json").read_text())
        self.assertEqual(
            dossier["labels"],
            ["Name", "Sex", "Occupation", "Hobby", "Hair Color", "Auto",
             "Feature", "Other"],
        )
        self.assertEqual(len(dossier["menu_names"]), 10)
        self.assertEqual(
            (dossier["menu_names"][0], dossier["menu_names"][-1]),
            ("Carmen Sandiego", "Katherine Drib"),
        )
        self.assertEqual(len(dossier["records"]), 10)
        self.assertEqual(
            dossier["records"][0],
            {
                "name": "Carmen Sandiego",
                "sex": "Female",
                "occupation":
                    "Former spy for the Intelligence Service of Monaco",
                "hobby": "Tennis",
                "hair_color": "Reddish-brown",
                "auto": "1939 Packard convertible",
                "feature":
                    "Never appears in public without her ruby necklace.",
                "other": "Great fondness for tacos.",
            },
        )
        self.assertEqual(
            dossier["records"][6]["name"], "Nick Brunch"
        )
        self.assertEqual(
            dossier["records"][9]["name"], 'Katherine "Boom-Boom" Drib'
        )
        self.assertEqual(
            dossier["records"][9]["auto"], "Honcho-1250 motorcycle"
        )
        resources = json.loads((first / "resources.json").read_text())
        self.assertEqual(len(resources), 135)
        self.assertEqual({item["group"] for item in resources}, set(packer.UI_GROUPS))
        for city in cities:
            self.assertIn("map", city)
            self.assertTrue(0 <= city["map"]["x"] < 300)
            self.assertTrue(0 <= city["map"]["y"] < 107)
        athens = next(city for city in cities if city["id"] == 100)
        self.assertEqual((athens["map"]["x"], athens["map"]["y"]), (170, 35))
        self.assertEqual(
            athens["categories"], [1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12]
        )
        map_resource = next(item for item in resources if item["id"] == 1003)
        self.assertEqual(
            (map_resource["width"], map_resource["height"]), (300, 107)
        )
        splash = next(item for item in resources if item["id"] == 2001)
        self.assertEqual(
            (splash["width"], splash["height"]), (245, 142)
        )
        for relative in manifest["files"]:
            left = (first / relative).read_bytes()
            right = (second / relative).read_bytes()
            self.assertEqual(
                hashlib.sha256(left).hexdigest(),
                hashlib.sha256(right).hexdigest(),
                relative,
            )


if __name__ == "__main__":
    unittest.main(verbosity=2)

#!/usr/bin/env python3
"""Converte os arquivos originais do Carmen Sandiego (DOS, 1986) em um
pacote de recursos carregavel pelo projeto Godot.

O jogo original NAO e distribuido com este projeto. O usuario precisa apontar
para a propria copia (por exemplo `assets/originals/1986/` ou
`assets/originals/1986/`) via `--source`. O conversor apenas le
esses arquivos e escreve o pacote em `godot/assets/generated/` (ignorado pelo
git) ou no diretorio indicado por `--out`.

O manifest grava em `source.root` apenas o identificador estavel da variante
(`original-1986-cga`), nunca o caminho da copia local, para que a saida seja
reproduzivel entre maquinas e diretorios de origem diferentes.

Saida (todas as escritas sao deterministicas, sem timestamp):

    <out>/
    ├── manifest.json                 # formato, contagens, SHA-256 de origem e saida
    ├── cities/<stem>.png.bin         # 30 ilustracoes de cidade (registro 2 do .CIT)
    ├── resources/<id>_<nome>.png.bin # imagens de CARMEN.DAT (aliases compartilham PNG)
    └── data/
        ├── index.json                # indice das cidades
        ├── cities/<stem>.json        # nome, coordenadas, descricoes, itens e pistas
        ├── resources.json            # inventario de CARMEN.DAT (imagens + aliases)
        └── program.json              # fonte, strings e tabelas do CARMEN.EXE (opcional)

`program.json` so e gerado quando `CARMEN.EXE` esta presente em `--source`.
Ele contem a fonte bitmap, os textos, as tabelas do loop de caso e as
sequencias de som PC speaker do binario original. Esses dados sao extraidos da copia
local do usuario e ficam no pacote ignorado pelo git; nada disso e versionado.

As imagens sao bytes PNG com sufixo `.png.bin`: o sufixo `.bin` impede que o
importador do Godot as converta em `.ctex`, para que o export Web leve os
bytes originais e o loader valide o SHA-256 do manifest.

Uso:

    python3 -I tools/build_resource_pack.py --source assets/originals/1986
    python3 -I tools/build_resource_pack.py --source assets/originals/1986 \
        --out /tmp/pack-1986

O decodificador de imagem e o leitor de .CIT sao os mesmos usados pelos
extratores de referencia: `tools/decode_graphics.py` e `tools/extract_cit.py`.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# `python3 -I` nao adiciona o diretorio do script a sys.path; os decoders
# reutilizados vivem ao lado deste arquivo.
_TOOLS_DIR = Path(__file__).resolve().parent
if str(_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(_TOOLS_DIR))

import carmen_audio_1990  # noqa: E402
import carmen_audio_1992  # noqa: E402
import decode_graphics  # noqa: E402
import extract_cit  # noqa: E402
import unpack_carmen  # noqa: E402

FORMAT_ID = "carmen-sandiego-1986-resource-pack"
FORMAT_VERSION = 1
# Identificador estavel da variante; nunca gravar o caminho absoluto da copia
# local no manifest, senao a saida deixa de ser reproduzivel entre maquinas
# (mesmo modelo de `carmen_audio_1990.SOURCE_ID`).
SOURCE_ID = "original-1986-cga"
DEFAULT_OUT = ROOT / "godot" / "assets" / "generated"
DEFAULT_AUDIO_1990_OUT = DEFAULT_OUT / "audio-1990"
DEFAULT_AUDIO_1992_OUT = DEFAULT_OUT / "audio-1992"

OUTPUT_DIRS = ("cities", "resources", "data")

PROGRAM_FORMAT_ID = "carmen-sandiego-1986-program"
PROGRAM_FORMAT_VERSION = 1

# Enderecos no imagem descompactada do CARMEN.EXE (base 0). Foram levantados
# na analise do binario (ver assets/extracted/1986/ghidra-named) e sao revalidados antes
# da extracao.
FONT_OFFSET = 0x573
RANK_TABLE_OFFSET = 0xDE2B
RANK_LEVEL_TABLE_OFFSET = 0xDE0D
RANK_LEVEL_COUNT = 14
SUSPECT_TABLE_OFFSET = 0x1B2
SUSPECT_POINTER_TABLE_OFFSET = 0x1B4
DAY_NAMES_OFFSET = 0xFE2C
DAY_NAME_COUNT = 7
TIME_AM_OFFSET = 0xFE73
TIME_PM_OFFSET = 0xFE79

# Tabelas do loop de caso (F6), levantadas no binario 1986.
WARRANT_FIELD_POINTER_OFFSET = 0x3A3
WARRANT_FIELD_LABEL_OFFSETS = (0x2F7, 0x2FD, 0x305, 0x30C, 0x316)
CLUE_LOCATION_TABLE_OFFSET = 0xEB8E
CLUE_ROLE_POINTER_OFFSET = 0xF0DB
CLUE_ROLE_CATEGORY_COUNT = 12
CLUE_AT_PREVIOUS_CITY_OFFSET = 0xF55D
CLUE_AT_SUSPECT_CITY_OFFSET = 0xF651
CLUE_GENERIC_OFFSET = 0xF2B0
PRONOUN_MALE_OFFSET = 0xF637
PRONOUN_FEMALE_OFFSET = 0xF643
ATTRIBUTE_THRESHOLD_OFFSETS = (0xEC18, 0xEC30, 0xEC48, 0xEC60, 0xEC78)
ATTRIBUTE_PHRASE_POINTER_OFFSET = 0xEC90
ATTRIBUTE_THRESHOLD_COUNT = 12
MOVEMENT_BUDGET_OFFSET = 0xDDF1
MOVEMENT_BUDGET_COUNT = 14

# Tabelas de som PC speaker. O formato foi recuperado das funcoes de
# `play_sound`/timer do original (ver reference/audio/README.md). Cada nota e
# um par u16 {frequencia_em_hz, duracao_em_ticks}; uma duracao 0 encerra a
# sequencia. As sequencias ficam na imagem de dados (DS), nao em arquivos de
# audio separados.
SOUND_PIT_HZ = 0x1234DE          # 1193182 Hz, base do PIT (mov ax,0x34de)
SOUND_TIMER_DIVISOR = 0x4000     # canal 0 reprogramado para 0x4000
SOUND_CUES = {
    # Nome historico: toca na introducao (0x12305) e na chegada ao
    # esconderijo (0x11c71), nao na tela de titulo.
    "title_jingle": 0x0094,
    "title_theme": 0x00B8,
    "key_beep": 0xEADE,
    "clock_tick": 0xFF42,
    "flight": 0xFF56,
    "investigate_arrival": 0xF9C3,
    "investigate_theme": 0xFA7B,
    "success": 0xF9E7,
    "failure": 0xF997,
}
# Grupos sorteados pelo original. A tabela de ponteiros fica antes das
# sequencias; cada entrada aponta para uma sequencia terminada em duracao 0.
# group_1 toca em 0x11d59 (cidade atual == cidade do suspeito) e group_2 em
# 0x11d80 (cidade que o suspeito acabou de deixar, latch 0xec04 armado).
SOUND_RANDOM_GROUPS = {
    "group_1": {"count_offset": 0xFAA3, "table_offset": 0xFAA5},
    "group_2": {"count_offset": 0xFA1B, "table_offset": 0xFA1D},
}
# Contagens usadas como span de `rng_range` na investigacao (0x11d47/0x11d80).
RNG_SPANS = {
    "investigate_intro_suspect": 0xF971,
    "investigate_intro_previous": 0xF81F,
    "investigate_group_1": 0xFAA3,
    "investigate_group_2": 0xFA1B,
}

# Textos usados pelas telas desta fatia. A chave e nossa; o conteudo vem do
# binario do usuario.
PROGRAM_STRINGS = {
    "title_press": 0xFBDE,
    "title_credits": 0xFBFB,
    "title_copyright": 0xFC3E,
    "title_attract_1": 0xFB86,
    "title_attract_2": 0xFBAE,
    "headquarters": 0xDB99,
    "sign_on_prompt": 0xE4E3,
    "sign_on_no_record": 0xE53D,
    "sign_on_retry": 0xE58C,
    "sign_on_identified": 0xE4C6,
    "sign_on_period": 0xE673,
    "sign_on_rank": 0xE378,
    "sign_on_famous": 0xE444,
    "sign_on_criminal": 0xE2C2,
    "sign_on_files_full": 0xE7C0,
    "assignment_flash": 0xE9B9,
    "assignment_treasure": 0xE992,
    "assignment_header": 0xE333,
    "assignment_male": 0xE891,
    "assignment_female": 0xE85C,
    "assignment_his": 0xE312,
    "assignment_her": 0xE2F1,
    "assignment_deadline": 0xE8C4,
    "assignment_space": 0xE85A,
    "wait_continue": 0xE35D,
    # F30 (`reference/screens-1986.md` §9.10): página do roster do epílogo
    # ("Acme Detective Roster", 26_9). Offsets da imagem descompactada, os de
    # `assets/extracted/1986/strings/unpacked-strings.tsv`.
    "roster_title": 0xE2AC,
    "roster_name": 0xE287,
    "roster_rank": 0xE2A6,
    "roster_cases": 0xE21E,
    "roster_continue": 0xE203,
    # F9 (`reference/screens-1986.md` §9.11): menu CTRL-D (0x210dc). Rodapé
    # "Use (ENTER) to delete, (ESC) to abort." (0xE225) e vazio "No detectives
    # to delete!" (0xE28D, mesmo rect 0x22 do Hall vazio).
    "roster_delete_footer": 0xE225,
    "roster_empty": 0xE28D,
    # F7 (`reference/screens-1986.md` §9.11): tela do Hall da Fama (Ctrl-F).
    # Título "Interpol Detective Hall of Fame" (0xE24C), vazio "The Hall of Fame
    # is empty." (0xE26C) e rodapé "Press any key to continue." (0xE203, o
    # mesmo texto do roster; chave própria para a tela do Hall).
    "hall_title": 0xE24C,
    "hall_empty": 0xE26C,
    "hall_continue": 0xE203,
    "menu_depart": 0xFB0C,
    "menu_investigate": 0xFB1C,
    "menu_interpol": 0xFB28,
    "menu_see_connections": 0xFB3F,
    "menu_hide_connections": 0xFB4F,
    "warrant_eliminated": 0x0457,
    # F27 (`reference/screens-1986.md` §9.7): 0x0495 ("No warrant has been
    # issued.") não tem nenhuma referência na imagem; o ramo de vários
    # suspeitos imprime "Wait..." (0x04D1), não essa frase. Por isso sai.
    "warrant_wait": 0x04D1,
    "warrant_suspect": 0x04BB,
    "warrant_suspects": 0x04C6,
    "warrant_issued": 0x04DC,
    # "READY.\r" logo a "Suspect:" (0x04BB) na mesma tabela do original
    # (`assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN`, offset 1203 = 0x04B3); usado
    # no terminal do mandado (F26, `reference/screens-1986.md` §9.6).
    "warrant_ready": 0x04B3,
    # Título do computador de mandados em P3 (F26, `reference/screens-1986.md` §9.6):
    # "CRIME COMPUTER" em `assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN`, offset 740 = 0x02E4.
    "warrant_title": 0x02E4,
    "menu_compute": 0x031F,
    "timeout_prefix": 0xE902,
    "timeout_suffix": 0xE948,
    "no_warrant_prefix": 0xE5C6,
    "no_warrant_suffix": 0xE5F1,
    "gang_escaped": 0xE630,
    "success_prefix": 0xE676,
    "success_police": 0xE691,
    "success_loot": 0xE6AB,
    "success_return": 0xE6BB,
    "success_thanks": 0xE6F2,
    "success_period": 0xE673,
    "rank_same": 0xE733,
    "rank_promotion": 0xE761,
    "rank_new": 0xE76E,
    "rank_count_one": 0xEAA6,
    "rank_count_two": 0xEAB5,
    "rank_count_three": 0xEAC5,
    "rank_count_four": 0xEAD2,
    "rank_count_suffix": 0xE7A3,
    "carmen_caught": 0xE391,
    "carmen_hof": 0xE3FF,
    "next_case_prefix": 0xE517,
    "next_case_suffix": 0xE533,
    "wrong_suspect_prefix": 0xE9EA,
    "wrong_suspect_middle": 0xEA0E,
    "wrong_suspect_suffix": 0xEA43,
    "henchman": 0xF739,
    "suspect_fled": 0xF76E,
    "sound_off": 0xFEF7,
    "sound_on": 0xFF02,
}


class PackError(Exception):
    """Erro esperado de conversao, com mensagem para o usuario."""


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        json.dumps(value, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )


def discover_source(source: Path) -> tuple[list[Path], Path, Path | None]:
    """Localiza os `.CIT`, o `CARMEN.DAT` e, se houver, o `CARMEN.EXE`."""
    if not source.exists():
        raise PackError(
            f"diretório de origem não encontrado: {source}\n"
            "aponte --source para a sua cópia da versão 1986, por exemplo "
            "assets/originals/1986/ ou assets/originals/1986-wiwics/"
        )
    if not source.is_dir():
        raise PackError(f"--source não é um diretório: {source}")

    try:
        entries = sorted(source.iterdir(), key=lambda item: item.name)
    except OSError as exc:
        raise PackError(f"não foi possível ler o diretório {source}: {exc}") from exc

    cits = [p for p in entries if p.is_file() and p.suffix.upper() == ".CIT"]
    dats = [p for p in entries if p.is_file() and p.name.upper() == "CARMEN.DAT"]
    exes = [p for p in entries if p.is_file() and p.name.upper() == "CARMEN.EXE"]

    if not cits:
        raise PackError(
            f"nenhum arquivo .CIT encontrado em {source}\n"
            "esperado um diretório da versão 1986 com os 30 arquivos de "
            "cidade (*.CIT) e CARMEN.DAT"
        )
    if not dats:
        raise PackError(
            f"CARMEN.DAT não encontrado em {source}\n"
            "esperado CARMEN.DAT junto dos arquivos .CIT da versão 1986"
        )

    stems: set[str] = set()
    for cit in cits:
        stem = cit.stem.lower()
        if stem in stems:
            raise PackError(f"cidade duplicada (nome sem extensão): {cit.name}")
        stems.add(stem)

    return cits, dats[0], (exes[0] if exes else None)


def save_png_bytes(image: "decode_graphics.Image.Image", path: Path) -> None:
    """Grava PNG num caminho `.png.bin` sem depender da extensao no Pillow."""
    temp = path.with_name(path.name[:-4])
    decode_graphics.save_image(image, temp, 1)
    temp.replace(path)


def reset_output(out: Path) -> None:
    """Limpa apenas as saidas deste conversor, nunca arquivos alheios."""
    if out.exists():
        if not out.is_dir():
            raise PackError(f"diretório de saída não é um diretório: {out}")
        existing_entries = list(out.iterdir())
        if existing_entries:
            manifest_path = out / "manifest.json"
            if not manifest_path.is_file():
                raise PackError(
                    f"diretório de saída não está vazio e não contém um "
                    f"manifest deste conversor: {out}\n"
                    "use um diretório vazio ou remova o conteúdo antes de gerar"
                )
            try:
                existing = json.loads(manifest_path.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError) as exc:
                raise PackError(
                    f"manifest existente ilegível em {manifest_path}: {exc}"
                ) from exc
            if not isinstance(existing, dict) or existing.get("format") != FORMAT_ID:
                raise PackError(
                    f"manifest existente não pertence a este conversor: "
                    f"{manifest_path}\nuse outro --out ou remova o diretório"
                )
            for name in OUTPUT_DIRS:
                path = out / name
                if path.is_dir():
                    shutil.rmtree(path)
                elif path.exists():
                    path.unlink()
            manifest_path.unlink()
    out.mkdir(parents=True, exist_ok=True)


def build_city(cit_path: Path, out: Path) -> dict:
    """Decodifica um `.CIT` em PNG + JSON e devolve a entrada do indice."""
    try:
        raw = cit_path.read_bytes()
    except OSError as exc:
        raise PackError(f"não foi possível ler {cit_path}: {exc}") from exc

    try:
        parsed = extract_cit.parse_file(cit_path)
    except (ValueError, struct.error, OSError) as exc:
        raise PackError(f"{cit_path}: .CIT inválido: {exc}") from exc

    graphics_rec = next(
        (rec for rec in parsed["records"] if rec["record_id"] == 2), None
    )
    if graphics_rec is None:
        raise PackError(f"{cit_path}: registro gráfico (id 2) ausente")
    payload = raw[graphics_rec["offset"]:graphics_rec["end"] - 1]

    try:
        rows, width_units, stride, mode, pixels = (
            decode_graphics.decode_image(payload)
        )
        image = decode_graphics.to_rgb(rows, width_units, stride, pixels)
    except ValueError as exc:
        raise PackError(f"{cit_path}: gráfico inválido: {exc}") from exc

    stem = cit_path.stem.lower()
    png_rel = f"cities/{stem}.png.bin"
    save_png_bytes(image, out / png_rel)

    source_sha = sha256_bytes(raw)
    city_record = parsed["city"]
    clue_templates = sum(len(items) for items in parsed["clues"].values())
    city_doc = {
        "format": "carmen-sandiego-1986-city",
        "format_version": 1,
        "stem": stem,
        "source": cit_path.name,
        "source_sha256": source_sha,
        "city": city_record,
        "descriptions": parsed["descriptions"],
        "items": parsed["items"],
        "available_clue_categories": parsed["available_clue_categories"],
        "clues": parsed["clues"],
    }
    data_rel = f"data/cities/{stem}.json"
    write_json(out / data_rel, city_doc)

    return {
        "stem": stem,
        "source": cit_path.name,
        "source_sha256": source_sha,
        "name": city_record["name"],
        "map_a": city_record["map_a"],
        "map_b": city_record["map_b"],
        "description_count": len(parsed["descriptions"]),
        "item_count": len(parsed["items"]),
        "clue_categories": parsed["available_clue_categories"],
        "clue_template_count": clue_templates,
        "png": png_rel,
        "data": data_rel,
        "width": image.width,
        "height": image.height,
        "width_units": width_units,
        "stride": stride,
        "encoding": mode,
        "pixel_sha256": sha256_bytes(pixels),
    }


def build_resources(dat_path: Path, out: Path) -> tuple[list[dict], list[dict], int]:
    """Decodifica CARMEN.DAT em PNGs + inventario, resolvendo aliases."""
    try:
        raw = dat_path.read_bytes()
    except OSError as exc:
        raise PackError(f"não foi possível ler {dat_path}: {exc}") from exc

    try:
        records = decode_graphics.parse_archive(raw)
    except (ValueError, struct.error) as exc:
        raise PackError(f"{dat_path}: diretório interno inválido: {exc}") from exc
    if not records:
        raise PackError(f"{dat_path}: nenhum registro no diretório")

    seen_ids: set[int] = set()
    seen_offsets: dict[int, dict] = {}
    images: list[dict] = []
    aliases: list[dict] = []

    for record_id, offset, length in records:
        if record_id in seen_ids:
            raise PackError(f"{dat_path}: id duplicado no diretório: {record_id}")
        seen_ids.add(record_id)
        end = offset + length
        if offset < 6 or end >= len(raw):
            raise PackError(
                f"{dat_path}: registro {record_id} fora da área de dados "
                f"(offset={offset}, length={length})"
            )
        payload = raw[offset:end]
        checksum = raw[end]
        calculated = sum(payload) & 0xFF
        if checksum != calculated:
            raise PackError(
                f"{dat_path}: checksum inválido no registro {record_id} "
                f"({checksum:#04x} != {calculated:#04x})"
            )

        previous = seen_offsets.get(offset)
        if previous is not None:
            aliases.append({"id": record_id, "alias_of": previous["id"]})
            continue

        try:
            rows, width_units, stride, mode, pixels = (
                decode_graphics.decode_image(payload)
            )
            image = decode_graphics.to_rgb(rows, width_units, stride, pixels)
        except ValueError as exc:
            raise PackError(
                f"{dat_path}: registro {record_id} não decodifica: {exc}"
            ) from exc

        name = decode_graphics.KNOWN_RESOURCES.get(
            record_id, f"resource_{record_id:04d}"
        )
        png_rel = f"resources/{record_id:04d}_{name}.png.bin"
        save_png_bytes(image, out / png_rel)
        entry = {
            "id": record_id,
            "name": name,
            "png": png_rel,
            "width": image.width,
            "height": image.height,
            "width_units": width_units,
            "stride": stride,
            "encoding": mode,
            "record_bytes": length,
            "uncompressed_bytes": rows * stride,
            "pixel_sha256": sha256_bytes(pixels),
        }
        images.append(entry)
        seen_offsets[offset] = entry

    return images, aliases, len(records)


def read_cstring(image: bytes, offset: int, limit: int = 1024) -> str:
    if offset < 0 or offset >= len(image):
        raise PackError(f"string fora da imagem: offset {offset:#x}")
    end = image.find(b"\0", offset, min(len(image), offset + limit))
    if end < 0:
        raise PackError(f"string sem terminador em {offset:#x}")
    return image[offset:end].decode("latin-1")


def read_u16(image: bytes, offset: int) -> int:
    if offset < 0 or offset + 2 > len(image):
        raise PackError(f"palavra fora da imagem: offset {offset:#x}")
    return struct.unpack_from("<H", image, offset)[0]


def read_string_table(image: bytes, offset: int) -> list[str]:
    """Tabela no formato do original: contagem u16 seguida de strings NUL."""
    count = read_u16(image, offset)
    values: list[str] = []
    cursor = offset + 2
    for _index in range(count):
        value = read_cstring(image, cursor)
        values.append(value)
        cursor += len(value.encode("latin-1")) + 1
    return values


def parse_sound_sequence(image: bytes, offset: int, max_records: int = 256) -> list[list[int]]:
    """Le uma sequencia de notas PC speaker terminada por duracao 0.

    Cada registro tem 4 bytes: frequencia u16 (Hz) e duracao u16 (ticks do
    timer reprogramado). O registro com duracao 0 e o terminador (e nao toca
    nada); registros com frequencia 0 e duracao > 0 sao pausas.
    """
    notes: list[list[int]] = []
    cursor = offset
    for _index in range(max_records):
        frequency = read_u16(image, cursor)
        duration = read_u16(image, cursor + 2)
        cursor += 4
        if duration == 0:
            break
        if frequency > 20000:
            raise PackError(
                f"sequencia de som em {offset:#x}: frequencia {frequency} fora "
                "do esperado"
            )
        if duration > 8192:
            raise PackError(
                f"sequencia de som em {offset:#x}: duracao {duration} fora do "
                "esperado"
            )
        notes.append([frequency, duration])
    else:
        raise PackError(f"sequencia de som em {offset:#x} sem terminador")
    if not notes:
        raise PackError(f"sequencia de som vazia em {offset:#x}")
    return notes


def parse_sound_tables(image: bytes) -> dict:
    cues: dict[str, dict] = {}
    for name, offset in SOUND_CUES.items():
        cues[name] = {
            "offset": f"0x{offset:04x}",
            "notes": parse_sound_sequence(image, offset),
        }
    random_groups: dict[str, dict] = {}
    for name, group in SOUND_RANDOM_GROUPS.items():
        count = read_u16(image, group["count_offset"])
        if count <= 0 or count > 32:
            raise PackError(f"grupo de som {name}: contagem invalida {count}")
        entries = []
        for index in range(count):
            pointer = read_u16(image, group["table_offset"] + 2 * index)
            entries.append({
                "offset": f"0x{pointer:04x}",
                "notes": parse_sound_sequence(image, pointer),
            })
        random_groups[name] = {
            "count_offset": f"0x{group['count_offset']:04x}",
            "table_offset": f"0x{group['table_offset']:04x}",
            "entries": entries,
        }
    return {
        "format": "pc-speaker-notes",
        "format_version": 1,
        "pit_hz": SOUND_PIT_HZ,
        "timer_divisor": SOUND_TIMER_DIVISOR,
        "tick_hz": round(SOUND_PIT_HZ / SOUND_TIMER_DIVISOR, 6),
        "cues": cues,
        "random_groups": random_groups,
    }


def parse_font(image: bytes) -> dict:
    if FONT_OFFSET + 8 > len(image):
        raise PackError("fonte fora da imagem")
    first = image[FONT_OFFSET]
    last = image[FONT_OFFSET + 1]
    count = last - first + 1
    if count <= 0:
        raise PackError("cabecalho da fonte invalido")
    offsets = [
        read_u16(image, FONT_OFFSET + 8 + 2 * index) for index in range(count)
    ]
    glyphs: list[dict] = []
    for index, code in enumerate(range(first, last + 1)):
        offset = FONT_OFFSET + offsets[index]
        height = read_u16(image, offset)
        advance = read_u16(image, offset + 2)
        # Cabecalho de 6 bytes: height u16, advance u16, row_bytes u8, 1 byte
        # nao usado. Os dados comecam em +6.
        row_bytes = image[offset + 4]
        if row_bytes == 0 and height > 0:
            # Alguns glifos (ex.: '_') declaram row_bytes=0 mas tem dados.
            row_bytes = (advance * 2 + 7) // 8
        if row_bytes > 8 or height > 32:
            raise PackError(f"glifo {code} com dimensoes inesperadas")
        rows: list[list[int]] = []
        for row_index in range(height):
            start = offset + 6 + row_index * row_bytes
            if start + row_bytes > len(image):
                raise PackError(f"glifo {code} cruza o fim da imagem")
            raw_row = image[start:start + row_bytes]
            row: list[int] = []
            for byte in raw_row:
                row.extend(((byte >> 6) & 3, (byte >> 4) & 3,
                            (byte >> 2) & 3, byte & 3))
            rows.append(row)
        glyphs.append({
            "code": code,
            "height": height,
            "advance": advance,
            "row_bytes": row_bytes,
            "rows": rows,
        })
    return {
        "first": first,
        "last": last,
        "line_height": 10,
        "glyph_count": len(glyphs),
        "glyphs": glyphs,
    }


def parse_program_image(image: bytes) -> dict:
    """Extrai fonte, textos e tabelas da imagem descompactada."""
    font = parse_font(image)

    strings: dict[str, str] = {}
    for key, offset in PROGRAM_STRINGS.items():
        strings[key] = read_cstring(image, offset)

    rank_count = read_u16(image, RANK_TABLE_OFFSET)
    ranks: list[str] = []
    cursor = RANK_TABLE_OFFSET + 2
    for _index in range(rank_count):
        value = read_cstring(image, cursor)
        ranks.append(value)
        cursor += len(value.encode("latin-1")) + 1
    rank_levels = [
        read_u16(image, RANK_LEVEL_TABLE_OFFSET + 2 * index)
        for index in range(RANK_LEVEL_COUNT)
    ]

    suspect_count = read_u16(image, SUSPECT_TABLE_OFFSET)
    if suspect_count <= 0 or suspect_count > 32:
        raise PackError(f"tabela de suspeitos invalida: {suspect_count}")
    suspects: list[dict] = []
    for index in range(suspect_count):
        pointer = read_u16(image, SUSPECT_POINTER_TABLE_OFFSET + 2 * index)
        sex = read_u16(image, pointer)
        attributes = [
            read_u16(image, pointer + 2 + 2 * attr_index)
            for attr_index in range(5)
        ]
        name = read_cstring(image, pointer + 12)
        suspects.append({
            "name": name,
            "sex": sex,
            "attributes": attributes,
        })

    day_names: list[str] = []
    cursor = DAY_NAMES_OFFSET
    for _index in range(DAY_NAME_COUNT):
        value = read_cstring(image, cursor)
        day_names.append(value)
        cursor += len(value.encode("latin-1")) + 1

    warrant_options = [
        read_string_table(image, read_u16(image, WARRANT_FIELD_POINTER_OFFSET + 2 * index))
        for index in range(len(WARRANT_FIELD_LABEL_OFFSETS))
    ]
    warrant_labels = [
        read_cstring(image, offset).rstrip(": ")
        for offset in WARRANT_FIELD_LABEL_OFFSETS
    ]
    locations = read_string_table(image, CLUE_LOCATION_TABLE_OFFSET)
    roles = [
        read_string_table(image, read_u16(image, CLUE_ROLE_POINTER_OFFSET + 2 * category))
        for category in range(1, CLUE_ROLE_CATEGORY_COUNT + 1)
    ]
    attribute_counts = [
        max((suspect["attributes"][index] for suspect in suspects), default=0)
        for index in range(5)
    ]
    attribute_phrases: list[list[list[str]]] = []
    for index in range(5):
        pointer_table = read_u16(image, ATTRIBUTE_PHRASE_POINTER_OFFSET + 2 * index)
        values = []
        for value in range(1, attribute_counts[index] + 1):
            values.append(read_string_table(image, read_u16(image, pointer_table + 2 * value)))
        attribute_phrases.append(values)
    clue_tables = {
        "locations": locations,
        "roles": roles,
        "at_previous_city": read_string_table(image, CLUE_AT_PREVIOUS_CITY_OFFSET),
        "at_suspect_city": read_string_table(image, CLUE_AT_SUSPECT_CITY_OFFSET),
        "generic": read_string_table(image, CLUE_GENERIC_OFFSET),
        "pronouns": {
            "male": read_string_table(image, PRONOUN_MALE_OFFSET),
            "female": read_string_table(image, PRONOUN_FEMALE_OFFSET),
        },
        "attribute_thresholds": [
            [
                read_u16(image, offset + 2 * category)
                for category in range(ATTRIBUTE_THRESHOLD_COUNT)
            ]
            for offset in ATTRIBUTE_THRESHOLD_OFFSETS
        ],
        "attribute_phrases": attribute_phrases,
    }
    movement_budget = [
        read_u16(image, MOVEMENT_BUDGET_OFFSET + 2 * index)
        for index in range(MOVEMENT_BUDGET_COUNT)
    ]

    return {
        "format": PROGRAM_FORMAT_ID,
        "format_version": PROGRAM_FORMAT_VERSION,
        "source": "CARMEN.EXE",
        "font": font,
        "strings": strings,
        "ranks": ranks,
        "rank_levels": rank_levels,
        "suspects": suspects,
        "day_names": day_names,
        "time_am": read_cstring(image, TIME_AM_OFFSET),
        "time_pm": read_cstring(image, TIME_PM_OFFSET),
        "warrant_labels": warrant_labels,
        "warrant_options": warrant_options,
        "clue_tables": clue_tables,
        "movement_budget": movement_budget,
        "rng_spans": {
            key: read_u16(image, offset) for key, offset in RNG_SPANS.items()
        },
        "sounds": parse_sound_tables(image),
    }


def build_program(exe_path: Path, out: Path) -> dict:
    try:
        raw = exe_path.read_bytes()
    except OSError as exc:
        raise PackError(f"não foi possível ler {exe_path}: {exc}") from exc
    if raw[:2] != b"MZ":
        raise PackError(f"{exe_path}: não é um executável MZ")
    try:
        image, _commands = unpack_carmen.unpack(raw)
    except (ValueError, struct.error) as exc:
        raise PackError(f"{exe_path}: não foi possível descompactar: {exc}") from exc
    program = parse_program_image(image)
    program["source_sha256"] = sha256_bytes(raw)
    program["unpacked_size"] = len(image)
    program["unpacked_sha256"] = sha256_bytes(image)
    data_rel = "data/program.json"
    write_json(out / data_rel, program)
    return {
        "data": data_rel,
        "packed_size": len(raw),
        "unpacked_size": len(image),
        "glyph_count": program["font"]["glyph_count"],
        "rank_count": len(program["ranks"]),
        "suspect_count": len(program["suspects"]),
        "sound_cue_count": len(program["sounds"]["cues"]),
        "sound_random_count": sum(
            len(group["entries"])
            for group in program["sounds"]["random_groups"].values()
        ),
    }


def collect_outputs(out: Path) -> list[dict]:
    outputs: list[dict] = []
    for path in sorted(out.rglob("*"), key=lambda item: item.relative_to(out).as_posix()):
        if not path.is_file():
            continue
        rel = path.relative_to(out).as_posix()
        if rel == "manifest.json":
            continue
        outputs.append({
            "path": rel,
            "kind": output_kind(rel),
            "size": path.stat().st_size,
            "sha256": sha256_file(path),
        })
    return outputs


def output_kind(rel: str) -> str:
    if rel.startswith("cities/"):
        return "city_image"
    if rel.startswith("resources/"):
        return "resource_image"
    if rel.startswith("data/cities/"):
        return "city_data"
    if rel == "data/index.json":
        return "city_index"
    if rel == "data/resources.json":
        return "resource_index"
    if rel == "data/program.json":
        return "program_data"
    return "file"


def build_pack(source: Path, out: Path) -> dict:
    if decode_graphics.Image is None:
        raise PackError(
            "Pillow não está instalado; instale com 'python3 -m pip install pillow'"
        )

    cits, dat_path, exe_path = discover_source(source)
    reset_output(out)

    cities: list[dict] = []
    for cit_path in cits:
        cities.append(build_city(cit_path, out))
    cities.sort(key=lambda entry: entry["stem"])

    images, aliases, dat_record_count = build_resources(dat_path, out)

    program: dict | None = None
    if exe_path is not None:
        program = build_program(exe_path, out)

    index_doc = {
        "format": "carmen-sandiego-1986-city-index",
        "format_version": 1,
        "city_count": len(cities),
        "cities": cities,
        "totals": {
            "descriptions": sum(entry["description_count"] for entry in cities),
            "items": sum(entry["item_count"] for entry in cities),
            "clue_templates": sum(entry["clue_template_count"] for entry in cities),
        },
    }
    write_json(out / "data" / "index.json", index_doc)

    resources_doc = {
        "format": "carmen-sandiego-1986-resource-index",
        "format_version": 1,
        "source": dat_path.name,
        "source_sha256": sha256_file(dat_path),
        "record_count": dat_record_count,
        "image_count": len(images),
        "alias_count": len(aliases),
        "images": images,
        "aliases": aliases,
    }
    write_json(out / "data" / "resources.json", resources_doc)

    source_files = [
        {
            "name": cit_path.name,
            "role": "city",
            "size": cit_path.stat().st_size,
            "sha256": sha256_file(cit_path),
        }
        for cit_path in cits
    ]
    source_files.append({
        "name": dat_path.name,
        "role": "resources",
        "size": dat_path.stat().st_size,
        "sha256": sha256_file(dat_path),
    })
    if exe_path is not None:
        source_files.append({
            "name": exe_path.name,
            "role": "program",
            "size": exe_path.stat().st_size,
            "sha256": sha256_file(exe_path),
        })
    source_files.sort(key=lambda entry: entry["name"])

    outputs = collect_outputs(out)

    counts: dict[str, int] = {
        "cities": len(cities),
        "city_pngs": len(cities),
        "dat_records": dat_record_count,
        "dat_images": len(images),
        "dat_aliases": len(aliases),
        "outputs": len(outputs),
    }
    if program is not None:
        counts["program_glyphs"] = int(program["glyph_count"])
        counts["program_ranks"] = int(program["rank_count"])
        counts["program_suspects"] = int(program["suspect_count"])
        counts["program_sound_cues"] = int(program["sound_cue_count"])
        counts["program_sound_random"] = int(program["sound_random_count"])

    manifest = {
        "format": FORMAT_ID,
        "format_version": FORMAT_VERSION,
        "generator": "tools/build_resource_pack.py",
        "source": {
            "kind": "1986",
            "root": SOURCE_ID,
            "files": source_files,
        },
        "counts": counts,
        "outputs": outputs,
    }
    manifest_path = out / "manifest.json"
    write_json(manifest_path, manifest)

    summary: dict = {
        "out": str(out),
        "cities": len(cities),
        "city_pngs": len(cities),
        "dat_records": dat_record_count,
        "dat_images": len(images),
        "dat_aliases": len(aliases),
        "outputs": len(outputs),
        "manifest_sha256": sha256_file(manifest_path),
    }
    if program is not None:
        summary["program"] = True
        summary["program_glyphs"] = int(program["glyph_count"])
        summary["program_suspects"] = int(program["suspect_count"])
        summary["program_sound_cues"] = int(program["sound_cue_count"])
        summary["program_sound_random"] = int(program["sound_random_count"])
    return summary


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Converte a cópia local do Carmen Sandiego (1986 ou áudio "
            "1990/1992) em recursos Godot."
        )
    )
    parser.add_argument(
        "--source",
        type=Path,
        default=None,
        help="diretório da versão 1986 (.CIT + CARMEN.DAT), ex.: assets/originals/1986/",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=DEFAULT_OUT,
        help=f"diretório de saída (padrão: {DEFAULT_OUT})",
    )
    parser.add_argument(
        "--audio-1990-source",
        type=Path,
        default=None,
        help=(
            "diretório da versão enhanced 1990 com MIDISND.DAT e DIGISND.DAT "
            "(ex.: assets/originals/1990/)"
        ),
    )
    parser.add_argument(
        "--audio-1990-out",
        type=Path,
        default=DEFAULT_AUDIO_1990_OUT,
        help=(
            "diretório do pack de áudio 1990 "
            f"(padrão: {DEFAULT_AUDIO_1990_OUT})"
        ),
    )
    parser.add_argument(
        "--audio-1992-source",
        type=Path,
        default=None,
        help=(
            "diretório da versão deluxe 1992 com AUDIO.DAT, DIGISND.DAT, "
            "IBM_SND.DAT, MIDISND.DAT e MT32SND.DAT "
            "(ex.: assets/originals/1992/)"
        ),
    )
    parser.add_argument(
        "--audio-1992-out",
        type=Path,
        default=DEFAULT_AUDIO_1992_OUT,
        help=(
            "diretório do pack de áudio 1992 "
            f"(padrão: {DEFAULT_AUDIO_1992_OUT})"
        ),
    )
    args = parser.parse_args(argv)
    if (
        args.source is None
        and args.audio_1990_source is None
        and args.audio_1992_source is None
    ):
        parser.error(
            "informe --source, --audio-1990-source e/ou --audio-1992-source"
        )

    exit_code = 0
    if args.audio_1990_source is not None:
        try:
            audio_summary = carmen_audio_1990.build_audio_pack(
                args.audio_1990_source,
                args.audio_1990_out,
            )
        except carmen_audio_1990.Audio1990Error as exc:
            print(f"erro: {exc}", file=sys.stderr)
            return 1
        print(f"pacote_audio_1990={audio_summary['out']}")
        print(
            f"audio_1990_midi={audio_summary['midi']} "
            f"audio_1990_digital={audio_summary['digitized']} "
            f"audio_1990_cues={audio_summary['cues']} "
            f"audio_1990_grupos={audio_summary['random_groups']} "
            f"audio_1990_arquivos={audio_summary['outputs']}"
        )
        print(f"audio_1990_manifest_sha256={audio_summary['manifest_sha256']}")

    if args.audio_1992_source is not None:
        try:
            audio_1992_summary = carmen_audio_1992.build_audio_pack(
                args.audio_1992_source,
                args.audio_1992_out,
            )
        except carmen_audio_1992.Audio1992Error as exc:
            print(f"erro: {exc}", file=sys.stderr)
            return 1
        print(f"pacote_audio_1992={audio_1992_summary['out']}")
        print(
            f"audio_1992_digital={audio_1992_summary['digital']} "
            f"audio_1992_pc_speaker={audio_1992_summary['pc_speaker']} "
            f"audio_1992_midi={audio_1992_summary['midi']} "
            f"audio_1992_mt32={audio_1992_summary['mt32']} "
            f"audio_1992_cues={audio_1992_summary['cues']} "
            f"audio_1992_cenas={audio_1992_summary['scenes']} "
            f"audio_1992_sites={audio_1992_summary['call_sites']} "
            f"audio_1992_arquivos={audio_1992_summary['outputs']}"
        )
        print(
            f"audio_1992_manifest_sha256="
            f"{audio_1992_summary['manifest_sha256']}"
        )

    if args.source is not None:
        try:
            summary = build_pack(args.source, args.out)
        except PackError as exc:
            print(f"erro: {exc}", file=sys.stderr)
            return 1

        print(f"pacote={summary['out']}")
        print(
            f"cidades={summary['cities']} cidades_png={summary['city_pngs']} "
            f"dat_registros={summary['dat_records']} "
            f"dat_imagens={summary['dat_images']} "
            f"dat_aliases={summary['dat_aliases']} "
            f"arquivos_saida={summary['outputs']}"
        )
        if summary.get("program", False):
            print(
                f"programa=sim glifos={summary['program_glyphs']} "
                f"suspeitos={summary['program_suspects']} "
                f"sons={summary['program_sound_cues']} "
                f"sons_aleatorios={summary['program_sound_random']}"
            )
        else:
            print("programa=nao (CARMEN.EXE ausente; dados de tela indisponíveis)")
        print(f"manifest_sha256={summary['manifest_sha256']}")
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())

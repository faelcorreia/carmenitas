#!/usr/bin/env python3
"""Monta o pack de dados do Deluxe 1992 a partir da copia do usuario.

Este e' o passo Fatia 0 do plano de ``reference/1992/README.md``: ele **nao**
liga o 1992 no menu nem produz arte jogavel. Le os cinco containers de dados
com :mod:`decode_1992_dat` e grava somente JSON com o modelo do caso:

* 45 locais jogaveis (pais + capital), com descricao, tesouros, bancos de
  pista, blob ``OFNI``, paleta ``LPHS`` decodificada e o ``PAHS`` indexado por
  hash;
* a lista alfabetica dos 45 paises (banco ``1200``);
* os 20 viloes de ``LLIV`` (sexo, seis tracos, u16 BE e nome);
* metadados de 17 desfechos, 15 capangas, 18 perigos e 69 pistas de audio
  (ids e grupos, sem binarios).

Nenhum payload binario e' copiado para o pack: ``PAHS`` fica como indice
(``record_id``/tamanho/hash) e ``OFNI``/``LPHS`` entram como hex/cores porque
sao pequenos e fazem parte do modelo. O pack e' material derivado e so pode ser
gravado em ``build/``, ``data/``, ``assets/extracted/``,
``godot/assets/generated*/`` ou fora do repositorio (ver ``PUBLISHING.md``).

Uso::

    python3 -I tools/build_resource_pack_1992.py \
        --source assets/originals/1992 --out build/1992/pack
    python3 -I tools/build_resource_pack_1992.py \
        --source assets/originals/1992 --out data/1992
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import decode_1992_dat as decoder  # noqa: E402

PACK_FORMAT = "carmen-sandiego-1992-resource-pack"
PACK_VERSION = 1

SOURCE_FILES = (
    "COUNTRY.DAT",
    "CARMEN.DAT",
    "ENDS.DAT",
    "HENCH.DAT",
    "DANGER.DAT",
    "AUDIO.DAT",
)

# 45 paises jogaveis: c = 10..54, id base c*100. O id 5500 e' a raiz ACME HQ
# e nao entra como local.
COUNTRY_IDS = list(range(1000, 5500, 100))

CAPITALS_BANK = 1000
LOCAL_NAMES_BANK = 1100
ALPHABETICAL_BANK = 1200

# Banks by country id offset: c01 descricao, c02 pista de atributo, c03 pista
# de objeto, c04 relato de testemunha e c05 tesouros. O papel de c05 e'
# provado em FUN_1000_A64A; os de c01..c04 sao inferidos pelo conteudo.
BANK_DESCRIPTION = 1
BANK_ATTRIBUTE = 2
BANK_OBJECT = 3
BANK_WITNESS = 4
BANK_TREASURES = 5

VILLAIN_FIRST_ID = 9020

SCENE_FILES = {
    "endings": "ENDS.DAT",
    "henchmen": "HENCH.DAT",
    "dangers": "DANGER.DAT",
    "audio": "AUDIO.DAT",
}

EXPECTED_COUNTS = {
    "locations": 45,
    "countries": 45,
    "villains": 20,
    "endings": 17,
    "henchmen": 15,
    "dangers": 18,
    "audio": 69,
}

# Metadados do LCG32 provados em 0xD3E:0x046E (arquivo 0xD84E). O pack nao
# contem estado; so declara a formula para o nucleo da Fatia 1.
LCG32_SPEC = {
    "state_bits": 32,
    "state_address": "DS:0x214C/0x214E",
    "function": "0xD3E:0x046E",
    "multiplier": 0x343FD,
    "increment": 0x269EC3,
    "modulus": 1 << 32,
    "output": "high16(state) % (n + 1)",
    "vectors": "reference/1992/lcg-vectors.md",
}

# Lacunas que o pack preserva em vez de inventar. A Fatia 1 depende delas.
UNRESOLVED = [
    "layout interno do OFNI e predicado FUN_1000_91D1 (topologia do grafo)",
    "semantica do prefixo de 2 bytes dos payloads de texto",
    "decodificacao dos shapes PAHS (o pack guarda so o indice por hash)",
    "relacao entre um vilao LLIV e as cenas HENCH/DANGER/ENDS",
    "selecao de desfecho e custo em horas do relogio",
    "semente do RNG para um caso novo (caminho ate o INT 1A)",
    "byte +0 e os dois u16 BE do LLIV",
]


class PackError(Exception):
    """Falha de formato ou de contagem no pack 1992."""


@dataclass(frozen=True)
class Source:
    """Um ``.DAT`` lido, com os bytes para conferir os checksums."""

    path: Path
    dat: decoder.DatFile
    data: bytes

    @property
    def name(self) -> str:
        return self.path.name

    def checksums(self) -> tuple[int, int]:
        return decoder.verify(self.dat, self.data)


def load_sources(source: Path) -> dict[str, Source]:
    missing = [name for name in SOURCE_FILES if not (source / name).is_file()]
    if missing:
        raise SystemExit(
            f"copia 1992 incompleta em {source}: faltam {', '.join(missing)}"
        )
    sources: dict[str, Source] = {}
    for name in SOURCE_FILES:
        path = source / name
        data = path.read_bytes()
        sources[name] = Source(
            path=path, dat=decoder.read_dat(data, path), data=data
        )
    return sources


def decode_text(record: decoder.Record) -> str:
    """Decodifica o texto de um registro ``LRTS``.

    Todo payload de texto tem um prefixo de 2 bytes cuja semantica continua
    ``[unk]``; o conteudo legivel comeca em +2 e usa ``\\x00`` entre entradas.
    """
    return record.payload[2:].decode("latin1")


def split_strings(text: str) -> list[str]:
    """Separa as entradas NUL e descarta o terminador final."""
    parts = text.split("\x00")
    while parts and parts[-1] == "":
        parts.pop()
    return parts


def _records(dat: decoder.DatFile, tag: str) -> dict[int, decoder.Record]:
    return {record.record_id: record for record in dat.group(tag).records}


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_palette(record: decoder.Record) -> dict:
    """Le uma paleta ``LPHS``: 7 bytes de header + 16 triplas RGB de 6 bits."""
    payload = record.payload
    if len(payload) != 55:
        raise PackError(
            f"paleta {record.record_id} com {len(payload)} bytes; esperado 55"
        )
    colors = [list(payload[7 + index * 3:10 + index * 3]) for index in range(16)]
    return {
        "record_id": record.record_id,
        "header_hex": payload[:7].hex(),
        "colors": colors,
    }


def parse_villain(record: decoder.Record) -> dict:
    """Le um registro ``LLIV``: 13 bytes de cabecalho + nome NUL-terminado."""
    payload = record.payload
    if len(payload) < 14:
        raise PackError(
            f"vilao {record.record_id} curto demais ({len(payload)} bytes)"
        )
    if payload[12] != 0:
        raise PackError(
            f"vilao {record.record_id} com byte constante != 0 em +12"
        )
    # O nome ocupa o resto do payload e nem sempre tem NUL final: o tamanho do
    # registro e' quem fecha a string (os 20 registros reais terminam no nome).
    name_bytes = payload[13:].split(b"\x00", 1)[0]
    if not name_bytes:
        raise PackError(f"vilao {record.record_id} sem nome")
    name = name_bytes.decode("latin1")
    sex = payload[1]
    traits = list(payload[2:8])
    if sex not in (1, 2):
        raise PackError(f"vilao {record.record_id} com sexo {sex} fora de 1/2")
    if any(value < 1 or value > 4 for value in traits):
        raise PackError(f"vilao {record.record_id} com traco fora de 1..4")
    return {
        "id": record.record_id,
        "unknown": payload[0],
        "sex": sex,
        "traits": traits,
        "x": struct.unpack_from(">H", payload, 8)[0],
        "y": struct.unpack_from(">H", payload, 10)[0],
        "name": name,
    }


def read_locations(country: Source) -> tuple[list[dict], list[str]]:
    lrts = _records(country.dat, "LRTS")
    capitals = split_strings(decode_text(lrts[CAPITALS_BANK]))
    local_names = split_strings(decode_text(lrts[LOCAL_NAMES_BANK]))
    alphabetical = split_strings(decode_text(lrts[ALPHABETICAL_BANK]))
    ofni = _records(country.dat, "OFNI")
    palettes = _records(country.dat, "LPHS")
    shapes = _records(country.dat, "PAHS")

    locations: list[dict] = []
    for country_id in COUNTRY_IDS:
        index = country_id // 100 - 10
        banks = {
            suffix: split_strings(decode_text(lrts[country_id + suffix]))
            for suffix in (
                BANK_DESCRIPTION,
                BANK_ATTRIBUTE,
                BANK_OBJECT,
                BANK_WITNESS,
                BANK_TREASURES,
            )
        }
        blob = ofni[country_id]
        shape = shapes[country_id + 7]
        locations.append(
            {
                "country_id": country_id,
                "capital": capitals[index],
                "country": local_names[index],
                "description": banks[BANK_DESCRIPTION],
                "treasures": banks[BANK_TREASURES],
                "clues": {
                    "attribute": banks[BANK_ATTRIBUTE],
                    "object": banks[BANK_OBJECT],
                    "witness": banks[BANK_WITNESS],
                },
                "ofni": {
                    "record_id": blob.record_id,
                    "length": blob.length,
                    "type": blob.record_type,
                    "sha256": _sha256(blob.payload),
                    "hex": blob.payload.hex(),
                },
                "palette": read_palette(palettes[country_id + 6]),
                "shape": {
                    "record_id": shape.record_id,
                    "length": shape.length,
                    "type": shape.record_type,
                    "sha256": _sha256(shape.payload),
                },
            }
        )
    return locations, alphabetical


def read_villains(carmen: Source) -> list[dict]:
    villains = [
        parse_villain(record) for record in carmen.dat.group("LLIV").records
    ]
    return sorted(villains, key=lambda villain: villain["id"])


def read_scene(source: Source) -> dict:
    """Metadados de uma cena: ids de ``LSP`` e grupos com contagem e ids."""
    scene_ids = sorted(
        record.record_id for record in source.dat.group("LSP").records
    )
    groups = {}
    for group in source.dat.groups:
        ids = sorted(record.record_id for record in group.records)
        groups[group.tag] = {
            "count": len(ids),
            "ids": ids,
            "types": sorted({record.record_type for record in group.records}),
        }
    return {
        "file": source.name,
        "count": len(scene_ids),
        "ids": scene_ids,
        "groups": groups,
    }


def build_pack(sources: dict[str, Source]) -> dict:
    locations, countries = read_locations(sources["COUNTRY.DAT"])
    villains = read_villains(sources["CARMEN.DAT"])
    scenes = {
        key: read_scene(sources[name]) for key, name in SCENE_FILES.items()
    }
    return {
        "format": PACK_FORMAT,
        "version": PACK_VERSION,
        "locations": locations,
        "countries": countries,
        "villains": villains,
        "scenes": scenes,
        "lcg32": LCG32_SPEC,
        "unresolved": UNRESOLVED,
    }


def _counts(pack: dict) -> dict[str, int]:
    return {
        "locations": len(pack["locations"]),
        "countries": len(pack["countries"]),
        "villains": len(pack["villains"]),
        "endings": pack["scenes"]["endings"]["count"],
        "henchmen": pack["scenes"]["henchmen"]["count"],
        "dangers": pack["scenes"]["dangers"]["count"],
        "audio": pack["scenes"]["audio"]["count"],
    }


def build_manifest(sources: dict[str, Source], pack: dict) -> dict:
    source_meta = {}
    total = 0
    good = 0
    for name in SOURCE_FILES:
        source = sources[name]
        checksums_ok, records = source.checksums()
        total += records
        good += checksums_ok
        source_meta[name] = {
            "size": len(source.data),
            "sha256": _sha256(source.data),
            "groups": len(source.dat.groups),
            "records": records,
            "checksums_ok": checksums_ok,
        }
    return {
        "format": PACK_FORMAT,
        "version": PACK_VERSION,
        "sources": source_meta,
        "records": {
            "total": total,
            "checksums_ok": good,
            "all_ok": good == total,
        },
        "counts": _counts(pack),
        "files": {},
    }


def validate_pack(pack: dict, manifest: dict) -> None:
    """Confere contagens, ids e checksums contra o formato documentado."""
    errors: list[str] = []
    counts = _counts(pack)
    for key, expected in EXPECTED_COUNTS.items():
        if counts.get(key) != expected:
            errors.append(f"{key}={counts.get(key)} (esperado {expected})")
    country_ids = [location["country_id"] for location in pack["locations"]]
    if country_ids != COUNTRY_IDS:
        errors.append("ids de pais fora da faixa 1000..5400")
    villain_ids = [villain["id"] for villain in pack["villains"]]
    if villain_ids != list(range(VILLAIN_FIRST_ID, VILLAIN_FIRST_ID + 20)):
        errors.append("ids de vilao diferentes de 9020..9039")
    if not manifest["records"]["all_ok"]:
        errors.append(
            "checksums "
            f"{manifest['records']['checksums_ok']}/{manifest['records']['total']}"
        )
    if errors:
        raise PackError("pack 1992 invalido: " + "; ".join(errors))


def _allowed_out(path: Path) -> bool:
    """So aceita diretorios ignorados ou fora do repositorio."""
    resolved = path.resolve()
    try:
        relative = resolved.relative_to(ROOT.resolve())
    except ValueError:
        return True
    if not relative.parts:
        return False
    if relative.parts[0] in ("build", "data"):
        return True
    if relative.parts[:2] == ("assets", "extracted"):
        return True
    if (
        len(relative.parts) >= 3
        and relative.parts[:2] == ("godot", "assets")
        and relative.parts[2].startswith("generated")
    ):
        return True
    return False


def write_pack(pack: dict, manifest: dict, out: Path) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    pack_bytes = json.dumps(pack, ensure_ascii=False, indent=1).encode("utf-8")
    (out / "pack.json").write_bytes(pack_bytes)
    manifest = dict(manifest)
    manifest["files"] = {
        "pack.json": {"size": len(pack_bytes), "sha256": _sha256(pack_bytes)}
    }
    (out / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=1) + "\n",
        encoding="utf-8",
    )
    return manifest


def build(source: Path, out: Path) -> int:
    if not _allowed_out(out):
        raise SystemExit(
            "saida recusada: o pack e' material derivado; grave apenas em "
            "build/, data/, assets/extracted/, godot/assets/generated*/ ou "
            "fora do repositorio"
        )
    sources = load_sources(source)
    pack = build_pack(sources)
    manifest = build_manifest(sources, pack)
    validate_pack(pack, manifest)
    write_pack(pack, manifest, out)
    counts = manifest["counts"]
    print(
        f"pack 1992: {out} "
        f"locais={counts['locations']} paises={counts['countries']} "
        f"viloes={counts['villains']} desfechos={counts['endings']} "
        f"capangas={counts['henchmen']} perigos={counts['dangers']} "
        f"audio={counts['audio']} "
        f"checksums={manifest['records']['checksums_ok']}/"
        f"{manifest['records']['total']}"
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Monta o pack de dados do Deluxe 1992 (JSON, sem binarios). "
            "O 1992 continua indisponivel no menu."
        )
    )
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        return build(args.source, args.out)
    except (PackError, decoder.FormatError, KeyError, OSError) as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

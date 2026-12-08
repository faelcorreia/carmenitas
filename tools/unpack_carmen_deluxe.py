#!/usr/bin/env python3
"""Descompacta estaticamente o CARMEN.EXE do deluxe 1992.

O executavel distribuido e' envolvido por um packer proprio cujo stub fica no
fim do arquivo. O stub le um stream RLE de tras para frente:

    [payload][count_lo][count_hi][cmd]

`cmd & 0xFE == 0xB0` preenche `count` bytes com o byte em `si - 3`;
`cmd & 0xFE == 0xB2` copia `count` bytes literais (na ordem inversa). O bit 0
do comando encerra o stream e pede a passada de relocacao. O resultado e'
escrito de tras para frente e o prefixo nao comprimido e' mantido:

    image = module[:si_final] + reverse(bytes_written)

O cabecalho privado de 18 bytes fica no modulo 0x21F60 (arquivo 0x22160):

    +0 u16 ip      +2 u16 cs      +4 u16 load    +6 u16 hsize
    +8 u16 sp     +10 u16 ss     +12 u16 paras  +14 u16 type
    +16 u16 assinatura 0x4252 ("RB" em little-endian)

A imagem emitida e' estatica, base 0: a tabela de relocacao nao e' aplicada,
como no descompactador da versao 1986. Para esta copia a imagem tem 142671
bytes (paras * 16 - 1) e SHA-256
b4dc24fd9a976ccbcaa7bcc423ad818188a491a361780be7ec3edbe62543ed3c.

Uso:
    python3 -I tools/unpack_carmen_deluxe.py \
        --source assets/originals/1992/CARMEN.EXE \
        --out build/deluxe-1992/CARMEN_UNPACKED.BIN

A saida so pode ficar em `build/`, `assets/extracted/` ou fora do repositorio. A
imagem descompactada e' binario do original e nunca deve ser versionada,
publicada ou redistribuida.
"""
from __future__ import annotations

import argparse
import hashlib
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = ROOT / "assets" / "originals" / "1992" / "CARMEN.EXE"

MZ_HEADER_SIZE = 0x200
PRIVATE_HEADER_MODULE = 0x21F60
PRIVATE_HEADER_SIZE = 18
PRIVATE_HEADER_TYPE = 1
PRIVATE_HEADER_SIGNATURE = 0x4252  # "RB"

EXPECTED_PACKED_SIZE = 142895
EXPECTED_PACKED_SHA256 = (
    "9484b8db80135e6a645fabf40f229eee33aa8219ffc37421f1c4c5863ff2d6b4"
)
EXPECTED_UNPACKED_SIZE = 142671
EXPECTED_UNPACKED_SHA256 = (
    "b4dc24fd9a976ccbcaa7bcc423ad818188a491a361780be7ec3edbe62543ed3c"
)


class UnpackError(Exception):
    """Erro de formato do EXE empacotado."""


def _u16(data: bytes, offset: int) -> int:
    return struct.unpack_from("<H", data, offset)[0]


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _parse_mz(data: bytes) -> dict[str, int]:
    if len(data) < MZ_HEADER_SIZE:
        raise UnpackError(
            f"arquivo curto demais para um MZ ({len(data)} bytes)"
        )
    if data[:2] != b"MZ":
        raise UnpackError("assinatura MZ ausente")
    (
        e_cblp,
        e_cp,
        e_crlc,
        e_cparhdr,
        e_minalloc,
        e_maxalloc,
        e_ss,
        e_sp,
        e_csum,
        e_ip,
        e_cs,
        e_lfarlc,
        e_ovno,
    ) = struct.unpack_from("<13H", data, 2)
    header_size = e_cparhdr * 16
    if header_size < 0x1C or header_size > len(data):
        raise UnpackError(
            f"cabecalho MZ com e_cparhdr invalido (0x{e_cparhdr:04x})"
        )
    if e_cp == 0:
        raise UnpackError("cabecalho MZ com e_cp zero")
    declared = (e_cp - 1) * 512 + (e_cblp if e_cblp else 512)
    if declared != len(data):
        raise UnpackError(
            f"MZ declara {declared} bytes, arquivo tem {len(data)}"
        )
    if e_cs == 0 and e_ip == 0:
        raise UnpackError("MZ sem ponto de entrada (CS:IP = 0:0)")
    return {
        "e_cblp": e_cblp,
        "e_cp": e_cp,
        "e_crlc": e_crlc,
        "e_cparhdr": e_cparhdr,
        "e_minalloc": e_minalloc,
        "e_maxalloc": e_maxalloc,
        "e_ss": e_ss,
        "e_sp": e_sp,
        "e_csum": e_csum,
        "e_ip": e_ip,
        "e_cs": e_cs,
        "e_lfarlc": e_lfarlc,
        "e_ovno": e_ovno,
        "header_size": header_size,
    }


def parse_private_header(data: bytes) -> dict[str, int]:
    """Valida o cabecalho privado do packer e devolve os campos."""
    mz = _parse_mz(data)
    offset = mz["header_size"] + PRIVATE_HEADER_MODULE
    if offset + PRIVATE_HEADER_SIZE > len(data):
        raise UnpackError(
            "cabecalho privado do packer alem do fim do arquivo "
            f"(offset 0x{offset:05x})"
        )
    (
        ip,
        cs,
        load,
        hsize,
        sp,
        ss,
        paras,
        kind,
        signature,
    ) = struct.unpack_from("<9H", data, offset)
    if kind != PRIVATE_HEADER_TYPE:
        raise UnpackError(
            f"cabecalho privado com tipo {kind}, esperado "
            f"{PRIVATE_HEADER_TYPE}"
        )
    if signature != PRIVATE_HEADER_SIGNATURE:
        raise UnpackError(
            f"cabecalho privado com assinatura 0x{signature:04x}, "
            f"esperado 0x{PRIVATE_HEADER_SIGNATURE:04x}"
        )
    if load != 0:
        raise UnpackError(f"cabecalho privado com load != 0 ({load})")
    if paras == 0:
        raise UnpackError("cabecalho privado com paras zero")
    if hsize == 0 or hsize > paras * 16:
        raise UnpackError(
            f"cabecalho privado com hsize invalido (0x{hsize:04x})"
        )
    if sp > 0x10000 or ss == 0:
        raise UnpackError(
            f"cabecalho privado com pilha invalida (SS:SP={ss:04x}:{sp:04x})"
        )
    if ip == 0 and cs == 0:
        raise UnpackError("cabecalho privado sem ponto de entrada")
    return {
        "file_offset": offset,
        "module_offset": PRIVATE_HEADER_MODULE,
        "ip": ip,
        "cs": cs,
        "load": load,
        "hsize": hsize,
        "sp": sp,
        "ss": ss,
        "paras": paras,
        "type": kind,
        "signature": signature,
        "mz": mz,
    }


def unpack_deluxe(data: bytes) -> tuple[bytes, dict[str, object]]:
    """Descompacta o EXE do deluxe sem executar o alvo."""
    header = parse_private_header(data)
    module = data[header["mz"]["header_size"] :]

    si = PRIVATE_HEADER_MODULE - 1
    if si >= len(module):
        raise UnpackError("stream do packer fora do modulo")
    while si >= 0 and module[si] == 0xFF:
        si -= 1
    if si < 0:
        raise UnpackError("stream do packer sem comando (so padding 0xFF)")

    written = bytearray()
    commands = 0
    fills = 0
    literals = 0
    while True:
        if si < 3:
            raise UnpackError(
                f"comando truncado em 0x{si:05x} (faltam bytes de cabecalho)"
            )
        cmd = module[si]
        count = _u16(module, si - 2)
        if cmd & 0xFE == 0xB0:
            if si - 3 < 0:
                raise UnpackError(f"fill sem byte de valor em 0x{si:05x}")
            fill = module[si - 3]
            written += bytes((fill,)) * count
            fills += 1
            si -= 4
        elif cmd & 0xFE == 0xB2:
            start = si - 3 - count
            if start < 0:
                raise UnpackError(
                    f"literal alem do inicio do modulo em 0x{si:05x} "
                    f"(count={count})"
                )
            written += module[start : start + count][::-1]
            literals += 1
            si = start
        else:
            raise UnpackError(
                f"comando desconhecido 0x{cmd:02x} em 0x{si:05x}"
            )
        commands += 1
        if cmd & 1:
            break
        if commands > 1_000_000:
            raise UnpackError("stream do packer nao termina")
        if si < 0:
            raise UnpackError("stream do packer passa do inicio do modulo")

    image = bytes(module[:si]) + bytes(written[::-1])
    expected_length = header["paras"] * 16 - 1
    if len(image) != expected_length:
        raise UnpackError(
            f"imagem com {len(image)} bytes, mas o cabecalho declara "
            f"{expected_length} (paras * 16 - 1)"
        )
    return image, {
        "commands": commands,
        "fill_commands": fills,
        "literal_commands": literals,
        "prefix_bytes": si,
        "written_bytes": len(written),
        "image_size": len(image),
        "image_sha256": _sha256(image),
        "header": header,
    }


def _allowed_out_path(path: Path) -> bool:
    resolved = path.resolve()
    root = ROOT.resolve()
    try:
        relative = resolved.relative_to(root)
    except ValueError:
        return True
    if not relative.parts:
        return False
    if relative.parts[0] in ("build", "reference"):
        return True
    return relative.parts[:2] == ("assets", "extracted")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Descompacta o CARMEN.EXE do deluxe 1992 sem executar o alvo. "
            "A imagem resultante e' binario do original: nao versionar."
        )
    )
    parser.add_argument(
        "--source",
        required=True,
        type=Path,
        help="CARMEN.EXE empacotado de assets/originals/1992",
    )
    parser.add_argument(
        "--out",
        required=True,
        type=Path,
        help="arquivo de saida em build/, assets/extracted/ ou fora do repositorio",
    )
    args = parser.parse_args(argv)

    source = args.source
    if not source.is_file():
        raise SystemExit(
            "copia do deluxe nao encontrada: "
            f"{source}\n"
            "Coloque o CARMEN.EXE original em "
            f"{DEFAULT_SOURCE} (fora do git) e rode de novo."
        )
    out = args.out
    if not _allowed_out_path(out):
        raise SystemExit(
            "saida recusada: "
            f"{out}\n"
            "A imagem descompactada e' binario do original; escreva apenas "
            "em build/, assets/extracted/ ou fora do repositorio."
        )

    data = source.read_bytes()
    try:
        image, meta = unpack_deluxe(data)
    except UnpackError as exc:
        raise SystemExit(f"falha ao descompactar {source}: {exc}") from exc

    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(image)

    packed_sha = _sha256(data)
    print(f"packed={len(data)} sha256={packed_sha}")
    print(
        "unpacked=%d sha256=%s commands=%d fill=%d literal=%d"
        % (
            meta["image_size"],
            meta["image_sha256"],
            meta["commands"],
            meta["fill_commands"],
            meta["literal_commands"],
        )
    )
    print(f"image={out}")
    if packed_sha == EXPECTED_PACKED_SHA256:
        print("copia empacotada confere com a referencia documentada")
    else:
        print(
            "aviso: copia empacotada difere da referencia documentada "
            f"(esperado {EXPECTED_PACKED_SHA256})"
        )
    if (
        meta["image_size"] == EXPECTED_UNPACKED_SIZE
        and meta["image_sha256"] == EXPECTED_UNPACKED_SHA256
    ):
        print("sha256 da imagem confere com a referencia documentada")
    else:
        print(
            "aviso: imagem difere da referencia documentada "
            f"({EXPECTED_UNPACKED_SIZE} bytes, {EXPECTED_UNPACKED_SHA256})"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

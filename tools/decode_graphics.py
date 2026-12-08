#!/usr/bin/env python3
"""Decodifica os graficos do Carmen Sandiego (DOS, 1986) para PNG.

FORMATO (confirmado contra o jogo rodando no DOSBox):

- Imagem: cabecalho de 6 bytes, little endian:
      u16 rows          altura em linhas
      u16 width_units   largura em unidades logicas (1 unidade = 2 px)
      u16 stride        bytes por linha (= width_units / 2)
  Os pixels vem depois do cabecalho. Cada byte guarda 4 pixels de 2 bits,
  do mais significativo para o menos significativo. Largura fisica =
  4 * stride = 2 * width_units.

- Compressao: variante PackBits. O byte de controle e lido com sinal:
      n >= 0 : copiam-se n+1 bytes literais
      n <  0 : repete-se o proximo byte -n vezes
  A saida tem exatamente rows * stride bytes. Alguns recursos sao gravados
  sem compressao; nesse caso o payload tem exatamente rows*stride bytes.
  O checksum (1 byte, soma dos bytes & 0xFF) fica fora do payload.

- Paleta: CGA modo 4, paleta 1 -- preto, ciano, magenta, branco.
  Valores observados no DOSBox: (0,0,0), (0,170,170), (170,0,170),
  (170,170,170).

- Origens:
    * arquivos .CIT: registro 2 de cada cidade;
    * CARMEN.DAT: arquivo de recursos com trailer de diretorio.

Uso:
    python3 -I tools/decode_graphics.py
    python3 -I tools/decode_graphics.py --scale 2 --out assets/extracted/1986/graphics
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    Image = None

ROOT = Path(__file__).resolve().parent.parent
CGA_PALETTE = [(0, 0, 0), (0, 170, 170), (170, 0, 170), (170, 170, 170)]

# Nomes so dos recursos ja identificados visualmente/por uso no codigo.
KNOWN_RESOURCES = {
    101: "landmark_01", 102: "landmark_02", 103: "landmark_03",
    104: "landmark_04", 105: "landmark_05", 106: "landmark_06",
    107: "landmark_07", 108: "landmark_08", 109: "landmark_09",
    110: "landmark_10", 111: "landmark_11", 112: "landmark_12",
    1001: "terminal_keyboard",
    1002: "world_map",
    2026: "jail",
    3001: "broderbund_logo",
    3002: "acme_office",
    3005: "title_logo",
    3006: "carmen_portrait",
}


def rle_decode(buf: bytes, expected: int) -> bytes:
    out = bytearray()
    i = 0
    while i < len(buf) and len(out) < expected:
        c = buf[i]
        i += 1
        if c & 0x80:
            n = 256 - c
            if i >= len(buf):
                break
            out += bytes([buf[i]]) * n
            i += 1
        else:
            n = c + 1
            out += buf[i:i + n]
            i += n
    return bytes(out[:expected])


def decode_image(payload: bytes) -> tuple[int, int, int, str, bytes]:
    """Recebe o payload (cabecalho + dados) e devolve os campos + pixels."""
    if len(payload) < 6:
        raise ValueError("payload curto demais")
    rows = int.from_bytes(payload[0:2], "little")
    width_units = int.from_bytes(payload[2:4], "little")
    stride = int.from_bytes(payload[4:6], "little")
    if width_units != stride * 2:
        raise ValueError(
            f"cabecalho inconsistente: width_units={width_units} stride={stride}"
        )
    size = rows * stride
    data = payload[6:]
    if len(data) == size:
        mode = "raw"
        pixels = data
    else:
        mode = "rle"
        pixels = rle_decode(data, size)
    if len(pixels) != size:
        raise ValueError(
            f"saida incompleta: {len(pixels)} de {size} bytes"
        )
    return rows, width_units, stride, mode, pixels


def to_rgb(rows: int, width_units: int, stride: int, pixels: bytes):
    width = width_units * 2
    img = Image.new("RGB", (width, rows))
    px = img.load()
    for y in range(rows):
        base = y * stride
        for xb in range(stride):
            b = pixels[base + xb]
            for k, shift in enumerate((6, 4, 2, 0)):
                px[xb * 4 + k, y] = CGA_PALETTE[(b >> shift) & 3]
    return img


def parse_archive(data: bytes, header_offset: int = 0):
    """Le o trailer {u32 offset, u16 length} e devolve os registros.

    Layout do trailer: u16 reservado, u16 count,
    count x {u16 id, u32 offset, u16 length}.
    """
    off = int.from_bytes(data[header_offset:header_offset + 4], "little")
    length = int.from_bytes(data[header_offset + 4:header_offset + 6], "little")
    trailer = data[off:off + length]
    reserved = int.from_bytes(trailer[0:2], "little")
    count = int.from_bytes(trailer[2:4], "little")
    records = []
    for i in range(count):
        e = trailer[4 + i * 8:4 + (i + 1) * 8]
        rid = int.from_bytes(e[0:2], "little")
        ro = int.from_bytes(e[2:6], "little")
        rl = int.from_bytes(e[6:8], "little")
        records.append((rid, ro, rl))
    return records


def save_image(img: "Image.Image", path: Path, scale: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if scale > 1:
        img = img.resize((img.width * scale, img.height * scale),
                         Image.NEAREST)
    img.save(path)


def decode_cit(cit_path: Path, out_dir: Path, scale: int, manifest: list):
    data = cit_path.read_bytes()
    records = parse_archive(data)
    rid, ro, rl = next((r for r in records if r[0] == 2), (None, None, None))
    if rid is None:
        return
    payload = data[ro:ro + rl]
    rows, wu, stride, mode, pixels = decode_image(payload)
    img = to_rgb(rows, wu, stride, pixels)
    name = cit_path.stem.lower()
    path = out_dir / "cities" / f"{name}.png"
    save_image(img, path, scale)
    manifest.append({
        "source": str(cit_path.relative_to(ROOT)),
        "record": 2,
        "id": 2,
        "name": name,
        "width": img.width,
        "height": img.height,
        "width_units": wu,
        "stride": stride,
        "encoding": mode,
        "record_bytes": rl,
        "data_bytes": len(payload) - 6,
        "uncompressed_bytes": rows * stride,
        "sha256": hashlib.sha256(pixels).hexdigest(),
        "png": str(path.relative_to(ROOT)),
    })


def decode_dat(dat_path: Path, out_dir: Path, scale: int, manifest: list):
    data = dat_path.read_bytes()
    records = parse_archive(data)
    seen: dict[int, str] = {}
    for rid, ro, rl in records:
        if ro in seen:
            # id alternativo para o mesmo recurso (ex.: 2001 = 1001)
            manifest.append({
                "source": str(dat_path.relative_to(ROOT)),
                "id": rid,
                "alias_of": seen[ro],
            })
            continue
        payload = data[ro:ro + rl]
        try:
            rows, wu, stride, mode, pixels = decode_image(payload)
        except ValueError as e:
            manifest.append({
                "source": str(dat_path.relative_to(ROOT)),
                "id": rid, "error": str(e),
            })
            continue
        img = to_rgb(rows, wu, stride, pixels)
        name = KNOWN_RESOURCES.get(rid, f"resource_{rid:04d}")
        path = out_dir / "resources" / f"{rid:04d}_{name}.png"
        save_image(img, path, scale)
        seen[ro] = str(path.relative_to(ROOT))
        manifest.append({
            "source": str(dat_path.relative_to(ROOT)),
            "id": rid,
            "name": name,
            "width": img.width,
            "height": img.height,
            "width_units": wu,
            "stride": stride,
            "encoding": mode,
            "record_bytes": rl,
            "data_bytes": len(payload) - 6,
            "uncompressed_bytes": rows * stride,
            "sha256": hashlib.sha256(pixels).hexdigest(),
            "png": str(path.relative_to(ROOT)),
        })


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dat", type=Path, default=ROOT / "assets" / "originals" / "1986" / "CARMEN.DAT")
    ap.add_argument("--cit-dir", type=Path, default=ROOT / "assets" / "originals" / "1986")
    ap.add_argument("--out", type=Path, default=ROOT / "assets" / "extracted" / "1986" / "graphics")
    ap.add_argument("--scale", type=int, default=1)
    args = ap.parse_args()

    if Image is None:
        print("erro: Pillow nao instalado (pip install pillow)", flush=True)
        return 2

    out = args.out
    manifest: list[dict] = []

    for cit in sorted(args.cit_dir.glob("*.CIT")):
        decode_cit(cit, out, args.scale, manifest)
    if args.dat.exists():
        decode_dat(args.dat, out, args.scale, manifest)

    out.mkdir(parents=True, exist_ok=True)
    (out / "manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    ok = sum(1 for m in manifest if "png" in m)
    err = [m for m in manifest if "error" in m]
    print(f"imagens={ok} erros={len(err)} saida={out}")
    return 0 if not err else 1


if __name__ == "__main__":
    raise SystemExit(main())

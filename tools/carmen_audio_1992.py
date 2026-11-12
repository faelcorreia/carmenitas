#!/usr/bin/env python3
"""Decodifica o audio da versao deluxe 1992 e monta um pack opcional.

O jogo original nao e distribuido com o projeto. Este modulo so le a copia
local do usuario (`AUDIO.DAT`, `DIGISND.DAT`, `IBM_SND.DAT`, `MIDISND.DAT`,
`MT32SND.DAT` e, quando existirem, `CONFIG.DAT`/`SETUP.DAT`) e grava WAVs em
`godot/assets/generated/audio-1992/` (ignorado pelo git). Nenhum audio do
original e versionado.

Formatos confirmados por disassembly estatico e leitura dos dados:

DAT do deluxe (todos os cinco arquivos)
    cabecalho:  u32 offset_do_trailer + u16 tamanho_do_trailer
    trailer:    u16 n_grupos + n_grupos * {tag[4], u16 offset_do_grupo}
                (offset do grupo relativo ao inicio do trailer)
    grupo:      u16 quantidade + quantidade * 11 bytes
                {u16 id, u32 offset, u16 tamanho, u8 flags, u16 reservado}
    registro:   byte de checksum em `offset` + `tamanho` bytes de dados
                (checksum + soma(dados)) & 0xFF == 0xFF

    O loader do proprio binario (0xEBE4/0xFB82) descarta o checksum: em
    memoria `dados[0]` e o byte de formato do payload.

DIGISND.DAT (formato 0x01/0x81)
    payload[0] flags (bit0 = comprimido; bit7 observado em 4 registros)
    payload[1:3] u16 taxa (11000 ou 7500)
    payload[3] 0xFF
    payload[4:6] u16 campo auxiliar (igual a contagem em parte dos registros,
                zero em outros; papel nao confirmado)
    payload[6:10] zeros
    payload[10:12] u16 quantidade de amostras
    payload[12] preditor
    payload[13:] bitstream MSB-first do codec de deltas (mesmo da F13a)

IBM_SND.DAT (formato 0x00, PC speaker)
    payload[0] 0x00
    payload[1:3] u16 taxa do temporizador usada pelo driver (Hz)
    payload[3:] passos de 3 bytes {u16 divisor PIT, u8 duracao}
    payload[-2:] 0x12 0x00 (trailer fixo, fora dos passos)
    O driver 0x15F9C le o ponteiro a partir de dados+3 e avanca 3 bytes por
    passo. Divisor 0 = silencio; 1 = grava o prescaler 0x1B57; 2 = grava
    0x1A9F; 3..18 = comando de driver (nunca observado); >= 19 = tom com
    frequencia 1193180/divisor.

MIDISND.DAT / MT32SND.DAT (formato 0x02)
    payload[0] 0x02; SMF comeca em payload[1] (arquivo: offset+2).
    MIDISND: SMF formato 1; MT32SND: SMF formato 0. Ambos com divisao 480.

O codec ADPCM e o renderizador MIDI/OPL2 sao os mesmos da F13a
(`tools/carmen_audio_1990.py`); aqui so mudam o container e o cabecalho.
"""
from __future__ import annotations

import hashlib
import json
import shutil
import struct
import sys
from dataclasses import dataclass
from pathlib import Path

_TOOLS_DIR = Path(__file__).resolve().parent
if str(_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(_TOOLS_DIR))

import carmen_audio_1990 as audio1990  # noqa: E402

FORMAT_ID = "carmen-sandiego-1992-audio-pack"
FORMAT_VERSION = 1
RENDERER_ID = audio1990.RENDERER_ID
RENDERER_VERSION = audio1990.RENDERER_VERSION
DEFAULT_SAMPLE_RATE = audio1990.DEFAULT_SAMPLE_RATE

DIGI_FILE = "DIGISND.DAT"
IBM_FILE = "IBM_SND.DAT"
MIDI_FILE = "MIDISND.DAT"
MT32_FILE = "MT32SND.DAT"
AUDIO_FILE = "AUDIO.DAT"
CONFIG_FILE = "CONFIG.DAT"
SETUP_FILE = "SETUP.DAT"
REQUIRED_FILES = (DIGI_FILE, IBM_FILE, MIDI_FILE, MT32_FILE, AUDIO_FILE)
OPTIONAL_FILES = (CONFIG_FILE, SETUP_FILE)
SOURCE_ID = "deluxe-1992-vga"

PIT_HZ = 0x1234DC  # 1193180: mesma constante usada pelo driver 0x160A1
PC_SPEAKER_SAMPLE_RATE = DEFAULT_SAMPLE_RATE
PC_SPEAKER_AMPLITUDE = 0x4000
PC_SPEAKER_DEFAULT_RATE_HZ = 18.2065  # timer do BIOS, se o campo for 0
PC_SPEAKER_MAX_SECONDS = 120.0
IBM_STEP_TRAILER = 0x0012

# Codigos de dispositivo de CONFIG.DAT/SETUP.DAT (bytes 6 e 8).
DEVICE_CODES: dict[int, str] = {
    0: "stdsnd (autodetect)",
    1: "adlib",
    2: "gblast",
    3: "sblast",
    4: "covox",
    5: "ibmg (PC speaker)",
    6: "midi",
    7: "tandy",
    8: "disney",
    9: "mvpas",
    10: "compuadd",
}

# Ordem de autodeteccao lida de DS:0x1B24 (linear 0x227D4).
AUTODETECT_ORDER = (3, 7, 5, 4, 9, 10, 6, 1)

# Tabela de drivers em DS:0x1AD4 (linear 0x22784), 10 entradas de 8 bytes:
# dois far pointers (SFX, musica). Os valores sao enderecos do binario, nao
# audio; ficam aqui como evidencia do mapeamento dispositivo -> driver.
DRIVER_TABLE: tuple[tuple[int, tuple[int, int], tuple[int, int]], ...] = (
    (0, (0x0D3E, 0x8DE2), (0x0D3E, 0xDB60)),
    (1, (0x0000, 0x0000), (0x0D3E, 0xE168)),
    (2, (0x1CC3, 0x000E), (0x0D3E, 0xDB60)),
    (3, (0x1CC3, 0x01DC), (0x0D3E, 0xE702)),
    (4, (0x1CC3, 0x04CA), (0x0D3E, 0xF0FC)),
    (5, (0x0000, 0x0000), (0x0D3E, 0xF5B0)),
    (6, (0x1CC3, 0x067C), (0x0D3E, 0xEC1A)),
    (7, (0x1CC3, 0x02EA), (0x0000, 0x0000)),
    (8, (0x1CC3, 0x08F4), (0x0D3E, 0xDB60)),
    (9, (0x1CC3, 0x010C), (0x0D3E, 0xDB60)),
)

# Call sites de playC (fachada 0x17D6E, tag "DNS\0") encontrados por busca
# direta de `lcall 0D3E:A98E` no CARMEN.EXE do deluxe. `id` e o valor
# literal empilhado antes da chamada; `None` marca id calculado em runtime.
PLAY_CALL_SITES: tuple[dict[str, object], ...] = (
    {"address": "0x0F2C", "id": 0xFFFE, "id_kind": "sentinel"},
    {"address": "0x1969", "id": 0x15, "id_kind": "literal"},
    {"address": "0x1F7C", "id": None, "id_kind": "dynamic", "expression": "[bp-6]-8"},
    {"address": "0x1F88", "id": 0x00, "id_kind": "literal"},
    {"address": "0x257D", "id": 0x21, "id_kind": "literal"},
    {"address": "0x25C5", "id": 0x24, "id_kind": "literal"},
    {"address": "0x2924", "id": 0x23, "id_kind": "literal"},
    {"address": "0x298E", "id": 0x68, "id_kind": "literal"},
    {"address": "0x3C3C", "id": 0xFFFE, "id_kind": "sentinel"},
    {"address": "0x484C", "id": 0xFFFE, "id_kind": "sentinel"},
    {"address": "0x692E", "id": 0x0C, "id_kind": "literal"},
    {"address": "0x72F7", "id": 0x0D, "id_kind": "literal"},
    {"address": "0x7350", "id": 0x0E, "id_kind": "literal"},
    {"address": "0x7435", "id": 0x12, "id_kind": "literal"},
    {"address": "0x74B7", "id": 0x0E, "id_kind": "literal"},
    {"address": "0x7512", "id": 0x10, "id_kind": "literal"},
    {"address": "0x7B0B", "id": 0x00, "id_kind": "literal"},
    {"address": "0x7B1C", "id": 0xFFFE, "id_kind": "sentinel"},
    {"address": "0x82E6", "id": None, "id_kind": "dynamic", "expression": "indice*2+2"},
    {"address": "0x88E7", "id": 0xFFFE, "id_kind": "sentinel"},
    {"address": "0x9C5D", "id": None, "id_kind": "dynamic", "expression": "[bp-2]+0x1E"},
    {"address": "0xB920", "id": 0x17, "id_kind": "literal"},
    {"address": "0xBD9E", "id": 0x67, "id_kind": "literal"},
    {"address": "0xC1D0", "id": 0x69, "id_kind": "literal"},
    {"address": "0xC2F7", "id": 0x69, "id_kind": "literal"},
    {"address": "0xC3A9", "id": 0x64, "id_kind": "literal"},
    {"address": "0xC465", "id": 0x64, "id_kind": "literal"},
    {"address": "0xC730", "id": None, "id_kind": "dynamic", "expression": "word [far ptr+1]"},
)

# Fachadas de som do binario (evidencia, sem audio). Enderecos lineares na
# imagem descompactada; a segunda coluna e' o total de call sites diretos.
SOUND_API = {
    "get_sound_data": {"address": "0x17CBC", "tag": "DNS\\0", "call_sites": 4},
    "playC": {"address": "0x17D6E", "call_sites": 28},
    "playA": {"address": "0x17CF2", "call_sites": 2},
    "playB": {"address": "0x17D2E", "call_sites": 2},
    "stop": {"address": "0x15BAF", "call_sites": 7},
    "query": {"address": "0x15C53", "call_sites": 4},
}

# Mapeamento de portas do remake -> cue 1992. So entra o que tem evidencia
# direta de call site e de lookup.
#
# Regra do lookup (provada na imagem descompactada): `get_sound_data`
# (0x17CBC -> 0x2844 -> resolvedor 0x2DD1) insere cada arquivo DNS aberto no
# inicio da lista DS:0x19E2/0x19E0; o resolvedor comeca pelo handle mais
# recente e aceita o primeiro id igual (0x2E53). Logo o ULTIMO arquivo DNS
# aberto vence duplicatas. Ordem normal de abertura: IBM_SND sempre;
# MIDISND se o bit 1 de DS:0x1A9D; DIGISND se o bit 0 (teste independente);
# MT32SND so se o bit 0 for 0. Com o CONFIG.DAT (sblast, bit 0 = 1) e o
# SETUP.DAT (covox) reais, DIGISND e' o ultimo DNS de efeitos aberto, e
# HENCH/DANGER/AUDIO/ENDS nao tem grupo DNS. Portanto id 0 -> DIGISND.
#
# key_beep: playC(0x0000) em 0x7B0B no editor de texto, depois de aceitar
# uma tecla (buffer DS:0x2FCA); tecla rejeitada usa playC(0xFFFE) em 0x7B1C.
# O lookup acima resolve para o registro 0 de DIGISND.DAT (`digi_0`).
ALIASES: dict[str, dict[str, str]] = {
    "key_beep": {
        "cue": "digi_0",
        "evidence": (
            "playC(0) em 0x7B0B depois de tecla aceita (buffer DS:0x2FCA); "
            "resolvedor DNS em 0x2DD1 percorre a lista LIFO de "
            "DS:0x19E2/DS:0x19E0 e aceita o primeiro match em 0x2E53; "
            "DIGISND.DAT e' aberto depois de IBM_SND/MIDISND com o "
            "CONFIG.DAT real, entao id 0 -> registro 0 de DIGISND.DAT"
        ),
    },
}

# Portas sem cue 1992 fiel. `flight` tem call site real (0x9C5D, id
# `[bp-2]+0x1E`, ou seja 30/31/32). Em 0x9A6A a classe e' escolhida pela
# distancia euclidiana ao quadrado entre os pares de coordenadas dos dois
# registros de cidade, comparada com T1/T2 em 0x1FA6 indexados por
# `[0x2108]` (T1={400,400,400}, T2={4900,4900,36}); a linha ativa e o par
# de coordenadas nao foram provados, entao um unico alias seria falso.
UNMAPPED_PORT_CUES: dict[str, str] = {
    "title_theme": "nenhum call site de titulo confirmado no deluxe",
    "flight": (
        "call site em 0x9C5D toca id 30/31/32 ([bp-2]+0x1E), escolhido em "
        "0x9A6A pela distancia euclidiana ao quadrado entre pares de "
        "coordenadas; T1/T2 vem de 0x1FA6 indexados por [0x2108] "
        "(T1={400,400,400}, T2={4900,4900,36}), mas a linha ativa e o par "
        "de coordenadas nao foram provados; nao ha cue unica fiel"
    ),
    "clock_tick": "nenhum tique de relogio confirmado no deluxe",
    "investigate_theme": "call sites de investigacao nao tem texto que fixe a tela",
    "investigate_arrival": "call sites de investigacao nao tem texto que fixe a tela",
    "success": "nenhum jingle de sucesso confirmado no deluxe",
    "failure": (
        "textos de resultado existem em LRTS 8070 (indices 32-63), mas "
        "nenhum call site literal de playC foi ligado a eles"
    ),
    "suspect_fled": (
        "texto de fuga existe em LRTS 8070, mas nenhum call site literal "
        "de playC foi ligado a ele"
    ),
    "henchman": (
        "grupos de animacao existem em HENCH.DAT (LSP 22000-23100), mas "
        "nao ha mapeamento provado de evento para cena"
    ),
}


class Audio1992Error(Exception):
    """Erro de formato/validacao do audio 1992."""


@dataclass(frozen=True)
class DatRecord:
    record_id: int
    offset: int
    length: int
    flags: int
    reserved: int
    checksum: int
    payload: bytes


@dataclass(frozen=True)
class DatFile:
    name: str
    groups: dict[str, tuple[DatRecord, ...]]


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _u16(data: bytes, offset: int) -> int:
    return struct.unpack_from("<H", data, offset)[0]


def _u32(data: bytes, offset: int) -> int:
    return struct.unpack_from("<I", data, offset)[0]


def parse_dat(data: bytes, name: str) -> DatFile:
    """Le um DAT do deluxe (multi-grupo) e valida trailer e checksums."""
    if len(data) < 6:
        raise Audio1992Error(f"{name}: arquivo menor que o cabecalho de 6 bytes")
    trailer_offset = _u32(data, 0)
    trailer_length = _u16(data, 4)
    if trailer_offset + trailer_length != len(data):
        raise Audio1992Error(
            f"{name}: trailer fora do fim do arquivo "
            f"(offset={trailer_offset}, tamanho={trailer_length}, "
            f"arquivo={len(data)})"
        )
    if trailer_offset < 6 or trailer_length < 2:
        raise Audio1992Error(f"{name}: trailer invalido")
    group_count = _u16(data, trailer_offset)
    if 2 + group_count * 6 > trailer_length:
        raise Audio1992Error(
            f"{name}: trailer declara {group_count} grupos, mas tem "
            f"{trailer_length} bytes"
        )
    groups: dict[str, tuple[DatRecord, ...]] = {}
    for group_index in range(group_count):
        entry = trailer_offset + 2 + group_index * 6
        tag_bytes = data[entry : entry + 4]
        try:
            tag = tag_bytes.decode("ascii")
        except UnicodeDecodeError as exc:
            raise Audio1992Error(
                f"{name}: grupo {group_index} com tag nao-ASCII"
            ) from exc
        if tag in groups:
            raise Audio1992Error(f"{name}: grupo duplicado {tag!r}")
        group_offset = _u16(data, entry + 4)
        group_start = trailer_offset + group_offset
        if group_start + 2 > trailer_offset + trailer_length:
            raise Audio1992Error(
                f"{name}: grupo {tag!r} fora do trailer (offset={group_offset})"
            )
        record_count = _u16(data, group_start)
        if group_start + 2 + record_count * 11 > trailer_offset + trailer_length:
            raise Audio1992Error(
                f"{name}: grupo {tag!r} declara {record_count} registros "
                "alem do trailer"
            )
        records: list[DatRecord] = []
        for record_index in range(record_count):
            record_entry = group_start + 2 + record_index * 11
            record_id, offset, length, flags, reserved = struct.unpack_from(
                "<HIHBH", data, record_entry
            )
            if length == 0:
                raise Audio1992Error(
                    f"{name}: registro {record_id} do grupo {tag!r} sem dados"
                )
            end = offset + 1 + length
            if offset < 6 or end > trailer_offset:
                raise Audio1992Error(
                    f"{name}: registro {record_id} do grupo {tag!r} com "
                    f"offset/tamanho invalidos ({offset}/{length})"
                )
            checksum = data[offset]
            payload = data[offset + 1 : end]
            if (checksum + sum(payload)) & 0xFF != 0xFF:
                raise Audio1992Error(
                    f"{name}: checksum invalido no registro {record_id} "
                    f"do grupo {tag!r} (0x{checksum:02x})"
                )
            records.append(
                DatRecord(record_id, offset, length, flags, reserved, checksum, payload)
            )
        records.sort(key=lambda item: item.record_id)
        groups[tag] = tuple(records)
    return DatFile(name, groups)


def _read_bits(stream: bytes, bitpos: int, count: int) -> tuple[int, int]:
    value = 0
    for _ in range(count):
        byte_index = bitpos >> 3
        if byte_index >= len(stream):
            raise Audio1992Error("DIGISND: bitstream terminou antes das amostras")
        value = (value << 1) | ((stream[byte_index] >> (7 - (bitpos & 7))) & 1)
        bitpos += 1
    return value, bitpos


def decode_digisnd(payload: bytes, record_id: int) -> tuple[bytes, dict[str, int]]:
    """Decodifica um registro DIGISND 1992 para PCM 8 bits sem sinal.

    Reusa o codec de deltas da F13a; o cabecalho de 1992 e' deslocado em
    dois bytes (contagem em +10, preditor em +12, stream em +13).
    """
    if len(payload) < 14:
        raise Audio1992Error(f"DIGISND: registro {record_id} curto demais")
    flags = payload[0]
    sample_rate = _u16(payload, 1)
    fmt = payload[3]
    auxiliary = _u16(payload, 4)
    sample_count = _u16(payload, 10)
    predictor = payload[12]
    stream = payload[13:]
    if not (flags & 0x01):
        raise Audio1992Error(
            f"DIGISND: registro {record_id} sem o bit de compressao "
            f"(flags=0x{flags:02x}); formato nao confirmado"
        )
    if fmt != 0xFF:
        raise Audio1992Error(
            f"DIGISND: registro {record_id} com formato 0x{fmt:02x} "
            "nao confirmado"
        )
    if sample_rate not in (7500, 11000):
        raise Audio1992Error(
            f"DIGISND: registro {record_id} com taxa nao confirmada "
            f"{sample_rate}"
        )
    if sample_count == 0:
        raise Audio1992Error(f"DIGISND: registro {record_id} sem amostras")
    output = bytearray([predictor])
    bitpos = 0
    state = 0
    mask = 0
    end_marker = 0
    while len(output) < sample_count:
        if state == 0:
            code, bitpos = _read_bits(stream, bitpos, 3)
            if code == 7:
                predictor = (predictor + 0x80) & 0xFF
                output.append(predictor)
            else:
                state = code + 2
                mask = (0xFC << code) & 0xFF
                end_marker = (0x02 << code) & 0xFF
        else:
            value, bitpos = _read_bits(stream, bitpos, state)
            if value == end_marker:
                state = 0
            else:
                if value & end_marker:
                    value |= mask
                predictor = (predictor + value) & 0xFF
                output.append(predictor)
    consumed = (bitpos + 7) // 8
    slack = len(stream) - consumed
    if slack < 0 or slack > 1:
        raise Audio1992Error(
            f"DIGISND: registro {record_id} com folga inesperada de "
            f"{slack} bytes no bitstream"
        )
    return bytes(output), {
        "flags": flags,
        "sample_rate": sample_rate,
        "auxiliary": auxiliary,
        "format": fmt,
        "sample_count": sample_count,
        "slack_bytes": slack,
        "bits_used": bitpos,
    }


def parse_ibm_snd(payload: bytes, record_id: int) -> dict[str, object]:
    """Valida o script de PC speaker do IBM_SND e devolve os passos."""
    if len(payload) < 5:
        raise Audio1992Error(f"IBM_SND: registro {record_id} curto demais")
    fmt = payload[0]
    if fmt != 0x00:
        raise Audio1992Error(
            f"IBM_SND: registro {record_id} com formato 0x{fmt:02x} "
            "nao confirmado"
        )
    rate_hz = _u16(payload, 1)
    body = payload[3:]
    if len(body) < 2 or struct.unpack_from("<H", body, len(body) - 2)[0] != IBM_STEP_TRAILER:
        raise Audio1992Error(
            f"IBM_SND: registro {record_id} sem o trailer 0x0012"
        )
    step_bytes = body[:-2]
    if len(step_bytes) % 3 != 0:
        raise Audio1992Error(
            f"IBM_SND: registro {record_id} com {len(step_bytes)} bytes de "
            "passos (nao multiplo de 3)"
        )
    steps: list[tuple[int, int]] = []
    for index in range(0, len(step_bytes), 3):
        divisor, duration = struct.unpack_from("<HB", step_bytes, index)
        steps.append((divisor, duration))
    return {
        "format": fmt,
        "rate_hz": rate_hz,
        "steps": steps,
        "loop": bool(payload[0] & 0x80),
    }


def render_ibm_snd(
    info: dict[str, object],
    record_id: int,
    sample_rate: int = PC_SPEAKER_SAMPLE_RATE,
) -> bytes:
    """Aproxima o PC speaker do deluxe como onda quadrada PCM 16 bits.

    O driver 0x15F9C escreve o divisor no canal 2 do PIT
    (frequencia = 1193180/divisor) e conta a duracao no handler do timer.
    O campo de taxa do registro e' usado como Hz da unidade de duracao; se
    for zero, cai para o tick padrao do BIOS (18.2065 Hz).
    """
    steps = info["steps"]
    assert isinstance(steps, list)
    rate_hz = int(info["rate_hz"])
    tick_seconds = 1.0 / float(rate_hz or PC_SPEAKER_DEFAULT_RATE_HZ)
    pcm = bytearray()
    total_seconds = 0.0
    for divisor, duration in steps:
        # O handler carrega o contador com `duration`; 0 vira 0xFF no
        # primeiro decremento, ou seja, 256 ticks. Nenhum registro real usa 0.
        ticks = duration if duration else 256
        if total_seconds > PC_SPEAKER_MAX_SECONDS:
            raise Audio1992Error(
                f"IBM_SND: registro {record_id} excede "
                f"{PC_SPEAKER_MAX_SECONDS:.0f} s"
            )
        if divisor == 0:
            seconds = ticks * tick_seconds
            sample_count = int(round(seconds * sample_rate))
            pcm.extend(b"\x00\x00" * sample_count)
            total_seconds += seconds
            continue
        if divisor < 19:
            if divisor >= 3:
                break  # comando de driver: encerra a sequencia
            continue  # divisor 1/2: ajuste de estado, sem som
        seconds = ticks * tick_seconds
        sample_count = int(round(seconds * sample_rate))
        total_seconds += seconds
        if sample_count <= 0:
            continue
        frequency = PIT_HZ / float(divisor)
        if frequency > sample_rate / 2.0:
            frequency = sample_rate / 2.0
        phase = 0
        increment = int(frequency * 0x100000000 / sample_rate)
        for _ in range(sample_count):
            level = PC_SPEAKER_AMPLITUDE if phase < 0x80000000 else -PC_SPEAKER_AMPLITUDE
            pcm += struct.pack("<h", level)
            phase = (phase + increment) & 0xFFFFFFFF
    return bytes(pcm)


def _device_values(data: bytes) -> dict[str, int]:
    if len(data) < 16:
        raise Audio1992Error("CONFIG.DAT/SETUP.DAT menor que 16 bytes")
    return {
        "sound_code": data[6],
        "music_code": data[8],
        "base_port": _u16(data, 14),
    }


def _remove_own_output(out_dir: Path) -> None:
    manifest_path = out_dir / "manifest.json"
    if out_dir.exists():
        if not out_dir.is_dir():
            raise Audio1992Error(f"{out_dir}: saida existe e nao e diretorio")
        if any(out_dir.iterdir()):
            if not manifest_path.is_file():
                raise Audio1992Error(
                    f"{out_dir}: diretório não vazio sem manifest do audio 1992"
                )
            try:
                existing = json.loads(manifest_path.read_text(encoding="utf-8"))
            except (OSError, ValueError) as exc:
                raise Audio1992Error(
                    f"{out_dir}: manifest existente invalido: {exc}"
                ) from exc
            if existing.get("format") != FORMAT_ID:
                raise Audio1992Error(
                    f"{out_dir}: manifest existente nao e do audio 1992"
                )
            shutil.rmtree(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)


def _write_output(out_dir: Path, rel_path: str, data: bytes) -> dict[str, object]:
    path = out_dir / rel_path
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return {
        "path": rel_path,
        "size": len(data),
        "sha256": _sha256(data),
    }


def _cue_name(prefix: str, record_id: int) -> str:
    return f"{prefix}_{record_id}"


def _cue_path(prefix: str, record_id: int) -> str:
    return f"audio/{prefix}_{record_id:05d}.wav.bin"


def _file_entry(name: str, data: bytes) -> dict[str, object]:
    return {"name": name, "size": len(data), "sha256": _sha256(data)}


def _group_stats(records: tuple[DatRecord, ...]) -> dict[str, object]:
    lengths = [record.length for record in records]
    return {
        "count": len(records),
        "id_min": min(record.record_id for record in records),
        "id_max": max(record.record_id for record in records),
        "length_min": min(lengths),
        "length_max": max(lengths),
        "flags": sorted({record.flags for record in records}),
        "payload_bytes": sum(lengths),
    }


def _lsp_scene(record_id: int, payload: bytes) -> tuple[int, ...]:
    if len(payload) < 2:
        raise Audio1992Error(f"AUDIO.DAT: LSP {record_id} curto demais")
    count = _u16(payload, 0)
    expected = 2 + count * 2
    if len(payload) != expected:
        raise Audio1992Error(
            f"AUDIO.DAT: LSP {record_id} tem {len(payload)} bytes, "
            f"esperado {expected} para {count} ids"
        )
    return tuple(_u16(payload, 2 + index * 2) for index in range(count))


def build_audio_pack(
    source_dir: Path,
    out_dir: Path,
    *,
    sample_rate: int = DEFAULT_SAMPLE_RATE,
) -> dict[str, object]:
    """Le os DATs do deluxe e grava o pack 1992 deterministico."""
    source_dir = source_dir.resolve()
    if not source_dir.is_dir():
        raise Audio1992Error(f"diretório de origem não encontrado: {source_dir}")
    missing = [str(source_dir / name) for name in REQUIRED_FILES if not (source_dir / name).is_file()]
    if missing:
        raise Audio1992Error(
            "arquivos de audio 1992 ausentes: " + ", ".join(missing)
        )
    raw: dict[str, bytes] = {name: (source_dir / name).read_bytes() for name in REQUIRED_FILES}
    optional: dict[str, bytes] = {
        name: (source_dir / name).read_bytes()
        for name in OPTIONAL_FILES
        if (source_dir / name).is_file()
    }
    parsed: dict[str, DatFile] = {
        name: parse_dat(raw[name], name) for name in REQUIRED_FILES
    }
    for name in (DIGI_FILE, IBM_FILE, MIDI_FILE, MT32_FILE):
        if len(parsed[name].groups) != 1 or "DNS\x00" not in parsed[name].groups:
            raise Audio1992Error(
                f"{name}: esperado um unico grupo 'DNS\\0'"
            )
    if "LSP\x00" not in parsed[AUDIO_FILE].groups:
        raise Audio1992Error(f"{AUDIO_FILE}: grupo LSP ausente")

    digi_records = parsed[DIGI_FILE].groups["DNS\x00"]
    ibm_records = parsed[IBM_FILE].groups["DNS\x00"]
    midi_records = parsed[MIDI_FILE].groups["DNS\x00"]
    mt32_records = parsed[MT32_FILE].groups["DNS\x00"]
    _remove_own_output(out_dir)

    cues: dict[str, dict[str, object]] = {}
    outputs: list[dict[str, object]] = []

    def add_output(rel_path: str, wav: bytes) -> dict[str, object]:
        output = _write_output(out_dir, rel_path, wav)
        outputs.append(output)
        return output

    for record in digi_records:
        samples, info = decode_digisnd(record.payload, record.record_id)
        rate = int(info["sample_rate"])
        pcm = audio1990.digi_to_pcm16(samples)
        wav = audio1990.wav_bytes(pcm, rate)
        name = _cue_name("digi", record.record_id)
        output = add_output(_cue_path("digi", record.record_id), wav)
        cues[name] = {
            "kind": "digitized",
            "device": "digisnd",
            "id": record.record_id,
            "sample_rate": rate,
            "channels": 1,
            "bits": 16,
            "samples": int(info["sample_count"]),
            "duration_ms": int(round(int(info["sample_count"]) * 1000 / rate)),
            "digisnd": {
                "flags": int(info["flags"]),
                "auxiliary": int(info["auxiliary"]),
                "format": int(info["format"]),
                "slack_bytes": int(info["slack_bytes"]),
            },
            **output,
        }

    for record in ibm_records:
        info = parse_ibm_snd(record.payload, record.record_id)
        pcm = render_ibm_snd(info, record.record_id, sample_rate)
        if not pcm:
            # O deluxe tem um IBM_SND com zero passos (id 14): o driver nao
            # agenda nada. Um WAV de um frame silencioso mantem a cue valida
            # sem inventar som.
            pcm = b"\x00\x00"
        wav = audio1990.wav_bytes(pcm, sample_rate)
        name = _cue_name("ibm", record.record_id)
        output = add_output(_cue_path("ibm", record.record_id), wav)
        cues[name] = {
            "kind": "pc_speaker",
            "device": "ibm_snd",
            "id": record.record_id,
            "sample_rate": sample_rate,
            "channels": 1,
            "bits": 16,
            "samples": len(pcm) // 2,
            "duration_ms": int(round(len(pcm) / 2 * 1000 / sample_rate)),
            "ibm_snd": {
                "rate_hz": int(info["rate_hz"]),
                "steps": len(info["steps"]),
                "loop": bool(info["loop"]),
            },
            **output,
        }

    for prefix, file_name, records in (
        ("midi", MIDI_FILE, midi_records),
        ("mt32", MT32_FILE, mt32_records),
    ):
        for record in records:
            if not record.payload or record.payload[0] != 0x02:
                raise Audio1992Error(
                    f"{file_name}: registro {record.record_id} sem o prefixo 0x02"
                )
            if record.payload[1:5] != b"MThd":
                raise Audio1992Error(
                    f"{file_name}: registro {record.record_id} sem MThd em +1"
                )
            try:
                smf = audio1990.parse_smf(
                    record.payload[1:],
                    f"{file_name}:{record.record_id}",
                )
            except audio1990.Audio1990Error as exc:
                raise Audio1992Error(str(exc)) from exc
            pcm = audio1990.render_smf(smf, sample_rate)
            wav = audio1990.wav_bytes(pcm, sample_rate)
            name = _cue_name(prefix, record.record_id)
            output = add_output(_cue_path(prefix, record.record_id), wav)
            cues[name] = {
                "kind": "mt32" if prefix == "mt32" else "midi",
                "device": "mt32snd" if prefix == "mt32" else "midisnd",
                "id": record.record_id,
                "sample_rate": sample_rate,
                "channels": 1,
                "bits": 16,
                "samples": len(pcm) // 2,
                "duration_ms": int(round(len(pcm) / 2 * 1000 / sample_rate)),
                "smf": {
                    "format": smf.fmt,
                    "division": smf.division,
                    "tracks": len({note.channel for note in smf.notes}),
                    "notes": len(smf.notes),
                    "end_tick": smf.end_tick,
                },
                **output,
            }

    # Resolucao de um id logico para a cue preferida de cada cena LSP.
    # A ordem e' apenas de apresentacao: DIGISND (efeito digital) antes de
    # MIDISND/MT32 (musica) e IBM_SND (PC speaker). Nao substitui a escolha
    # de dispositivo do binario, que carrega arquivos conforme CONFIG.DAT.
    by_id: dict[int, list[str]] = {}
    for name, entry in cues.items():
        by_id.setdefault(int(entry["id"]), []).append(name)
    priority = {"digi": 0, "midi": 1, "mt32": 2, "ibm": 3}

    def preferred(id_value: int) -> str:
        names = by_id.get(id_value, [])
        if not names:
            return ""
        names = sorted(names, key=lambda value: priority[value.split("_", 1)[0]])
        return names[0]

    scenes: dict[str, dict[str, object]] = {}
    for record in parsed[AUDIO_FILE].groups["LSP\x00"]:
        ids = _lsp_scene(record.record_id, record.payload)
        resolved = [preferred(id_value) for id_value in ids]
        scenes[f"scene_{record.record_id}"] = {
            "ids": list(ids),
            "cues": [cue for cue in resolved if cue],
            "unresolved": [
                id_value for id_value, cue in zip(ids, resolved) if not cue
            ],
        }

    # Estatisticas dos grupos que nao sao audio renderizavel (RCS/PAHS/LPHS)
    # e do grupo LSP: apenas tamanhos/ids/hashes, sem conteudo.
    audio_groups: dict[str, object] = {}
    for tag, records in parsed[AUDIO_FILE].groups.items():
        stats = _group_stats(records)
        if tag == "LSP\x00":
            stats["kind"] = "cue-list"
        else:
            stats["kind"] = "opaque-script"
        audio_groups[tag.strip("\x00")] = stats

    device_selection: dict[str, object] = {
        "config_offsets": {
            "sound_code": 6,
            "music_code": 8,
            "base_port_word": 14,
        },
        "codes": {str(code): label for code, label in DEVICE_CODES.items()},
        "autodetect_order": list(AUTODETECT_ORDER),
        "driver_table": [
            {
                "code": code,
                "sfx": f"{sfx[0]:04X}:{sfx[1]:04X}",
                "music": f"{music[0]:04X}:{music[1]:04X}",
            }
            for code, sfx, music in DRIVER_TABLE
        ],
        "evidence": [
            "CARMEN.EXE 0x025A-0x02F7: carrega ibm_snd sempre; midisnd se "
            "bit1 de [0x1A9D]; digisnd se bit0; senao mt32snd se "
            "[0x1F66]+2 != 0 ou [0x1A9C] == 1",
            "CARMEN.EXE 0x15E84/0x15F07/0x15F9C: escolhe o motor por "
            "dados[0]&3 (PCM / musica / PC speaker)",
            "DS:0x1B24: ordem de autodeteccao 03 07 05 04 09 0A 06 01",
            "DS:0x1AD4: tabela de drivers, dois far pointers por codigo",
            "CONFIG.DAT bytes 6/8 e palavra +14; SETUP.DAT tem o mesmo layout",
        ],
        "files": {
            "pcm": DIGI_FILE,
            "pc_speaker": IBM_FILE,
            "music": MIDI_FILE,
            "mt32": MT32_FILE,
            "clues": AUDIO_FILE,
        },
        "fallback": (
            "o binario so abre MT32SND.DAT quando o bit0 (PCM) esta limpo e "
            "([0x1F66]+2 != 0 ou [0x1A9C] == 1); a prioridade do lookup DNS "
            "entre arquivos abertos nao foi provada"
        ),
        "config": None,
        "setup": None,
    }
    for name, target in ((CONFIG_FILE, "config"), (SETUP_FILE, "setup")):
        data = optional.get(name)
        if data is None:
            continue
        try:
            values = _device_values(data)
        except Audio1992Error as exc:
            raise Audio1992Error(f"{name}: {exc}") from exc
        device_selection[target] = {
            "file": _file_entry(name, data),
            **values,
            "sound_name": DEVICE_CODES.get(values["sound_code"], "desconhecido"),
            "music_name": DEVICE_CODES.get(values["music_code"], "desconhecido"),
        }

    aliases = {
        name: dict(value)
        for name, value in ALIASES.items()
        if str(value["cue"]) in cues
    }
    manifest: dict[str, object] = {
        "format": FORMAT_ID,
        "format_version": FORMAT_VERSION,
        "generator": "tools/build_resource_pack.py",
        "source": {
            "kind": "carmen-sandiego-1992-source",
            "root": SOURCE_ID,
            "files": [_file_entry(name, raw[name]) for name in REQUIRED_FILES]
            + [_file_entry(name, optional[name]) for name in OPTIONAL_FILES if name in optional],
        },
        "renderer": {
            "kind": RENDERER_ID,
            "version": RENDERER_VERSION,
            "sample_rate": sample_rate,
            "channels": 1,
            "bits": 16,
            "soundfont": None,
            "license": (
                "sintetizador proprio, sem samples de terceiros; "
                "ver reference/audio/README.md"
            ),
        },
        "container": {
            "header": "u32 trailer_offset + u16 trailer_length",
            "trailer": (
                "u16 n_groups + n_groups * {tag[4], u16 group_offset} "
                "(offset relativo ao trailer)"
            ),
            "group": "u16 count + count * 11 bytes",
            "record": (
                "u16 id, u32 offset, u16 length, u8 flags, u16 reserved; "
                "checksum em offset, payload em offset+1..offset+1+length"
            ),
            "checksum": "(checksum + sum(payload)) & 0xFF == 0xFF",
            "audio_dat_groups": audio_groups,
        },
        "device_selection": device_selection,
        "sound_api": SOUND_API,
        "events": {
            "play_sites": [dict(site) for site in PLAY_CALL_SITES],
            "evidence": (
                "busca de `lcall 0D3E:A98E` no CARMEN.EXE do deluxe; o "
                "argumento e' o id empilhado imediatamente antes da chamada. "
                "Nomes semanticos nao foram inferidos quando nao ha texto ou "
                "rotina vizinha que os fixe."
            ),
        },
        "counts": {
            "digital": len(digi_records),
            "pc_speaker": len(ibm_records),
            "midi": len(midi_records),
            "mt32": len(mt32_records),
            "cues": len(cues),
            "scenes": len(scenes),
            "call_sites": len(PLAY_CALL_SITES),
            "outputs": len(outputs),
        },
        "aliases": aliases,
        "unmapped_port_cues": dict(UNMAPPED_PORT_CUES),
        "scenes": scenes,
        "cues": cues,
        "outputs": sorted(outputs, key=lambda entry: str(entry["path"])),
    }
    manifest_data = (
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n"
    ).encode("utf-8")
    (out_dir / "manifest.json").write_bytes(manifest_data)
    return {
        "out": str(out_dir),
        "source": str(source_dir),
        "digital": len(digi_records),
        "pc_speaker": len(ibm_records),
        "midi": len(midi_records),
        "mt32": len(mt32_records),
        "cues": len(cues),
        "scenes": len(scenes),
        "call_sites": len(PLAY_CALL_SITES),
        "outputs": len(outputs),
        "manifest_sha256": _sha256(manifest_data),
        "files_sha256": {name: _sha256(raw[name]) for name in REQUIRED_FILES},
    }

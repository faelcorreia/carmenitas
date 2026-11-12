#!/usr/bin/env python3
"""Decodifica o audio da versao enhanced 1990 e monta um pack opcional.

O jogo original nao e distribuido com o projeto. Este modulo so le a copia
local do usuario (`MIDISND.DAT`/`DIGISND.DAT`) e grava WAVs em
`godot/assets/generated/audio-1990/` (ignorado pelo git). Nenhum audio do
original e versionado.

Formatos confirmados por disassembly estatico e leitura dos dados:

DAT 1990 (MIDISND.DAT/DIGISND.DAT)
    cabecalho: u32 offset_do_trailer + u16 tamanho_do_trailer
    trailer:   u16 quantidade + quantidade * {u16 id, u32 offset, u16 tamanho}
    registro:  byte de checksum + `tamanho` bytes de dados
               (checksum + soma(dados)) & 0xFF == 0xFF

MIDISND
    dados[0] == 0x02; o SMF comeca em dados[1] (arquivo: offset+2).

DIGISND
    dados[0] flags (bit0 = comprimido; bit7 observado, papel desconhecido)
    dados[1:3] u16 taxa (11000 ou 8000)
    dados[3:5] u16 tamanho (preenchido na descompressao)
    dados[5:7] u16 loop (?)
    dados[7]   formato (0xFF comprimido)
    dados[8:10] u16 quantidade de amostras descomprimidas
    dados[10]  amostra inicial / preditor
    dados[11:] bitstream MSB-first de deltas cumulativos em grupos

O codec foi confirmado no decoder do proprio binario (segmento 0xE4,
linear 0x7140) e nos 17 registros reais: todos decodificam a quantidade
declarada, com no maximo um byte de folga no fim do stream.

MIDI: renderizador proprio determinista (aproximacao OPL2/AdLib de dois
operadores). Nao usa soundfont nem samples de terceiros.
"""
from __future__ import annotations

import hashlib
import json
import math
import shutil
import struct
from dataclasses import dataclass
from pathlib import Path

FORMAT_ID = "carmen-sandiego-1990-audio-pack"
FORMAT_VERSION = 1
RENDERER_ID = "carmen-opl2-approx"
RENDERER_VERSION = 1
DEFAULT_SAMPLE_RATE = 22050

MIDI_FILE = "MIDISND.DAT"
DIGI_FILE = "DIGISND.DAT"
# Identificador estavel da variante; nunca gravar o caminho absoluto da copia
# local no manifest, senao a saida deixa de ser reproduzivel entre maquinas.
SOURCE_ID = "enhanced-1990-vga"

# Mapeamento porta -> cue 1990. So entram eventos com evidencia de call site
# e texto/contexto no binario 1990 (ver reference/audio/README.md).
ALIASES: dict[str, dict[str, str]] = {
    "key_beep": {
        "cue": "id_211",
        "evidence": (
            "0xE1C2 e 0xE315 (rotina de entrada de texto: backspace/tecla "
            "normal); id 211 e digital, ~0,18 s"
        ),
    },
    "suspect_fled": {
        "cue": "id_226",
        "evidence": (
            "0x11F61 logo depois do ramo que desenha a mensagem de fuga do "
            "suspeito (DS:2234/DS:223F)"
        ),
    },
    "failure": {
        "cue": "id_225",
        "evidence": (
            "0x11EEF no ramo da mensagem de fracasso por tempo de "
            "investigacao (DS:21BE/DS:21CB)"
        ),
    },
}

RANDOM_GROUPS: dict[str, dict[str, object]] = {
    "henchman": {
        "cues": ["id_218", "id_219", "id_220", "id_221"],
        "evidence": (
            "0x1328A: play 218 + rng(3); o mesmo ramo desenha a mensagem "
            "de capanga (DS:26EA) em 0x13329"
        ),
    },
}

# Cues do port que nao tem equivalente confirmado no 1990. Ficam mudos no
# pack 1990 em vez de receber um mapeamento inventado.
UNMAPPED_PORT_CUES: dict[str, str] = {
    "title_theme": "nenhum call site de titulo confirmado no 1990",
    "flight": "nenhum efeito de viagem confirmado no 1990",
    "clock_tick": "nenhum tique de relogio confirmado no 1990",
    "investigate_theme": "0x12EDD/0x13050 nao tem texto que fixe a tela",
    "investigate_arrival": "0x12EDD/0x13050 nao tem texto que fixe a tela",
    "success": "cadeia 227/229/203 tem semantica de desfecho apenas parcial",
}


class Audio1990Error(Exception):
    """Erro de formato/validacao do audio 1990."""


@dataclass(frozen=True)
class DatRecord:
    record_id: int
    offset: int
    length: int
    checksum: int
    payload: bytes


@dataclass(frozen=True)
class SmfNote:
    start_tick: int
    end_tick: int
    note: int
    velocity: int
    program: int
    channel: int


@dataclass
class SmfData:
    name: str
    fmt: int
    division: int
    tempo_events: list[tuple[int, int]]
    notes: list[SmfNote]
    end_tick: int


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def parse_dat(data: bytes, name: str) -> list[DatRecord]:
    """Le um DAT 1990 e valida o trailer e todos os checksums."""
    if len(data) < 6:
        raise Audio1990Error(f"{name}: arquivo menor que o cabecalho de 6 bytes")
    trailer_offset, trailer_length = struct.unpack_from("<IH", data, 0)
    if trailer_offset + trailer_length != len(data):
        raise Audio1990Error(
            f"{name}: trailer fora do fim do arquivo "
            f"(offset={trailer_offset}, tamanho={trailer_length}, "
            f"arquivo={len(data)})"
        )
    if trailer_offset < 6 or trailer_length < 2:
        raise Audio1990Error(f"{name}: trailer invalido")
    count = struct.unpack_from("<H", data, trailer_offset)[0]
    if 2 + count * 8 != trailer_length:
        raise Audio1990Error(
            f"{name}: trailer declara {count} registros, mas tem "
            f"{trailer_length} bytes"
        )
    records: list[DatRecord] = []
    for index in range(count):
        entry_offset = trailer_offset + 2 + index * 8
        record_id, offset, length = struct.unpack_from("<HIH", data, entry_offset)
        if offset < 6 or length == 0:
            raise Audio1990Error(
                f"{name}: registro {record_id} com offset/tamanho invalido "
                f"({offset}/{length})"
            )
        end = offset + 1 + length
        if end > trailer_offset:
            raise Audio1990Error(
                f"{name}: registro {record_id} termina em {end}, "
                f"depois do trailer ({trailer_offset})"
            )
        checksum = data[offset]
        payload = data[offset + 1 : end]
        if (checksum + sum(payload)) & 0xFF != 0xFF:
            raise Audio1990Error(
                f"{name}: checksum invalido no registro {record_id} "
                f"(0x{checksum:02x})"
            )
        records.append(DatRecord(record_id, offset, length, checksum, payload))
    return records


def _read_bits(stream: bytes, bitpos: int, count: int) -> tuple[int, int]:
    value = 0
    for _ in range(count):
        byte_index = bitpos >> 3
        if byte_index >= len(stream):
            raise Audio1990Error("DIGISND: bitstream terminou antes das amostras")
        value = (value << 1) | ((stream[byte_index] >> (7 - (bitpos & 7))) & 1)
        bitpos += 1
    return value, bitpos


def decode_digisnd(payload: bytes, record_id: int) -> tuple[bytes, dict[str, int]]:
    """Decodifica um registro DIGISND para PCM 8 bits sem sinal."""
    if len(payload) < 11:
        raise Audio1990Error(f"DIGISND: registro {record_id} curto demais")
    flags = payload[0]
    sample_rate = struct.unpack_from("<H", payload, 1)[0]
    length = struct.unpack_from("<H", payload, 3)[0]
    loop = struct.unpack_from("<H", payload, 5)[0]
    fmt = payload[7]
    sample_count = struct.unpack_from("<H", payload, 8)[0]
    predictor = payload[10]
    stream = payload[11:]
    if not (flags & 0x01):
        raise Audio1990Error(
            f"DIGISND: registro {record_id} sem o bit de compressao "
            f"(flags=0x{flags:02x}); formato nao confirmado"
        )
    if fmt != 0xFF:
        raise Audio1990Error(
            f"DIGISND: registro {record_id} com formato 0x{fmt:02x} "
            "nao confirmado"
        )
    if sample_count == 0:
        raise Audio1990Error(f"DIGISND: registro {record_id} sem amostras")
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
        raise Audio1990Error(
            f"DIGISND: registro {record_id} com folga inesperada de "
            f"{slack} bytes no bitstream"
        )
    return bytes(output), {
        "flags": flags,
        "sample_rate": sample_rate,
        "length": length,
        "loop": loop,
        "format": fmt,
        "sample_count": sample_count,
        "slack_bytes": slack,
        "bits_used": bitpos,
    }


def _read_varlen(data: bytes, offset: int) -> tuple[int, int]:
    value = 0
    for _ in range(4):
        if offset >= len(data):
            raise Audio1990Error("SMF: delta-time truncado")
        byte = data[offset]
        offset += 1
        value = (value << 7) | (byte & 0x7F)
        if not byte & 0x80:
            return value, offset
    raise Audio1990Error("SMF: delta-time com mais de 4 bytes")


def parse_smf(data: bytes, name: str) -> SmfData:
    """Le um SMF formato 1 e devolve notas absolutas em ticks."""
    if data[:4] != b"MThd":
        raise Audio1990Error(f"{name}: SMF sem cabecalho MThd")
    header_length = struct.unpack_from(">I", data, 4)[0]
    if header_length < 6 or 8 + header_length > len(data):
        raise Audio1990Error(f"{name}: MThd invalido")
    fmt, track_count, division = struct.unpack_from(">HHH", data, 8)
    if fmt not in (0, 1):
        raise Audio1990Error(f"{name}: formato SMF {fmt} nao suportado")
    if division & 0x8000:
        raise Audio1990Error(f"{name}: divisao SMPTE nao suportada")
    if division == 0:
        raise Audio1990Error(f"{name}: divisao zero")
    offset = 8 + header_length
    tempo_events: list[tuple[int, int]] = []
    notes: list[SmfNote] = []
    end_tick = 0
    for track_index in range(track_count):
        if data[offset : offset + 4] != b"MTrk":
            raise Audio1990Error(f"{name}: trilha {track_index} sem MTrk")
        track_length = struct.unpack_from(">I", data, offset + 4)[0]
        start = offset + 8
        end = start + track_length
        if end > len(data):
            raise Audio1990Error(f"{name}: trilha {track_index} truncada")
        tick = 0
        cursor = start
        running_status = 0
        program_by_channel: dict[int, int] = {}
        active: dict[tuple[int, int], list[tuple[int, int, int]]] = {}
        while cursor < end:
            delta, cursor = _read_varlen(data, cursor)
            tick += delta
            if cursor >= end:
                raise Audio1990Error(f"{name}: trilha {track_index} truncada")
            status = data[cursor]
            if status & 0x80:
                cursor += 1
                if status < 0xF0:
                    running_status = status
            else:
                if running_status == 0:
                    raise Audio1990Error(
                        f"{name}: running status sem status anterior"
                    )
                status = running_status
            if status == 0xFF:
                if cursor >= end:
                    raise Audio1990Error(f"{name}: meta evento truncado")
                meta_type = data[cursor]
                cursor += 1
                meta_length, cursor = _read_varlen(data, cursor)
                meta = data[cursor : cursor + meta_length]
                if len(meta) != meta_length:
                    raise Audio1990Error(f"{name}: meta evento truncado")
                cursor += meta_length
                if meta_type == 0x51 and meta_length == 3:
                    tempo = (meta[0] << 16) | (meta[1] << 8) | meta[2]
                    if tempo > 0:
                        tempo_events.append((tick, tempo))
                elif meta_type == 0x2F:
                    end_tick = max(end_tick, tick)
                    break
                continue
            if status in (0xF0, 0xF7):
                sysex_length, cursor = _read_varlen(data, cursor)
                cursor += sysex_length
                if cursor > end:
                    raise Audio1990Error(f"{name}: sysex truncado")
                continue
            kind = status & 0xF0
            channel = status & 0x0F
            data_length = 1 if kind in (0xC0, 0xD0) else 2
            if cursor + data_length > end:
                raise Audio1990Error(f"{name}: evento MIDI truncado")
            first = data[cursor]
            second = data[cursor + 1] if data_length == 2 else 0
            cursor += data_length
            if kind == 0x90:
                if second == 0:
                    _close_note(active, notes, channel, first, tick)
                else:
                    active.setdefault((channel, first), []).append(
                        (tick, second, program_by_channel.get(channel, 0))
                    )
            elif kind == 0x80:
                _close_note(active, notes, channel, first, tick)
            elif kind == 0xC0:
                program_by_channel[channel] = first
        for (channel, note), starts in active.items():
            for start_tick, velocity, program in starts:
                notes.append(
                    SmfNote(start_tick, tick, note, velocity, program, channel)
                )
        end_tick = max(end_tick, tick)
        offset = end
    if track_count == 0:
        raise Audio1990Error(f"{name}: SMF sem trilhas")
    notes.sort(key=lambda note: (note.start_tick, note.channel, note.note))
    tempo_events.sort()
    return SmfData(name, fmt, division, tempo_events, notes, end_tick)


def _close_note(
    active: dict[tuple[int, int], list[tuple[int, int, int]]],
    notes: list[SmfNote],
    channel: int,
    note: int,
    tick: int,
) -> None:
    starts = active.get((channel, note))
    if not starts:
        return
    start_tick, velocity, program = starts.pop()
    if tick > start_tick:
        notes.append(SmfNote(start_tick, tick, note, velocity, program, channel))


def _tick_seconds(smf: SmfData) -> list[float]:
    """Converte cada tick absoluto relevante em segundos (mapa de tempo)."""
    tempo = 500000
    points: list[tuple[int, float]] = []
    for tick, new_tempo in smf.tempo_events:
        points.append((tick, tempo))
        tempo = new_tempo
    points.append((smf.end_tick, tempo))
    if not points or points[0][0] != 0:
        points.insert(0, (0, 500000))
    # Converte ticks em segundos, acumulando por trecho de tempo.
    def seconds_at(target_tick: int) -> float:
        seconds = 0.0
        last_tick = 0
        current_tempo = 500000
        for tick, next_tempo in points:
            if tick >= target_tick:
                break
            seconds += (tick - last_tick) * current_tempo / smf.division / 1_000_000.0
            last_tick = tick
            current_tempo = next_tempo
        seconds += (target_tick - last_tick) * current_tempo / smf.division / 1_000_000.0
        return seconds

    samples: list[float] = []
    for tick in sorted({note.start_tick for note in smf.notes} | {note.end_tick for note in smf.notes}):
        samples.append(seconds_at(tick))
    return samples


def smf_duration_seconds(smf: SmfData) -> float:
    tempo = 500000
    last_tick = 0
    seconds = 0.0
    for tick, new_tempo in smf.tempo_events:
        if tick > last_tick:
            seconds += (tick - last_tick) * tempo / smf.division / 1_000_000.0
            last_tick = tick
        tempo = new_tempo
    if smf.end_tick > last_tick:
        seconds += (smf.end_tick - last_tick) * tempo / smf.division / 1_000_000.0
    return seconds


# ---------------------------------------------------------------------------
# Renderizador OPL2 aproximado (dois operadores, 22050 Hz mono)
# ---------------------------------------------------------------------------

# programa GM -> (razao do modulador, indice de FM, ataque s, decay s,
#                  sustain, release s)
_PROGRAM_VOICES: dict[int, tuple[float, float, float, float, float, float]] = {
    0: (1.0, 1.1, 0.004, 0.180, 0.55, 0.090),   # piano
    1: (2.0, 0.9, 0.004, 0.220, 0.50, 0.100),   # piano eletrico
    4: (1.0, 1.8, 0.004, 0.120, 0.60, 0.080),   # orgao
    5: (1.0, 1.4, 0.006, 0.160, 0.60, 0.090),   # cravo
    6: (1.0, 1.6, 0.006, 0.140, 0.55, 0.090),   # cravo
    7: (1.0, 1.6, 0.006, 0.150, 0.55, 0.090),   # clavicordio
    8: (2.0, 1.2, 0.004, 0.180, 0.55, 0.100),   # celesta
    9: (2.0, 1.0, 0.004, 0.200, 0.50, 0.110),   # glockenspiel
    10: (2.0, 1.3, 0.003, 0.170, 0.50, 0.100),  # caixa de musica
    11: (2.0, 0.9, 0.004, 0.190, 0.55, 0.110),  # vibrafone
    19: (1.0, 1.4, 0.010, 0.250, 0.65, 0.120),  # orgao de igreja
    32: (1.0, 1.0, 0.010, 0.300, 0.70, 0.120),  # baixo acustico
    33: (1.0, 1.2, 0.008, 0.260, 0.65, 0.110),  # baixo eletrico
    48: (1.0, 1.0, 0.030, 0.400, 0.75, 0.180),  # cordas
    49: (1.0, 1.0, 0.040, 0.420, 0.75, 0.200),  # cordas
    56: (1.0, 1.8, 0.008, 0.200, 0.60, 0.100),  # trompete
    57: (1.0, 1.8, 0.008, 0.200, 0.60, 0.100),  # trombone
    60: (2.0, 1.5, 0.006, 0.180, 0.55, 0.100),  # trompa
    61: (2.0, 1.6, 0.008, 0.200, 0.60, 0.110),  # tuba
    71: (1.0, 2.0, 0.005, 0.150, 0.45, 0.080),  # clarinete
    72: (1.0, 1.8, 0.005, 0.160, 0.45, 0.080),  # oboe
    73: (1.0, 1.4, 0.030, 0.240, 0.65, 0.150),  # flauta
    80: (2.0, 1.6, 0.004, 0.180, 0.55, 0.100),  # lead square
    81: (2.0, 1.2, 0.004, 0.180, 0.55, 0.100),  # lead saw
}


def _voice_for(program: int, channel: int, note: int) -> tuple[float, float, float, float, float, float, bool]:
    if channel == 9:
        return (2.0, 1.6, 0.002, 0.090, 0.05, 0.070, True)
    params = _PROGRAM_VOICES.get(program)
    if params is None:
        # Aproximacao para programas sem tabela: separa graves/agudos.
        if note < 48:
            params = (1.0, 1.2, 0.010, 0.260, 0.65, 0.120)
        elif note < 72:
            params = (1.0, 1.3, 0.010, 0.220, 0.60, 0.110)
        else:
            params = (2.0, 1.0, 0.008, 0.180, 0.55, 0.100)
    return (*params, False)


def render_smf(smf: SmfData, sample_rate: int = DEFAULT_SAMPLE_RATE) -> bytes:
    """Renderiza o SMF em PCM 16 bits mono little-endian."""
    if not smf.notes:
        raise Audio1990Error(f"{smf.name}: SMF sem notas")
    note_seconds = _tick_seconds(smf)
    tick_to_seconds = {
        tick: note_seconds[index]
        for index, tick in enumerate(
            sorted({note.start_tick for note in smf.notes} | {note.end_tick for note in smf.notes})
        )
    }
    duration = smf_duration_seconds(smf)
    tail = 0.35
    total = int(math.ceil((duration + tail) * sample_rate))
    if total <= 0:
        raise Audio1990Error(f"{smf.name}: duracao invalida")
    mix = [0.0] * total
    two_pi = 2.0 * math.pi
    for note in smf.notes:
        start_s = tick_to_seconds[note.start_tick]
        end_s = tick_to_seconds[note.end_tick]
        start_sample = max(0, int(round(start_s * sample_rate)))
        end_sample = min(total, int(round(end_s * sample_rate)))
        if end_sample <= start_sample:
            continue
        ratio, index, attack, decay, sustain, release, percussion = _voice_for(
            note.program, note.channel, note.note
        )
        gate_s = max(0.01, end_s - start_s)
        amplitude = 0.16 * (note.velocity / 127.0)
        if percussion:
            amplitude *= 0.9
        # Frequencia: percussao usa uma altura deterministica derivada do note;
        # os demais usam temperamento igual.
        if percussion:
            frequency = 80.0 + (note.note % 12) * 55.0
        else:
            frequency = 440.0 * (2.0 ** ((note.note - 69) / 12.0))
        phase_c = 0.0
        phase_m = 0.0
        inc_c = two_pi * frequency / sample_rate
        inc_m = inc_c * ratio
        # Ruido deterministico para percussao (xorshift de 32 bits).
        noise_state = (note.note * 2654435761 + start_sample * 2246822519) & 0xFFFFFFFF
        noise_lp = 0.0
        for sample_index in range(start_sample, end_sample):
            t = (sample_index - start_sample) / sample_rate
            if t < attack:
                env = t / attack
            elif t < attack + decay:
                env = 1.0 - (1.0 - sustain) * ((t - attack) / decay)
            else:
                env = sustain
            if t > gate_s:
                env *= max(0.0, 1.0 - (t - gate_s) / release)
            if env <= 0.0:
                continue
            if percussion:
                noise_state ^= (noise_state << 13) & 0xFFFFFFFF
                noise_state ^= noise_state >> 17
                noise_state ^= (noise_state << 5) & 0xFFFFFFFF
                raw = ((noise_state & 0xFFFF) / 32768.0) - 1.0
                noise_lp += 0.35 * (raw - noise_lp)
                value = noise_lp * env
            else:
                mod = index * env * math.sin(phase_m)
                value = math.sin(phase_c + mod) * env
                phase_c += inc_c
                phase_m += inc_m
            mix[sample_index] += value * amplitude
    pcm = bytearray(total * 2)
    for index, value in enumerate(mix):
        if value > 1.0:
            value = 1.0
        elif value < -1.0:
            value = -1.0
        sample = int(round(value * 32767.0))
        struct.pack_into("<h", pcm, index * 2, sample)
    return bytes(pcm)


def digi_to_pcm16(samples: bytes) -> bytes:
    """Converte PCM 8 bits sem sinal do DIGISND em PCM 16 bits com sinal."""
    out = bytearray(len(samples) * 2)
    for index, value in enumerate(samples):
        signed = (value - 128) << 8
        struct.pack_into("<h", out, index * 2, signed)
    return bytes(out)


def wav_bytes(pcm: bytes, sample_rate: int, channels: int = 1) -> bytes:
    """WAV PCM 16 bits little-endian."""
    if channels < 1:
        raise Audio1990Error("WAV: canais invalidos")
    block_align = channels * 2
    byte_rate = sample_rate * block_align
    header = struct.pack(
        "<4sI4s4sIHHIIHH4sI",
        b"RIFF",
        36 + len(pcm),
        b"WAVE",
        b"fmt ",
        16,
        1,
        channels,
        sample_rate,
        byte_rate,
        block_align,
        16,
        b"data",
        len(pcm),
    )
    return header + pcm


def _remove_own_output(out_dir: Path) -> None:
    manifest_path = out_dir / "manifest.json"
    if out_dir.exists():
        if not out_dir.is_dir():
            raise Audio1990Error(f"{out_dir}: saida existe e nao e diretorio")
        if any(out_dir.iterdir()):
            if not manifest_path.is_file():
                raise Audio1990Error(
                    f"{out_dir}: diretório não vazio sem manifest do audio 1990"
                )
            try:
                existing = json.loads(manifest_path.read_text(encoding="utf-8"))
            except (OSError, ValueError) as exc:
                raise Audio1990Error(
                    f"{out_dir}: manifest existente invalido: {exc}"
                ) from exc
            if existing.get("format") != FORMAT_ID:
                raise Audio1990Error(
                    f"{out_dir}: manifest existente nao e do audio 1990"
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


def build_audio_pack(
    source_dir: Path,
    out_dir: Path,
    *,
    sample_rate: int = DEFAULT_SAMPLE_RATE,
) -> dict[str, object]:
    """Le MIDISND.DAT/DIGISND.DAT e grava o pack 1990 deterministico."""
    source_dir = source_dir.resolve()
    if not source_dir.is_dir():
        raise Audio1990Error(f"diretório de origem não encontrado: {source_dir}")
    midi_path = source_dir / MIDI_FILE
    digi_path = source_dir / DIGI_FILE
    missing = [str(path) for path in (midi_path, digi_path) if not path.is_file()]
    if missing:
        raise Audio1990Error(
            "arquivos de audio 1990 ausentes: " + ", ".join(missing)
        )
    midi_data = midi_path.read_bytes()
    digi_data = digi_path.read_bytes()
    midi_records = parse_dat(midi_data, MIDI_FILE)
    digi_records = parse_dat(digi_data, DIGI_FILE)
    _remove_own_output(out_dir)

    cues: dict[str, dict[str, object]] = {}
    outputs: list[dict[str, object]] = []
    for record in sorted(midi_records, key=lambda item: item.record_id):
        if not record.payload or record.payload[0] != 0x02:
            raise Audio1990Error(
                f"{MIDI_FILE}: registro {record.record_id} sem o prefixo 0x02"
            )
        smf = parse_smf(
            record.payload[1:],
            f"{MIDI_FILE}:{record.record_id}",
        )
        pcm = render_smf(smf, sample_rate)
        rel_path = f"audio/midi_{record.record_id:03d}.wav.bin"
        wav = wav_bytes(pcm, sample_rate)
        output = _write_output(out_dir, rel_path, wav)
        outputs.append(output)
        cues[f"id_{record.record_id}"] = {
            "kind": "midi",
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
    for record in sorted(digi_records, key=lambda item: item.record_id):
        samples, info = decode_digisnd(record.payload, record.record_id)
        rate = int(info["sample_rate"])
        if rate not in (8000, 11000):
            raise Audio1990Error(
                f"{DIGI_FILE}: registro {record.record_id} com taxa "
                f"inesperada {rate}"
            )
        pcm = digi_to_pcm16(samples)
        rel_path = f"audio/digi_{record.record_id:03d}.wav.bin"
        wav = wav_bytes(pcm, rate)
        output = _write_output(out_dir, rel_path, wav)
        outputs.append(output)
        cues[f"id_{record.record_id}"] = {
            "kind": "digitized",
            "id": record.record_id,
            "sample_rate": rate,
            "channels": 1,
            "bits": 16,
            "samples": int(info["sample_count"]),
            "duration_ms": int(round(int(info["sample_count"]) * 1000 / rate)),
            "digisnd": {
                "flags": int(info["flags"]),
                "length": int(info["length"]),
                "loop": int(info["loop"]),
                "format": int(info["format"]),
                "slack_bytes": int(info["slack_bytes"]),
            },
            **output,
        }

    aliases = {
        name: dict(value)
        for name, value in ALIASES.items()
        if str(value["cue"]) in cues
    }
    groups: dict[str, dict[str, object]] = {}
    for name, value in RANDOM_GROUPS.items():
        group_cues = [str(cue) for cue in value["cues"] if str(cue) in cues]
        if group_cues:
            groups[name] = {
                "cues": group_cues,
                "evidence": str(value["evidence"]),
            }

    manifest: dict[str, object] = {
        "format": FORMAT_ID,
        "format_version": FORMAT_VERSION,
        "generator": "tools/build_resource_pack.py",
        "source": {
            "kind": "carmen-sandiego-1990-source",
            "root": SOURCE_ID,
            "files": [
                {
                    "name": MIDI_FILE,
                    "size": len(midi_data),
                    "sha256": _sha256(midi_data),
                },
                {
                    "name": DIGI_FILE,
                    "size": len(digi_data),
                    "sha256": _sha256(digi_data),
                },
            ],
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
        "counts": {
            "midi": len(midi_records),
            "digitized": len(digi_records),
            "cues": len(cues),
            "random_groups": len(groups),
            "outputs": len(outputs),
        },
        "aliases": aliases,
        "random_groups": groups,
        "unmapped_port_cues": dict(UNMAPPED_PORT_CUES),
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
        "midi": len(midi_records),
        "digitized": len(digi_records),
        "cues": len(cues),
        "random_groups": len(groups),
        "outputs": len(outputs),
        "manifest_sha256": _sha256(manifest_data),
        "midi_sha256": _sha256(midi_data),
        "digi_sha256": _sha256(digi_data),
    }

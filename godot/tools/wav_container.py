"""Shared GRT-036 RIFF walker and canonical PCM16 writer/validator."""
from __future__ import annotations

import struct


def read_chunks(payload: bytes, label: str = "WAV") -> list[tuple[bytes, bytes]]:
    if len(payload) < 12 or payload[:4] != b"RIFF" or payload[8:12] != b"WAVE":
        raise ValueError(f"{label}: missing RIFF/WAVE header")
    if struct.unpack_from("<I", payload, 4)[0] + 8 != len(payload):
        raise ValueError(f"{label}: RIFF size mismatch")
    chunks = []
    offset = 12
    while offset + 8 <= len(payload):
        tag, size = struct.unpack_from("<4sI", payload, offset)
        start = offset + 8
        end = start + size
        if end > len(payload):
            raise ValueError(f"{label}: truncated {tag!r} chunk")
        chunks.append((tag, payload[start:end]))
        offset = end + (size & 1)
    if offset != len(payload):
        raise ValueError(f"{label}: trailing bytes")
    return chunks


def canonical_wav(pcm: bytes, sample_rate: int = 44100, channels: int = 1) -> bytes:
    if channels not in (1, 2) or sample_rate <= 0 or len(pcm) % (channels * 2):
        raise ValueError("invalid PCM16 format/block alignment")
    fmt = struct.pack("<HHIIHH", 1, channels, sample_rate, sample_rate * channels * 2, channels * 2, 16)
    body = b"fmt " + struct.pack("<I", len(fmt)) + fmt
    body += b"data" + struct.pack("<I", len(pcm)) + pcm
    return b"RIFF" + struct.pack("<I", len(body) + 4) + b"WAVE" + body


def validate_canonical_wav(payload: bytes, label: str = "WAV") -> None:
    chunks = read_chunks(payload, label)
    if [tag for tag, _ in chunks] != [b"fmt ", b"data"] or len(chunks[0][1]) != 16:
        raise ValueError(f"{label}: non-canonical chunks")
    fmt, channels, rate, byte_rate, align, bits = struct.unpack("<HHIIHH", chunks[0][1])
    if (fmt != 1 or channels not in (1, 2) or bits != 16 or rate <= 0
            or align != channels * 2 or byte_rate != rate * align or len(chunks[1][1]) % align):
        raise ValueError(f"{label}: invalid PCM16 format/block alignment")

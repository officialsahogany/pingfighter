#!/usr/bin/env python3
"""Normalize the six supplied UI cues; --check audits canonical containers."""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path
import struct
import subprocess

from wav_container import canonical_wav, read_chunks, validate_canonical_wav

SOURCES = {
    "ui_overtime_notice": ("overtime_notice_roll_src", "5fca35bf091a17e4"),
    "tower_spring_palm_touch": ("spring_palm_touch_src", "50cbd86a87541e1e"),
    "tower_spring_chosik_learn": ("spring_chosik_learn_confirm_src", "8f2814552ca5173a"),
    "ui_card_select": ("ui_card_select_src", "5d238b2942b14fa6"),
    "ui_button_hover": ("ui_button_hover_src", "cf44ce2b727ad6ed"),
    "ui_button_click": ("ui_button_click_src", "cb956e4ceb3f6fb4"),
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--write", action="store_true")
    mode.add_argument("--check", action="store_true")
    parser.add_argument("--source-dir", type=Path, default=Path("D:/tmp/snd1_src"))
    parser.add_argument("--output-dir", type=Path, default=Path(__file__).resolve().parents[1] / "assets/sounds")
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--loudness", action="store_true", help="measure LUFS and true peak without altering samples")
    args = parser.parse_args()
    rows = []
    for cue, (source_name, expected_hash) in SOURCES.items():
        path = args.output_dir / f"{cue}.wav"
        source_info = {}
        if args.write:
            source = args.source_dir / f"{source_name}.wav"
            raw = source.read_bytes()
            if not hashlib.sha256(raw).hexdigest().startswith(expected_hash):
                raise ValueError(f"source hash mismatch: {source.name}")
            chunks = read_chunks(raw, source.name)
            if sum(tag == b"fmt " for tag, _ in chunks) != 1 or sum(tag == b"data" for tag, _ in chunks) != 1:
                raise ValueError(f"ambiguous fmt/data chunks: {source.name}")
            fmt = dict(chunks)[b"fmt "]
            _, channels, rate, _, _, bits = struct.unpack_from("<HHIIHH", fmt)
            if channels != 2:
                raise ValueError(f"stereo source required: {source.name}")
            target_rate = rate if rate in (44100, 48000) else 48000
            if bits == 16 and rate == target_rate:
                pcm = dict(chunks)[b"data"]
                conversion = "PCM unchanged"
            else:
                conversion = f"aresample={target_rate}:resampler=swr:dither_method=triangular; pcm_s16le"
                pcm = subprocess.run([
                    args.ffmpeg, "-v", "error", "-i", str(source), "-map_metadata", "-1",
                    "-af", f"aresample={target_rate}:resampler=swr:dither_method=triangular",
                    "-ac", "2", "-c:a", "pcm_s16le", "-f", "s16le", "pipe:1",
                ], check=True, capture_output=True).stdout
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(canonical_wav(pcm, target_rate, channels))
            source_info = dict(source_bytes=len(raw), source_chunks=[tag.decode("ascii") for tag, _ in chunks],
                               source_rate=rate, source_bits=bits, conversion=conversion)
        payload = path.read_bytes()
        validate_canonical_wav(payload, path.name)
        chunks = read_chunks(payload)
        _, channels, rate, _, _, bits = struct.unpack("<HHIIHH", chunks[0][1])
        if channels != 2 or rate not in (44100, 48000):
            raise ValueError(f"unexpected UI cue format: {path.name}")
        if args.loudness:
            analysis = subprocess.run([args.ffmpeg, "-hide_banner", "-i", str(path), "-af",
                                       "loudnorm=I=-23:TP=-1:LRA=7:print_format=json", "-f", "null", "-"],
                                      check=True, capture_output=True, text=True).stderr
            loudness = json.loads(re.findall(r'\{[^{}]+\}', analysis)[-1])
            source_info.update(lufs=loudness["input_i"], true_peak_dbfs=loudness["input_tp"])
        print(json.dumps(dict(cue=cue, bytes=len(payload), chunks=["fmt ", "data"], channels=channels,
                              rate=rate, bits=bits, seconds=len(chunks[1][1]) / (rate * channels * 2),
                              intake_issue="", trailing_chunks=0, sha256=hashlib.sha256(payload).hexdigest(),
                              **source_info)))
        rows.append(f"| {cue} | {len(payload)} | {channels}ch {rate}Hz {bits}bit | fmt,data | 0 | clean |")
    print("| Cue | Bytes | PCM format | Chunks | Trailing chunks | Intake |")
    print("|---|---:|---|---|---:|---|")
    print("\n".join(rows))
    print("wav_intake_normalize: ok (6 canonical stereo PCM16 files)")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
Standalone Kokoro TTS for the Morning Brief — no n8n, no Claude required.
This is the exact path used to render sample-2026-06-25-spoken.txt to MP3.

Setup (one time):
    pip install kokoro-onnx soundfile numpy
    # model files (~340MB total):
    curl -sSL -o kokoro-v1.0.onnx \
      https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
    curl -sSL -o voices-v1.0.bin \
      https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin

Usage:
    python3 synth_local.py sample-2026-06-25-spoken.txt morning-brief.mp3 [voice]
    # voices: af_heart (default), af_bella, am_michael, am_adam, bf_emma, ...
"""
import re, sys
import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

infile  = sys.argv[1] if len(sys.argv) > 1 else "sample-2026-06-25-spoken.txt"
outfile = sys.argv[2] if len(sys.argv) > 2 else "morning-brief.mp3"
voice   = sys.argv[3] if len(sys.argv) > 3 else "af_heart"

k = Kokoro("kokoro-v1.0.onnx", "voices-v1.0.bin")
text = open(infile).read().strip()
sr = 24000
gap = np.zeros(int(sr * 0.35), dtype=np.float32)  # pause between paragraphs

pieces = []
for para in [p.strip() for p in text.split("\n\n") if p.strip()]:
    for sent in re.split(r"(?<=[.!?])\s+", para):
        sent = sent.strip()
        if not sent:
            continue
        samples, _ = k.create(sent, voice=voice, speed=1.0, lang="en-us")
        pieces.append(np.asarray(samples, dtype=np.float32))
    pieces.append(gap)

audio = np.concatenate(pieces)
fmt = "MP3" if outfile.lower().endswith(".mp3") else None
sf.write(outfile, audio, sr, format=fmt) if fmt else sf.write(outfile, audio, sr)
print(f"wrote {outfile}  ({len(audio)/sr:.1f}s, voice={voice})")

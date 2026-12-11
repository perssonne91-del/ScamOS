#!/usr/bin/env python3
"""ScamOS Flex - generate the startup sound "FAHHHH".

Original synthesized sound (no sampled/copyrighted material): a descending
sub-bass whoosh (~80 Hz -> ~30 Hz) with light saturation and a short reverb,
ending in a punchy hit. TikTok-style "boom/bass drop" character.

Output:
  branding/sounds/stereo/desktop-login.wav  (48 kHz, stereo, 16-bit)
  branding/sounds/stereo/desktop-login.ogg  (Ogg Vorbis, q5)

Dependencies: numpy; an ffmpeg binary for the OGG encode (system ffmpeg, or
the pip package `imageio-ffmpeg` as fallback).

Run:  python3 scripts/make-startup-sound.py
"""

import os
import shutil
import struct
import subprocess
import sys
import wave

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(HERE, "branding", "sounds", "stereo")
WAV_PATH = os.path.join(OUT_DIR, "desktop-login.wav")
OGG_PATH = os.path.join(OUT_DIR, "desktop-login.ogg")

SR = 48000
DURATION = 1.8            # seconds
F_START = 80.0            # Hz, sub-bass glide start
F_END = 30.0              # Hz, sub-bass glide end
HIT = 1.30                # seconds, impact point
PEAK = 0.85               # normalized peak after mastering


def envelope(n, sr):
    """Whoosh build-up -> impact -> sub-bass tail."""
    import numpy as np
    t = np.arange(n) / sr
    env = np.zeros(n)
    pre = t <= HIT
    # smooth rise from silence to the hit
    env[pre] = (t[pre] / HIT) ** 2.2
    # exponential decay after the hit (the "fahhhhh" tail)
    tail = t > HIT
    env[tail] = np.exp(-(t[tail] - HIT) / 0.45)
    return env


def sub_bass(n, sr):
    import numpy as np
    t = np.arange(n) / sr
    # exponential frequency glide 80 -> 30 Hz
    tau = HIT / np.log(F_START / F_END)
    f = F_END * np.exp((HIT - np.minimum(t, HIT)) / tau)
    phase = 2 * np.pi * np.cumsum(f) / sr
    sig = np.sin(phase)
    sig += 0.35 * np.sin(2 * phase)     # 2nd harmonic: body
    sig += 0.12 * np.sin(3 * phase)     # 3rd harmonic: bite
    sig += 0.06 * np.sin(4 * phase)
    return sig


def whoosh_noise(n, sr, rng):
    import numpy as np
    t = np.arange(n) / sr
    noise = rng.standard_normal(n)
    # crude lowpass moving average, cutoff sweeping down with the pitch drop
    out = np.zeros(n)
    win = 8
    acc = 0.0
    for i in range(n):
        cutoff = win * (0.25 + 0.75 * (1.0 - min(t[i], HIT) / HIT)) + 2
        k = int(max(2, cutoff))
        acc = acc + (noise[i] - acc) / k
        out[i] = acc
    # swell into the hit, gone right after
    env = np.zeros(n)
    pre = t <= HIT
    env[pre] = (t[pre] / HIT) ** 3.0
    env[~pre] = np.exp(-(t[~pre] - HIT) / 0.06)
    return out * env * 0.5


def saturate(x):
    """Light asymmetric tanh saturation for warmth and perceived loudness."""
    import numpy as np
    drive = 2.2
    y = np.tanh(drive * x) / np.tanh(drive)
    return y


def reverb(x, sr):
    """Short stereo reverb: two feedback comb filters + decayed noise tail."""
    import numpy as np
    rng = np.random.default_rng(7)
    n = len(x)
    wet = np.zeros(n)

    def comb(sig, delay_ms, fb):
        d = int(sr * delay_ms / 1000)
        y = sig.copy()
        for i in range(d, n):
            y[i] += fb * y[i - d]
        return y

    wet += 0.45 * comb(x, 29.0, 0.35)
    wet += 0.35 * comb(x, 41.3, 0.30)

    # early tail: noise burst convolved with a fast decaying envelope
    ir_len = int(sr * 0.12)
    ir = rng.standard_normal(ir_len) * np.exp(-np.arange(ir_len) / (sr * 0.035))
    full = np.convolve(x, ir)[:n]
    wet += 0.25 * full
    return x + wet


def master(x):
    import numpy as np
    x = x - np.mean(x)                     # DC removal
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * PEAK
    # fade edges to kill clicks
    n = len(x)
    fade = int(0.005 * SR)
    ramp = np.linspace(0, 1, fade)
    x[:fade] *= ramp
    x[-fade:] *= ramp[::-1]
    return x


def stereo_width(x):
    """Slight Haas widening + subtle detune on the right channel."""
    import numpy as np
    delay = int(0.012 * SR)
    right = np.roll(x, delay) * 0.97
    right[:delay] = 0.0
    return np.stack([x * 0.97, right], axis=1)


def write_wav(path, stereo):
    n, ch = stereo.shape
    pcm = (stereo * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def find_ffmpeg():
    exe = shutil.which("ffmpeg")
    if exe:
        return exe
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        return None


def encode_ogg(ffmpeg):
    cmd = [ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
           "-i", WAV_PATH, "-c:a", "libvorbis", "-qscale:a", "5",
           OGG_PATH]
    subprocess.run(cmd, check=True)


def main():
    import numpy as np

    os.makedirs(OUT_DIR, exist_ok=True)
    n = int(SR * DURATION)
    rng = np.random.default_rng(42)

    sig = sub_bass(n, SR) * envelope(n, SR)
    sig += whoosh_noise(n, SR, rng)
    sig = saturate(sig)
    sig = reverb(sig, SR)
    stereo = stereo_width(master(sig))

    write_wav(WAV_PATH, stereo)
    print(f"OK: {WAV_PATH} ({os.path.getsize(WAV_PATH) / 1024:.0f} KiB, "
          f"{DURATION}s, {SR} Hz, stereo, 16-bit)")

    ffmpeg = find_ffmpeg()
    if ffmpeg is None:
        sys.exit("ERROR: no ffmpeg found (apt install ffmpeg, or pip install imageio-ffmpeg)")
    encode_ogg(ffmpeg)
    print(f"OK: {OGG_PATH} ({os.path.getsize(OGG_PATH) / 1024:.0f} KiB, Ogg Vorbis q5)")


if __name__ == "__main__":
    main()

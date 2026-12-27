"""What the wind makes of the town, for game/assets/wind/audio/ (32 kHz mono Ogg): chimes, the
chains of a porch swing, a rusty sign, a flag, a shutter, a rope against a flagpole.

    projects/12-wind/fetch.sh                      # the recordings, into assets/cache/wind/
    python3 -I projects/12-wind/sounds.py [names]

All recordings are by Joseph Sardin (BigSoundBank, CC0). Only the flagpole is made here:
a steel tube eight metres long, struck by a snap hook. A bend runs along it the faster the
shorter its waves are, so the high notes come first; that is what makes it sound like a pole.
"""
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, "assets/cache/wind")
OUT = os.path.join(ROOT, "game/assets/wind/audio")
R = 32000
rng = np.random.default_rng(12)


def read(name, start, end):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(RAW, name + ".ogg"), "-f", "f32le", "-ac", "1", "-ar", str(R), "-"], capture_output=True, check=True)
    x = np.frombuffer(p.stdout, np.float32).astype(float)
    return x[int(start * R):int(end * R)].copy()


def band(x, low, high):
    f = np.fft.rfft(x, len(x) * 2)
    q = np.fft.rfftfreq(len(x) * 2, 1 / R)
    f *= 1 / (1 + (low / np.maximum(q, 1)) ** 8) / (1 + (q / high) ** 6)
    return np.fft.irfft(f)[:len(x)]


def edges(x, a=0.004, b=0.06):
    n, m = int(a * R), int(b * R)
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m)
    return x


def chime(start, end):
    """One tube of the recording, the others only as an echo of what they did before."""
    x = band(read("2687", start - 0.012, end), 520, 13000)
    t = np.arange(len(x)) / len(x)
    return x * (1 - t) ** 0.8


def pole(hit, hard):
    long, seconds = 8.4, 1.5
    t = np.arange(int(seconds * R)) / R
    y = np.zeros(len(t))
    heard = 0.19 * long                                        # one stands at its foot
    for k in range(5, 95):
        beta = (k - 0.5) * np.pi / long                        # clamped below, free above
        f = 1.17 * ((k - 0.5) * np.pi / 1.875) ** 2 * (1 + 0.004 * rng.standard_normal())
        if f > 9000:
            break
        shape = np.sin(beta * hit * long - np.pi / 4) * np.sin(beta * heard - np.pi / 4)
        strike = 1 / (1 + (f / (1500 * hard)) ** 2)
        last = 0.62 / (1 + (f / 650) ** 0.9)
        y += shape * strike * f ** 0.35 * np.sin(2 * np.pi * f * t) * np.exp(-t / last)
    for f, a, last in ((2870, 0.5, 0.05), (4130, 0.42, 0.035), (5980, 0.25, 0.022)):         # the hook itself
        y += a * 6 * hard * np.sin(2 * np.pi * f * (1 + 0.01 * rng.standard_normal()) * t) * np.exp(-t / last)
    y[:60] += rng.standard_normal(60) * np.exp(-np.arange(60) / 9) * 5 * hard
    return band(y, 130, 9500)


MAKE = {
    "chime_0": lambda: chime(167.74, 170.9), "chime_1": lambda: chime(43.53, 45.65), "chime_2": lambda: chime(133.41, 135.9),
    "chime_3": lambda: chime(152.23, 154.0), "chime_4": lambda: chime(80.03, 83.4), "chime_5": lambda: chime(199.09, 202.0),
    "swing_0": lambda: band(read("1817", 0.06, 0.92), 180, 6500), "swing_1": lambda: band(read("1817", 1.10, 1.98), 180, 6500),
    "swing_2": lambda: band(read("1817", 2.30, 3.26), 180, 6500), "swing_3": lambda: band(read("1817", 3.50, 4.34), 180, 6500),
    "sign_0": lambda: band(read("0539", 0.60, 1.00), 1500, 11000), "sign_1": lambda: band(read("0539", 3.13, 3.62), 1500, 11000),
    "sign_2": lambda: band(read("0539", 5.62, 6.08), 1500, 11000), "sign_3": lambda: band(read("0539", 13.50, 13.98), 1500, 11000),
    "flap_0": lambda: band(read("1633", 3.22, 4.15), 140, 9000), "flap_1": lambda: band(read("1633", 13.78, 14.50), 140, 9000),
    "flap_2": lambda: band(read("1633", 33.62, 34.10), 140, 9000), "flap_3": lambda: band(read("1633", 46.72, 47.24), 140, 9000),
    "flap_4": lambda: band(read("1633", 54.08, 54.95), 140, 9000),
    "shutter_0": lambda: band(read("0539", 21.36, 21.80), 55, 5000), "shutter_1": lambda: band(read("0539", 18.64, 19.20), 55, 5000),
    "shutter_2": lambda: band(read("0539", 26.56, 26.95), 55, 5000),
    "pole_0": lambda: pole(0.61, 1.0), "pole_1": lambda: pole(0.47, 0.75), "pole_2": lambda: pole(0.73, 1.2), "pole_3": lambda: pole(0.55, 0.55),
}
PEAK = {"chime": 0.6, "swing": 0.5, "sign": 0.5, "flap": 0.6, "shutter": 0.8, "pole": 0.6}
ONLY = sys.argv[1:]

os.makedirs(OUT, exist_ok=True)
for name, make in MAKE.items():
    if ONLY and name not in ONLY:
        continue
    y = edges(make(), b=0.25 if name.startswith(("chime", "pole")) else 0.06)
    y = y * PEAK[name.split("_")[0]] / np.abs(y).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "1", "-ar", str(R), "-i", "-", "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")],
                   input=y.astype(np.float32).tobytes(), check=True)
    print(name, round(len(y) / R, 2), "s, rms %.0f dB" % (20 * np.log10(np.sqrt((y ** 2).mean()) + 1e-9)))

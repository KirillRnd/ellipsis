"""Rebuild the one-shot for SeaCrossing №12. Requires NumPy, SciPy and FFmpeg."""

from pathlib import Path
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt


OUTPUT = Path(__file__).resolve().parents[1] / "godot/assets/audio/sfx/grey_crossing.ogg"
RATE = 44100
BEAT = 60 / 72
TIME = np.arange(round((8.5 + 1.4) * BEAT * RATE)) / RATE


def build():
    rng = np.random.default_rng(12026)

    def band(low, high, width):
        # Common centre plus independent ripples on each side of the hull.
        noise = rng.standard_normal((len(TIME), 3))
        stereo = noise[:, :1] + width * noise[:, 1:]
        poles = butter(2, [low, high], btype="bandpass", fs=RATE, output="sos")
        filtered = sosfilt(poles, stereo, axis=0)
        return filtered / filtered.std()

    def gust(peak, rise, fall):
        x = TIME - peak
        return np.exp(-0.5 * (x / np.where(x < 0, rise, fall)) ** 2)[:, None]

    # Low wind across the deck, then a brighter gust as the boat turns.
    air = 0.32 + 0.65 * gust(1.38, 0.62, 1.1) + 0.85 * gust(5.96, 1.0, 0.60)
    wind = air * (0.53 * band(75, 315, 0.55) + 0.28 * band(330, 850, 0.95))
    wind += air**2 * 0.15 * band(820, 1850, 1.3)

    # Foam trails the push of water. The two main crests pass the hull on
    # beats 3 and 8.5. Leave space for the two live light cues at 3.75 and 5.9.
    wash = np.full((len(TIME), 2), 0.20)
    foam = np.full_like(wash, 0.10)
    for peak, level, pan in [
        (0.72, 0.51, -0.22), (3 * BEAT, 1.0, 0.19), (4.03, 0.60, -0.30),
        (5.66, 0.50, 0.26), (8.5 * BEAT, 0.93, -0.12),
    ]:
        gain = level * np.array([1 - pan, 1 + pan])
        wash += gain * gust(peak - 0.12, 0.34, 0.29)
        foam += gain * gust(peak + 0.03, 0.11, 0.42)
    water = wash * (0.65 * band(105, 520, 0.9) + 0.38 * band(490, 1340, 1.4))
    spray = (0.47 * band(970, 3300, 2.3) + 0.21 * band(3150, 8100, 2.9))
    water += foam * spray * (1 + 0.32 * band(5, 23, 2.0))

    # Short rising, damped bubble resonances in the retreating foam.
    bubbles = np.zeros_like(water)
    t = TIME[:round(0.068 * RATE)]
    for start in rng.integers(0, len(TIME) - len(t), 1200):
        frequency = np.exp(rng.uniform(np.log(360), np.log(3800)))
        decay = rng.uniform(5, 14) / frequency
        phase = 2 * np.pi * frequency * t * (1 + 0.055 * t / decay)
        pop = np.sin(phase) * np.exp(-t / decay) * (1 - np.exp(-t / 0.0007))
        bubbles[start:start + len(t)] += pop[:, None] * rng.uniform(0.05, 0.61, 2)

    mix = wind + water + foam * bubbles
    fade = np.clip(np.minimum(TIME / 0.50, (TIME[-1] - TIME) / 0.72), 0, 1)
    mix *= (fade * fade * (3 - 2 * fade))[:, None]
    return mix * (10 ** (-18 / 20) / mix.std())


if __name__ == "__main__":
    pcm = build()
    if np.max(np.abs(pcm)) >= 1:
        raise ValueError("Clipping before Vorbis encoding")
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
        "-i", "pipe:0", "-bitexact", "-c:a", "libvorbis", "-q:a", "4", str(OUTPUT),
    ], input=pcm.astype("<f4").tobytes(), check=True)

# Synthesizes the game's sound effects into assets/sounds/*.wav (mono, 16-bit, 44.1 kHz).
# Standard library only, seeded, so reruns give the same files. Names match Config.SOUNDS keys.
# Run: python scripts/gen_sounds.py
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")


def length(seconds):
    return int(seconds * RATE)


def noise(n, rng):
    return [rng.uniform(-1, 1) for _ in range(n)]


def sweep(n, f0, f1, curve=1.0, shape="sine"):
    # Pitch glides from f0 to f1; curve > 1 drops fast early.
    out, phase = [], 0.0
    for i in range(n):
        t = i / max(n - 1, 1)
        f = f0 + (f1 - f0) * (1 - (1 - t) ** curve)
        phase += 2 * math.pi * f / RATE
        if shape == "square":
            out.append(1.0 if math.sin(phase) >= 0 else -1.0)
        elif shape == "tri":
            out.append(2 / math.pi * math.asin(math.sin(phase)))
        else:
            out.append(math.sin(phase))
    return out


def env(n, attack, power=2.0):
    # Linear attack, then a curved decay to silence by the end.
    a = max(length(attack), 1)
    out = []
    for i in range(n):
        if i < a:
            out.append(i / a)
        else:
            t = (i - a) / max(n - a, 1)
            out.append((1 - t) ** power)
    return out


def swell(n, peak):
    # Rises to 1 at share `peak` of the length, then falls; for whooshes.
    out = []
    for i in range(n):
        t = i / max(n - 1, 1)
        x = t / peak if t < peak else (1 - t) / (1 - peak)
        out.append(math.sin(x * math.pi / 2) ** 2)
    return out


def lowpass(x, cutoff):
    # One-pole; cutoff may be a number or a per-sample list.
    out, y = [], 0.0
    for i, s in enumerate(x):
        c = cutoff[i] if isinstance(cutoff, list) else cutoff
        a = 1 - math.exp(-2 * math.pi * c / RATE)
        y += a * (s - y)
        out.append(y)
    return out


def highpass(x, cutoff):
    low = lowpass(x, cutoff)
    return [s - l for s, l in zip(x, low)]


def bandpass(x, center, q=2.0):
    # State-variable filter; center may be a per-sample list.
    out, low, band = [], 0.0, 0.0
    for i, s in enumerate(x):
        c = center[i] if isinstance(center, list) else center
        f = 2 * math.sin(math.pi * min(c, RATE / 6) / RATE)
        high = s - low - band / q
        band += f * high
        low += f * band
        out.append(band)
    return out


def ramp(n, a, b, curve=1.0):
    return [a + (b - a) * (i / max(n - 1, 1)) ** curve for i in range(n)]


def mul(*xs):
    return [math.prod(v) for v in zip(*xs)]


def mix(*parts):
    # parts: (signal, gain) pairs, padded to the longest.
    n = max(len(s) for s, _ in parts)
    out = [0.0] * n
    for s, g in parts:
        for i, v in enumerate(s):
            out[i] += v * g
    return out


def at(x, seconds):
    return [0.0] * length(seconds) + x


def clip(x, drive=1.0):
    return [math.tanh(v * drive) for v in x]


def finish(x, peak=0.89):
    # Normalize, short fade in/out against clicks.
    top = max(abs(v) for v in x) or 1
    x = [v / top * peak for v in x]
    fade = length(0.004)
    for i in range(min(fade, len(x))):
        x[i] *= i / fade
        x[-1 - i] *= i / fade
    return x


def save(name, x):
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(v * 32767)) for v in x))


def blaster_shot(rng):
    # Foam dart: air puff plus a short falling "thwup".
    n = length(0.16)
    puff = mul(bandpass(noise(n, rng), ramp(n, 2500, 700), 1.5), env(n, 0.002, 3))
    tone = mul(sweep(n, 420, 140, 2.5), env(n, 0.002, 4))
    return mix((puff, 1.0), (tone, 0.6))


def hammer_swing(rng):
    # Whoosh: band of noise that rises in pitch and level, then fades.
    n = length(0.34)
    return mul(bandpass(noise(n, rng), ramp(n, 400, 1600, 0.8), 3.0), swell(n, 0.55))


def hammer_slam(rng):
    # Toy bonk: hollow falling tone over a low thud and a click.
    n = length(0.32)
    bonk = mul(mix((sweep(n, 520, 300, 3), 1.0), (sweep(n, 1040, 600, 3), 0.25)), env(n, 0.001, 3))
    thud = mul(sweep(n, 140, 50, 2), env(n, 0.001, 5))
    click = mul(highpass(noise(length(0.012), rng), 2000), env(length(0.012), 0.0005, 2))
    return clip(mix((bonk, 0.7), (thud, 0.9), (click, 0.5)), 1.5)


def foam_burst(rng):
    # Grenade: soft splat of filtered noise, then bubbly pops trailing off.
    n = length(0.65)
    splat = mul(lowpass(noise(n, rng), ramp(n, 3000, 300, 0.5)), env(n, 0.003, 2.5))
    body = mul(sweep(n, 180, 60, 2), env(n, 0.002, 4))
    parts = [(splat, 1.2), (body, 0.6)]
    for _ in range(14):
        start = rng.uniform(0.02, 0.45)
        m = length(rng.uniform(0.03, 0.06))
        f = rng.uniform(500, 1400)
        pop = mul(sweep(m, f, f * 1.8, 1), env(m, 0.002, 2))
        parts.append((at(pop, start), rng.uniform(0.15, 0.35) * (1 - start)))
    return mix(*parts)


def ground_pound(rng):
    # Big low boom with a rumbling tail.
    n = length(0.9)
    boom = mul(sweep(n, 110, 32, 3), env(n, 0.002, 2.5))
    rumble = mul(lowpass(noise(n, rng), 220), env(n, 0.01, 1.6))
    crack = mul(bandpass(noise(length(0.05), rng), 1200, 1.0), env(length(0.05), 0.001, 2))
    return clip(mix((boom, 1.0), (rumble, 2.2), (crack, 0.4)), 1.8)


def enemy_hit(rng):
    # Plastic tick: very short knock with a little squeak.
    n = length(0.09)
    knock = mul(sweep(n, 900, 500, 2, "tri"), env(n, 0.001, 4))
    tap = mul(bandpass(noise(n, rng), 3000, 2.0), env(n, 0.0005, 6))
    return mix((knock, 0.8), (tap, 0.6))


def enemy_pop(rng):
    # Cartoon pop: quick rising blip and a burst of air.
    n = length(0.2)
    blip = mul(sweep(n, 300, 1400, 0.5), env(n, 0.002, 2.5))
    air = mul(highpass(noise(length(0.05), rng), 1500), env(length(0.05), 0.0005, 3))
    return mix((blip, 0.8), (air, 0.7))


def core_hit(rng):
    # Warning: heavy thump under two clashing square tones.
    n = length(0.55)
    tones = mix((sweep(n, 220, 200, 1, "square"), 1.0), (sweep(n, 233, 210, 1, "square"), 1.0))
    tones = mul(lowpass(tones, 1800), env(n, 0.005, 1.5))
    thump = mul(sweep(n, 120, 45, 2), env(n, 0.001, 4))
    return clip(mix((tones, 0.35), (thump, 1.0)), 1.4)


SOUNDS = {
    "BlasterShot": blaster_shot,
    "HammerSwing": hammer_swing,
    "HammerSlam": hammer_slam,
    "FoamBurst": foam_burst,
    "GroundPound": ground_pound,
    "EnemyHit": enemy_hit,
    "EnemyPop": enemy_pop,
    "CoreHit": core_hit,
}

if __name__ == "__main__":
    for i, (name, make) in enumerate(SOUNDS.items()):
        save(name, finish(make(random.Random(i))))
        print(name)

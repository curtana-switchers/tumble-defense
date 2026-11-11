# Synthesizes the game's sound effects into assets/sounds/<batch>/*.wav (mono, 16-bit, 44.1 kHz).
# Standard library only, seeded, so reruns give the same files. Names match Config.SOUNDS keys.
# Run: python scripts/gen_sounds.py [batch]
import math
import os
import random
import struct
import sys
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


def save(batch, name, x):
    folder = os.path.join(OUT, batch)
    os.makedirs(folder, exist_ok=True)
    with wave.open(os.path.join(folder, f"{name}.wav"), "wb") as w:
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


def spring_boing(rng):
    # Spring Pad: twangy wobbling boing that rises then sags.
    n = length(0.55)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        f = 180 + 260 * (1 - math.exp(-t * 30)) - 90 * t + 40 * math.sin(2 * math.pi * 14 * t) * math.exp(-t * 4)
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) + 0.3 * math.sin(2 * phase))
    thump = mul(sweep(length(0.08), 160, 60, 2), env(length(0.08), 0.001, 3))
    return mix((mul(out, env(n, 0.003, 1.8)), 0.8), (thump, 0.7))


def glove_punch(rng):
    # Battering Ram: quick whoosh into a padded smack.
    whoosh_n = length(0.09)
    whoosh = mul(bandpass(noise(whoosh_n, rng), ramp(whoosh_n, 600, 2200), 2.5), swell(whoosh_n, 0.8))
    n = length(0.22)
    smack = mul(lowpass(noise(n, rng), ramp(n, 2500, 400, 0.5)), env(n, 0.001, 4))
    body = mul(sweep(n, 200, 80, 2), env(n, 0.001, 4))
    return clip(mix((whoosh, 0.5), (at(smack, 0.08), 1.2), (at(body, 0.08), 0.9)), 1.6)


def bonker_thunk(rng):
    # Stone Crusher: big wooden mallet knock, hollow and low, with a short rattle.
    n = length(0.5)
    wood = mul(mix((sweep(n, 260, 180, 3), 1.0), (sweep(n, 610, 420, 3), 0.4), (sweep(n, 990, 700, 3), 0.15)), env(n, 0.001, 4))
    thud = mul(sweep(n, 90, 40, 2), env(n, 0.001, 3))
    rattle = mul(bandpass(noise(n, rng), 1800, 3.0), env(n, 0.001, 8))
    return clip(mix((wood, 0.8), (thud, 1.0), (rattle, 0.3)), 1.5)


def sprinkler_splash(rng):
    # Rain Cloud: hiss of spray, then a scatter of droplet plinks.
    n = length(0.5)
    spray = mul(bandpass(noise(n, rng), ramp(n, 4000, 2500), 1.2), swell(n, 0.25))
    parts = [(spray, 0.6)]
    for _ in range(10):
        start = rng.uniform(0.15, 0.4)
        m = length(0.03)
        f = rng.uniform(1200, 2600)
        drop = mul(sweep(m, f, f * 0.6, 1), env(m, 0.001, 3))
        parts.append((at(drop, start), rng.uniform(0.2, 0.4)))
    return mix(*parts)


def zap_crackle(rng):
    # Lightning Spire: buzzing electric snap with crackles.
    n = length(0.3)
    buzz = mul(lowpass(sweep(n, 120, 90, 1, "square"), 3000), env(n, 0.001, 2))
    crackle = []
    for i in range(n):
        crackle.append(rng.uniform(-1, 1) if rng.random() < 0.08 else 0.0)
    crackle = mul(highpass(crackle, 1500), env(n, 0.001, 1.5))
    snap = mul(highpass(noise(length(0.015), rng), 3000), env(length(0.015), 0.0005, 2))
    return clip(mix((buzz, 0.5), (crackle, 1.2), (snap, 0.8)), 1.5)


def magma_glob(rng):
    # Lava Cauldron: thick glob drop then a sizzle.
    n = length(0.15)
    glob = mul(sweep(n, 240, 70, 1.5), env(n, 0.002, 2.5))
    m = length(0.6)
    sizzle = mul(highpass(noise(m, rng), 3500), env(m, 0.02, 1.4))
    bubble = []
    for _ in range(6):
        k = length(0.04)
        f = rng.uniform(150, 350)
        bubble.append((at(mul(sweep(k, f, f * 1.5, 1), env(k, 0.002, 2)), rng.uniform(0.1, 0.4)), 0.3))
    return mix((glob, 1.0), (at(sizzle, 0.08), 0.35), *bubble)


def place_defense(rng):
    # Build: solid toy-block clunk with a little click on top.
    n = length(0.18)
    clunk = mul(mix((sweep(n, 330, 260, 2), 1.0), (sweep(n, 660, 520, 2), 0.3)), env(n, 0.001, 4))
    click = mul(highpass(noise(length(0.01), rng), 2500), env(length(0.01), 0.0005, 2))
    return mix((clunk, 0.9), (click, 0.5))


def sell_defense(rng):
    # Sell: two bright coin dings.
    parts = []
    for start, f in ((0.0, 1320), (0.07, 1760)):
        n = length(0.3)
        ding = mul(mix((sweep(n, f, f, 1), 1.0), (sweep(n, f * 2.7, f * 2.7, 1), 0.25)), env(n, 0.001, 3))
        parts.append((at(ding, start), 0.6))
    return mix(*parts)


def place_denied(rng):
    # Can't place: soft low double buzz.
    parts = []
    for start in (0.0, 0.11):
        n = length(0.08)
        buzz = mul(lowpass(sweep(n, 150, 140, 1, "square"), 900), env(n, 0.005, 1.5))
        parts.append((at(buzz, start), 0.6))
    return mix(*parts)


def tone(n, f, partials=((1, 1.0),)):
    # Steady tone with harmonics: (ratio, gain) pairs.
    return mix(*((sweep(n, f * r, f * r, 1), g) for r, g in partials))


def chime(f, seconds=0.45):
    # Bright bell note: inharmonic partials, quick strike, long ring.
    n = length(seconds)
    return mul(tone(n, f, ((1, 1.0), (2.76, 0.3), (5.4, 0.1))), env(n, 0.002, 2.5))


def creak(n, f0, f1, rng, rough=0.35):
    # Wood or metal creak: a sawtooth-ish tone with jittered pitch, band-limited.
    out, phase = [], 0.0
    for i in range(n):
        t = i / max(n - 1, 1)
        f = (f0 + (f1 - f0) * t) * (1 + rough * (rng.random() - 0.5))
        phase += f / RATE
        out.append(2 * (phase % 1) - 1)
    return bandpass(out, (f0 + f1) * 1.5, 2.5)


def punch_swing(rng):
    # Unarmed: short, tight whoosh of a fist.
    n = length(0.16)
    return mul(bandpass(noise(n, rng), ramp(n, 700, 2600, 0.7), 3.5), swell(n, 0.6))


def punch(rng):
    # Unarmed hit: meaty slap with a low thump, loud and satisfying.
    n = length(0.2)
    slap = mul(bandpass(noise(n, rng), ramp(n, 3000, 600, 0.4), 1.2), env(n, 0.0005, 5))
    body = mul(sweep(n, 170, 60, 2.5), env(n, 0.001, 3))
    return clip(mix((slap, 1.3), (body, 1.0)), 2.0)


def armor_clank(rng):
    # Armor shrugs off a hit: metallic clank, short ring.
    n = length(0.3)
    ring = mul(tone(n, 820, ((1, 1.0), (2.41, 0.6), (3.9, 0.4), (6.1, 0.2))), env(n, 0.0005, 4))
    hit = mul(highpass(noise(length(0.02), rng), 2500), env(length(0.02), 0.0005, 2))
    return mix((ring, 0.7), (hit, 0.6))


def armor_break(rng):
    # Armor falls off: crunchy metal crash and scattering bits.
    n = length(0.6)
    crash = mul(bandpass(noise(n, rng), ramp(n, 4000, 1200, 0.5), 1.5), env(n, 0.001, 3))
    ring = mul(tone(n, 610, ((1, 1.0), (2.3, 0.5), (4.7, 0.3))), env(n, 0.001, 3))
    parts = [(crash, 1.0), (ring, 0.5)]
    for _ in range(7):
        m = length(0.06)
        f = rng.uniform(1500, 3200)
        parts.append((at(mul(tone(m, f, ((1, 1.0), (2.6, 0.4))), env(m, 0.001, 3)), rng.uniform(0.08, 0.4)), 0.25))
    return clip(mix(*parts), 1.4)


def upgrade_defense(rng):
    # Upgrade: clunk, then a rising three-note sparkle.
    parts = [(place_defense(rng), 0.7)]
    for i, f in enumerate((880, 1109, 1319)):
        parts.append((at(chime(f, 0.35), 0.06 + i * 0.07), 0.45))
    return mix(*parts)


def defense_dazed(rng):
    # Dazed: a clonk, then a woozy warbling "tweet-tweet" that sags.
    n = length(0.7)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        f = 1500 - 500 * t + 250 * math.sin(2 * math.pi * 7 * t)
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase))
    tweet = mul(out, swell(n, 0.15))
    k = length(0.15)
    clonk = mul(sweep(k, 300, 180, 2), env(k, 0.001, 4))
    return mix((clonk, 0.9), (at(tweet, 0.05), 0.35))


def wave_start(rng):
    # Wave begins: toy horn, two rising brassy notes.
    parts = []
    for start, f, d in ((0.0, 262, 0.18), (0.2, 392, 0.45)):
        n = length(d)
        horn = lowpass(tone(n, f, ((1, 1.0), (2, 0.6), (3, 0.4), (4, 0.2))), 2200)
        parts.append((at(mul(horn, env(n, 0.02, 1.2)), start), 0.7))
    return mix(*parts)


def wave_cleared(rng):
    # Wave cleared: happy major arpeggio of chimes.
    parts = []
    for i, f in enumerate((523, 659, 784, 1047)):
        parts.append((at(chime(f, 0.6), i * 0.09), 0.5))
    return mix(*parts)


def shutter_lift(rng):
    # Shop shutter rolls up: rattling slats over a rising creak.
    n = length(0.8)
    rattle = []
    for i in range(n):
        rattle.append(rng.uniform(-1, 1) if i % length(0.035) < length(0.006) else 0.0)
    rattle = mul(bandpass(rattle, 1800, 1.5), swell(n, 0.3))
    groan = mul(creak(n, 90, 160, rng), swell(n, 0.4))
    return mix((rattle, 1.0), (groan, 0.5))


def shutter_clang(rng):
    # Shop shutter slams: big metal clang with a long ring.
    n = length(0.9)
    ring = mul(tone(n, 180, ((1, 1.0), (2.3, 0.7), (3.7, 0.5), (5.2, 0.3), (7.8, 0.15))), env(n, 0.001, 2.5))
    slam = mul(lowpass(noise(length(0.1), rng), 1500), env(length(0.1), 0.0005, 3))
    return clip(mix((ring, 0.8), (slam, 1.2)), 1.5)


def shop_buy(rng):
    # Buy: cash-register "ka-ching": a click then coin dings.
    click = mul(highpass(noise(length(0.03), rng), 2000), env(length(0.03), 0.0005, 3))
    parts = [(click, 0.6)]
    for start, f in ((0.05, 1568), (0.1, 2093)):
        parts.append((at(chime(f, 0.4), start), 0.5))
    return mix(*parts)


def barricade_place(rng):
    # Barricade goes up: stacked wooden planks knocking down in a quick double clack.
    parts = []
    for start, f in ((0.0, 420), (0.06, 360)):
        n = length(0.16)
        wood = mul(tone(n, f, ((1, 1.0), (2.4, 0.4), (3.9, 0.15))), env(n, 0.0005, 6))
        tap = mul(bandpass(noise(n, rng), 2500, 1.5), env(n, 0.0005, 8))
        parts.append((at(mix((wood, 0.8), (tap, 0.5)), start), 1.0))
    k = length(0.15)
    parts.append((at(mul(sweep(k, 140, 70, 2), env(k, 0.001, 4)), 0.06), 0.6))
    return mix(*parts)


def barricade_hit(rng):
    # Enemy smacks a Barricade: dull wooden thunk with a splintery crack.
    n = length(0.25)
    thunk = mul(tone(n, 210, ((1, 1.0), (2.2, 0.3))), env(n, 0.001, 5))
    crack = []
    for i in range(length(0.08)):
        crack.append(rng.uniform(-1, 1) if rng.random() < 0.3 else 0.0)
    crack = mul(highpass(crack, 1800), env(length(0.08), 0.0005, 2))
    return clip(mix((thunk, 1.0), (crack, 0.8)), 1.4)


def barricade_break(rng):
    # Barricade falls: splintering crash, then planks clattering down.
    n = length(0.9)
    crash = mul(bandpass(noise(n, rng), ramp(n, 2500, 500, 0.5), 1.2), env(n, 0.001, 3))
    thud = mul(sweep(n, 120, 40, 2), env(n, 0.002, 3))
    parts = [(crash, 1.0), (thud, 0.9)]
    for _ in range(6):
        m = length(0.1)
        f = rng.uniform(250, 500)
        plank = mul(tone(m, f, ((1, 1.0), (2.5, 0.3))), env(m, 0.0005, 6))
        parts.append((at(plank, rng.uniform(0.15, 0.6)), rng.uniform(0.3, 0.5)))
    return clip(mix(*parts), 1.5)


def barricade_restore(rng):
    # Barricade stands back up: a wooden creak, then a solid clunk.
    n = length(0.4)
    groan = mul(creak(n, 140, 260, rng, 0.25), swell(n, 0.7))
    k = length(0.15)
    clunk = mul(tone(k, 330, ((1, 1.0), (2.4, 0.3))), env(k, 0.0005, 5))
    return mix((groan, 0.7), (at(clunk, 0.38), 1.0))


def perk_deal(rng):
    # Perk cards dealt: three quick card flicks, then a soft magic shimmer.
    parts = []
    for i in range(3):
        m = length(0.07)
        flick = mul(bandpass(noise(m, rng), ramp(m, 2000, 5000), 2.0), env(m, 0.002, 3))
        parts.append((at(flick, i * 0.09), 0.8))
    n = length(0.6)
    shimmer = mix(*((mul(sweep(n, f, f, 1), [0.5 + 0.5 * math.sin(2 * math.pi * 9 * i / RATE + f) for i in range(n)]), 0.3)
                    for f in (1760, 2217, 2637)))
    parts.append((at(mul(shimmer, swell(n, 0.3)), 0.2), 0.5))
    return mix(*parts)


def perk_pick(rng):
    # Perk chosen: a bright rising flourish and a warm landing chord.
    n = length(0.25)
    rise = mul(sweep(n, 600, 2400, 0.6, "tri"), swell(n, 0.8))
    parts = [(rise, 0.3)]
    for f in (523, 659, 784):
        parts.append((at(chime(f, 0.8), 0.22), 0.4))
    return mix(*parts)


def combo_multiplier(rng):
    # Combo kill: quick ascending sparkle of notes ending on a high ding.
    parts = []
    for i, f in enumerate((1047, 1319, 1568, 2093)):
        parts.append((at(chime(f, 0.3 if i < 3 else 0.6), i * 0.045), 0.45))
    air = mul(highpass(noise(length(0.25), rng), 5000), swell(length(0.25), 0.3))
    parts.append((air, 0.15))
    return mix(*parts)


def status_rooted(rng):
    # Rooted: vines creak and snap tight around it.
    n = length(0.4)
    groan = mul(creak(n, 70, 110, rng, 0.5), swell(n, 0.4))
    snaps = []
    for _ in range(3):
        m = length(0.02)
        snaps.append((at(mul(highpass(noise(m, rng), 1500), env(m, 0.0005, 2)), rng.uniform(0.15, 0.3)), 0.6))
    return mix((groan, 0.8), *snaps)


def status_staggered(rng):
    # Staggered: woozy "boing-oing" wobble.
    n = length(0.4)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        f = 500 - 250 * t / 0.4 + 120 * math.sin(2 * math.pi * 11 * t)
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase))
    return mul(out, env(n, 0.005, 1.5))


def status_slowed(rng):
    # Slowed: sticky goo squelch.
    n = length(0.3)
    squelch = mul(bandpass(noise(n, rng), ramp(n, 300, 1200, 0.5), 4.0), swell(n, 0.25))
    pop = mul(sweep(length(0.06), 200, 450, 1), env(length(0.06), 0.002, 2))
    return mix((squelch, 1.0), (at(pop, 0.2), 0.5))


def status_rusted(rng):
    # Rusted: a gritty metal grind with a little fizz.
    n = length(0.4)
    grind = mul(creak(n, 250, 200, rng, 0.8), swell(n, 0.3))
    fizz = mul(highpass(noise(n, rng), 4000), env(n, 0.05, 1.5))
    return mix((grind, 0.8), (fizz, 0.25))


def offer_show(rng):
    # Offer card slides in: soft swish and a friendly two-note ding.
    n = length(0.15)
    swish = mul(bandpass(noise(n, rng), ramp(n, 1200, 3500), 2.0), swell(n, 0.7))
    return mix((swish, 0.4), (at(chime(988, 0.4), 0.1), 0.4), (at(chime(1319, 0.5), 0.18), 0.4))


def purchase_granted(rng):
    # Purchase granted: a cascade of coins and a sparkle on top.
    parts = []
    for _ in range(9):
        f = rng.uniform(1800, 3200)
        parts.append((at(chime(f, 0.25), rng.uniform(0.0, 0.35)), 0.3))
    for i, f in enumerate((1568, 2093, 2637)):
        parts.append((at(chime(f, 0.6), 0.3 + i * 0.06), 0.35))
    return mix(*parts)


def whoosh(n, f0, f1, rng, q=3.0, peak=0.55):
    # Swing or throw: a band of noise gliding f0 to f1 that swells and fades.
    return mul(bandpass(noise(n, rng), ramp(n, f0, f1, 0.8), q), swell(n, peak))


def knock(seconds, f, rng, low=90):
    # Wooden knock: hollow falling partials over a low thud.
    n = length(seconds)
    wood = mul(mix((sweep(n, f, f * 0.7, 3), 1.0), (sweep(n, f * 2.3, f * 1.6, 3), 0.35)), env(n, 0.001, 4))
    thud = mul(sweep(n, low * 1.6, low * 0.5, 2), env(n, 0.001, 4))
    tap = mul(bandpass(noise(length(0.02), rng), 2500, 1.5), env(length(0.02), 0.0005, 3))
    return mix((wood, 0.8), (thud, 1.0), (tap, 0.4))


def snap_tiles_pop(rng):
    # Spike Tiles: spikes jab up out of stone, a scrape and a sharp metal tick.
    n = length(0.18)
    scrape = mul(bandpass(noise(n, rng), ramp(n, 1500, 4000), 2.0), env(n, 0.003, 3))
    parts = [(scrape, 0.6)]
    for start, f in ((0.01, 2400), (0.03, 3100), (0.05, 2750)):
        m = length(0.08)
        tick = mul(tone(m, f, ((1, 1.0), (2.4, 0.3))), env(m, 0.0005, 5))
        parts.append((at(tick, start), 0.35))
    return mix(*parts)


def goo_squelch(rng):
    # Tar Pit: a slow sticky squelch and a fat bubble popping.
    n = length(0.4)
    squelch = mul(bandpass(noise(n, rng), ramp(n, 300, 900, 0.6), 4.0), swell(n, 0.35))
    gulp = mul(sweep(n, 110, 70, 1.5), env(n, 0.02, 2))
    m = length(0.07)
    bubble = mul(sweep(m, 180, 420, 1), env(m, 0.003, 2))
    return clip(mix((squelch, 1.2), (gulp, 0.6), (at(bubble, 0.28), 0.5)), 1.3)


def coals_flare(rng):
    # Hot Coals: a soft fiery whump, then crackling embers.
    n = length(0.5)
    whump = mul(lowpass(noise(n, rng), ramp(n, 1800, 300, 0.5)), env(n, 0.01, 2.5))
    body = mul(sweep(n, 130, 60, 2), env(n, 0.005, 3))
    crackle = [rng.uniform(-1, 1) if rng.random() < 0.02 else 0.0 for _ in range(n)]
    crackle = mul(highpass(crackle, 2000), env(n, 0.05, 1.2))
    return mix((whump, 1.0), (body, 0.5), (crackle, 1.4))


def mouse_trap_snap(rng):
    # Snare: a spring-loaded jaw slamming shut, metal clack and a short twang.
    clack = knock(0.12, 900, rng, 110)
    m = length(0.25)
    twang = mul(tone(m, 330, ((1, 1.0), (2, 0.4), (3, 0.2))), env(m, 0.001, 3))
    twang = mul(twang, [1 + 0.3 * math.sin(2 * math.pi * 30 * i / RATE) for i in range(m)])
    click = mul(highpass(noise(length(0.008), rng), 3000), env(length(0.008), 0.0003, 2))
    return clip(mix((click, 0.7), (at(clack, 0.004), 1.0), (at(twang, 0.01), 0.35)), 1.6)


def frost_whoosh(rng):
    # Frost Gargoyle: an icy breath with glittering chimes in it.
    n = length(0.55)
    breath = mul(bandpass(noise(n, rng), ramp(n, 3000, 5000), 1.5), swell(n, 0.3))
    parts = [(breath, 0.7)]
    for _ in range(6):
        parts.append((at(chime(rng.uniform(2600, 4200), 0.25), rng.uniform(0.05, 0.3)), 0.15))
    return mix(*parts)


def flame_whoosh(rng):
    # Dragon Head: a roaring gush of fire, low and rumbling.
    n = length(0.6)
    roar = mul(lowpass(noise(n, rng), ramp(n, 600, 1600, 0.5)), swell(n, 0.25))
    rumble = mul(lowpass(noise(n, rng), 150), swell(n, 0.2))
    crackle = [rng.uniform(-1, 1) if rng.random() < 0.015 else 0.0 for _ in range(n)]
    crackle = mul(highpass(crackle, 2500), swell(n, 0.4))
    return clip(mix((roar, 1.2), (rumble, 1.5), (crackle, 1.0)), 1.4)


def rust_hiss(rng):
    # Rust Gargoyle: a sour corroding hiss with a fizz of bubbles.
    n = length(0.5)
    hiss = mul(bandpass(noise(n, rng), 2200, 1.2), swell(n, 0.2))
    parts = [(hiss, 0.8)]
    for _ in range(12):
        m = length(0.02)
        f = rng.uniform(900, 2000)
        parts.append((at(mul(sweep(m, f, f * 1.4, 1), env(m, 0.001, 2)), rng.uniform(0.05, 0.4)), 0.15))
    return mix(*parts)


def claw_clamp(rng):
    # Iron Claw: a ratcheting lunge, then heavy iron jaws biting shut.
    ratchet = []
    for k in range(5):
        m = length(0.015)
        ratchet.append((at(mul(highpass(noise(m, rng), 1500), env(m, 0.0005, 3)), k * 0.03), 0.35))
    n = length(0.3)
    clang = mul(tone(n, 280, ((1, 1.0), (2.6, 0.5), (4.1, 0.25))), env(n, 0.001, 4))
    thud = mul(sweep(n, 120, 50, 2), env(n, 0.001, 4))
    return clip(mix(*ratchet, (at(clang, 0.15), 0.6), (at(thud, 0.15), 1.0)), 1.5)


def dart_pop(rng):
    # Arrow Tower: a quick bowstring thwip and an arrow zipping off.
    n = length(0.14)
    thwip = mul(sweep(n, 700, 250, 2.5, "tri"), env(n, 0.001, 4))
    zip_ = mul(bandpass(noise(n, rng), ramp(n, 4000, 1500), 3.0), env(n, 0.002, 2))
    return mix((thwip, 0.7), (zip_, 0.6))


def cork_thunk(rng):
    # Ballista: a big creaking crank release, a deep twang and a heavy thunk.
    n = length(0.4)
    twang = mul(tone(n, 95, ((1, 1.0), (2, 0.5), (3, 0.3))), env(n, 0.001, 2.5))
    twang = lowpass(twang, 1200)
    creak_ = mul(creak(length(0.1), 200, 140, rng), env(length(0.1), 0.005, 1.5))
    return clip(mix((creak_, 0.5), (at(twang, 0.06), 1.0), (at(knock(0.25, 200, rng, 70), 0.06), 0.8)), 1.5)


def wrecking_swoosh(rng):
    # Swinging Log: a long heavy swoosh with the rope creaking at the top.
    n = length(0.75)
    air = whoosh(n, 150, 700, rng, 2.0, 0.6)
    rope = mul(creak(length(0.25), 260, 200, rng), env(length(0.25), 0.03, 1.5))
    return mix((air, 1.0), (rope, 0.3))


def sword_swish(rng):
    # Short Sword: a thin, fast blade swish.
    return whoosh(length(0.2), 1200, 4500, rng, 4.0, 0.6)


def sword_whack(rng):
    # Short Sword hit: a bright metal ring over a smack.
    n = length(0.3)
    ring = mul(tone(n, 1400, ((1, 1.0), (2.7, 0.4), (5.2, 0.15))), env(n, 0.001, 4))
    m = length(0.12)
    smack = mul(lowpass(noise(m, rng), ramp(m, 3000, 500, 0.5)), env(m, 0.001, 4))
    return clip(mix((smack, 1.0), (ring, 0.35)), 1.3)


def wand_zap(rng):
    # Spark Wand: a tiny sparkly zing, quick so a fast stream stays light.
    n = length(0.12)
    zing = mul(sweep(n, 1600, 2800, 0.6, "tri"), env(n, 0.002, 3))
    sparkle = mul(bandpass(noise(n, rng), 6000, 2.0), env(n, 0.001, 4))
    return mix((zing, 0.6), (sparkle, 0.4))


def bow_twang(rng):
    # Longbow: a taut string twang and the arrow's hiss.
    n = length(0.35)
    string = mul(tone(n, 180, ((1, 1.0), (2, 0.6), (3, 0.3), (4, 0.15))), env(n, 0.001, 3))
    string = mul(string, [1 + 0.2 * math.sin(2 * math.pi * 22 * i / RATE) for i in range(n)])
    m = length(0.2)
    hiss = mul(bandpass(noise(m, rng), ramp(m, 3500, 1800), 2.5), env(m, 0.005, 2))
    return mix((string, 0.8), (at(hiss, 0.02), 0.4))


def boomerang_throw(rng):
    # Boomerang: a flicked throw, a short rising whoosh.
    return whoosh(length(0.22), 500, 1800, rng, 3.0, 0.7)


def boomerang_whirr(rng):
    # Boomerang in flight: a whirring pulse of air as it spins.
    n = length(0.45)
    air = bandpass(noise(n, rng), 1300, 2.5)
    spin = [0.5 + 0.5 * math.sin(2 * math.pi * 16 * i / RATE) for i in range(n)]
    return mul(air, spin, swell(n, 0.5))


def boomerang_hit(rng):
    # Boomerang hit: a light wooden clonk.
    return knock(0.16, 700, rng, 130)


def wall_thud(rng):
    # A knocked enemy hitting a wall: a dull body thump with a little dust.
    n = length(0.25)
    thump = mul(sweep(n, 110, 45, 2), env(n, 0.001, 4))
    body = mul(lowpass(noise(n, rng), 600), env(n, 0.002, 4))
    dust = mul(bandpass(noise(n, rng), 2500, 1.0), env(n, 0.01, 2))
    return clip(mix((thump, 1.0), (body, 0.8), (dust, 0.15)), 1.5)


def hedge_prick(rng):
    # Thorn Hedge: a rustle of leaves and a few small sharp pricks.
    n = length(0.3)
    rustle = [rng.uniform(-1, 1) if rng.random() < 0.25 else 0.0 for _ in range(n)]
    rustle = mul(bandpass(rustle, 3500, 1.0), swell(n, 0.3))
    parts = [(rustle, 1.0)]
    for start in (0.04, 0.09, 0.15):
        m = length(0.03)
        f = rng.uniform(2000, 2800)
        parts.append((at(mul(sweep(m, f, f * 0.7, 1, "tri"), env(m, 0.0005, 4)), start), 0.3))
    return mix(*parts)


def storm_shower(rng):
    # Storm Cloud: a heavier hiss of rain over a low rolling rumble, with droplet plinks.
    n = length(0.9)
    rain = mul(bandpass(noise(n, rng), ramp(n, 3200, 2200), 1.0), swell(n, 0.2))
    rumble = mul(lowpass(noise(n, rng), 120), swell(n, 0.45))
    parts = [(rain, 0.5), (rumble, 1.6)]
    for _ in range(8):
        start = rng.uniform(0.1, 0.45)
        m = length(0.03)
        f = rng.uniform(1000, 2200)
        parts.append((at(mul(sweep(m, f, f * 0.6, 1), env(m, 0.001, 3)), start), rng.uniform(0.15, 0.3)))
    return clip(mix(*parts), 1.2)


def thunder_crack(rng):
    # Storm Cloud lightning: a sharp electric crack, then a deep boom rolling off.
    n = length(1.4)
    crack = mul(highpass(noise(length(0.08), rng), 1800), env(length(0.08), 0.0005, 2))
    sizzle = [rng.uniform(-1, 1) if rng.random() < 0.15 else 0.0 for _ in range(length(0.25))]
    sizzle = mul(highpass(sizzle, 2500), env(length(0.25), 0.001, 1.5))
    boom = mul(lowpass(noise(n, rng), 180), env(n, 0.02, 2.5))
    low = mul(sweep(length(0.6), 70, 35, 2), env(length(0.6), 0.005, 3))
    roll = mul(lowpass(noise(n, rng), 90), swell(n, 0.35))
    return clip(mix((crack, 1.0), (sizzle, 0.6), (at(boom, 0.03), 1.4), (at(low, 0.03), 0.6), (roll, 0.9)), 1.8)


def brass(f, seconds, attack=0.02):
    # Warm toy-trumpet note: a lowpassed square with a little vibrato.
    n = length(seconds)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        phase += 2 * math.pi * f * (1 + 0.006 * math.sin(2 * math.pi * 5.5 * t)) / RATE
        out.append(1.0 if math.sin(phase) >= 0 else -1.0)
    return mul(lowpass(out, f * 3), env(n, attack, 1.5))


def sparkle(seconds, rng, count=10, lo=2500, hi=4200):
    # Scattered tiny high chimes, thinning out.
    parts = [([0.0], 0)]
    for _ in range(count):
        start = rng.uniform(0, seconds * 0.7)
        parts.append((at(chime(rng.uniform(lo, hi), 0.2), start), rng.uniform(0.1, 0.22)))
    return mix(*parts)


def level_up(rng):
    # Account level-up: a bright brass "ta-da-da-DAA" up a major arpeggio, a held chord, bells and sparkle.
    parts = []
    for i, f in enumerate((392, 523, 659)):
        parts.append((at(brass(f, 0.16, 0.005), i * 0.1), 0.5))
    for f in (523, 659, 784, 1047):
        parts.append((at(brass(f, 0.9, 0.01), 0.3), 0.3))
    for i, f in enumerate((1047, 1568, 2093)):
        parts.append((at(chime(f, 0.9), 0.3 + i * 0.05), 0.35))
    parts.append((at(sparkle(0.8, rng, 12), 0.35), 1.0))
    return clip(mix(*parts), 1.2)


def form_level_up(rng):
    # A form levelled up: a quick rising three-note bell run ending on a ringing ding.
    parts = []
    for i, f in enumerate((784, 988, 1175)):
        parts.append((at(chime(f, 0.25), i * 0.06), 0.4))
    parts.append((at(chime(1568, 0.8), 0.18), 0.5))
    parts.append((at(sparkle(0.4, rng, 5), 0.2), 0.8))
    return mix(*parts)


def unlock(rng):
    # Something unlocked: a lock's two clicks, then a shimmering rise into a warm major chord.
    click = lambda f: mul(bandpass(noise(length(0.03), rng), f, 3.0), env(length(0.03), 0.0005, 4))
    n = length(0.35)
    rise = mul(sweep(n, 500, 1600, 0.7, "tri"), swell(n, 0.85))
    parts = [(click(3200), 0.6), (at(click(2400), 0.08), 0.7), (at(rise, 0.14), 0.25)]
    for f in (523, 659, 784, 1047):
        parts.append((at(chime(f, 1.0), 0.45), 0.35))
    parts.append((at(sparkle(0.6, rng, 8), 0.45), 0.9))
    return mix(*parts)


def achievement(rng):
    # Achievement earned: a short brass fanfare, two quick notes and a long one, over a bell chord.
    parts = [(brass(659, 0.11, 0.005), 0.5), (at(brass(659, 0.11, 0.005), 0.12), 0.5)]
    for f in (523, 784, 1047):
        parts.append((at(brass(f, 0.7, 0.01), 0.24), 0.32))
    for f in (1319, 2093):
        parts.append((at(chime(f, 0.8), 0.24), 0.3))
    parts.append((at(sparkle(0.6, rng, 8), 0.25), 0.8))
    return clip(mix(*parts), 1.2)


def goal_done(rng):
    # A daily goal or streak day: a friendly two-note "ding-ding" up a fourth.
    return mix((chime(1047, 0.35), 0.5), (at(chime(1397, 0.7), 0.1), 0.5), (at(sparkle(0.3, rng, 3), 0.1), 0.6))


def season_tier(rng):
    # A season pass tier reached: a rising whoosh into a bell chord climbing a fifth, a soft drum under it.
    n = length(0.3)
    whoosh = mul(bandpass(noise(n, rng), ramp(n, 600, 3500), 2.0), swell(n, 0.9))
    m = length(0.25)
    drum = mul(sweep(m, 140, 60, 1.5), env(m, 0.003, 3))
    parts = [(whoosh, 0.35), (at(drum, 0.28), 0.6)]
    for i, f in enumerate((587, 784, 880)):
        parts.append((at(chime(f, 0.3), 0.28 + i * 0.07), 0.4))
    for f in (587, 880, 1175, 1760):
        parts.append((at(chime(f, 1.0), 0.5), 0.3))
    parts.append((at(sparkle(0.7, rng, 10), 0.5), 0.9))
    return clip(mix(*parts), 1.1)


def menu_open(rng):
    # A lobby menu opening: a soft rising paper swish and a small pop.
    n = length(0.12)
    swish = mul(bandpass(noise(n, rng), ramp(n, 1500, 4000), 2.0), swell(n, 0.7))
    m = length(0.06)
    pop = mul(sweep(m, 600, 1100, 1, "tri"), env(m, 0.002, 3))
    return mix((swish, 0.5), (at(pop, 0.07), 0.45))


def menu_close(rng):
    # A lobby menu closing: a soft falling swish and a lower pop.
    n = length(0.1)
    swish = mul(bandpass(noise(n, rng), ramp(n, 3500, 1300), 2.0), swell(n, 0.4))
    m = length(0.05)
    pop = mul(sweep(m, 800, 450, 1, "tri"), env(m, 0.002, 3))
    return mix((swish, 0.5), (at(pop, 0.04), 0.45))


def party_join(rng):
    # Someone joined your party: two bubbly bloops rising, then a soft ding.
    parts = []
    for i, (f0, f1) in enumerate(((350, 700), (500, 1000))):
        m = length(0.09)
        parts.append((at(mul(sweep(m, f0, f1, 0.7), env(m, 0.004, 2)), i * 0.08), 0.6))
    parts.append((at(chime(1319, 0.4), 0.16), 0.35))
    return mix(*parts)


def ui_click(rng):
    # A button press: a tiny soft tick.
    m = length(0.04)
    tick = mul(sweep(m, 1400, 900, 2, "tri"), env(m, 0.001, 4))
    tap = mul(bandpass(noise(length(0.015), rng), 3000, 2.0), env(length(0.015), 0.0005, 3))
    return mix((tick, 0.6), (tap, 0.4))



def ui_hover(rng):
    # The pointer reaching a button: a very short, high, soft tick.
    m = length(0.025)
    return mul(sweep(m, 2600, 2200, 1, "sine"), env(m, 0.001, 5))


def ui_tap(rng):
    # A click on something that does nothing: a dull, low, felt tap.
    m = length(0.035)
    thud = mul(sweep(m, 420, 300, 1, "sine"), env(m, 0.001, 4))
    felt = mul(lowpass(noise(length(0.02), rng), 900), env(length(0.02), 0.0005, 3))
    return mix((thud, 0.7), (felt, 0.3))


# Music and ambience loops: rendered into a fixed-length buffer where anything running past the end wraps to
# the start, so the file loops without a seam (finish_loop, no fades).


def midi(m):
    return 440 * 2 ** ((m - 69) / 12)


def place(buf, x, seconds, gain=1.0):
    # Adds x into buf at `seconds`, wrapping past the end.
    n, s = len(buf), length(seconds) % len(buf)
    while x:
        take = min(len(x), n - s)
        buf[s:s + take] = [a + b * gain for a, b in zip(buf[s:s + take], x[:take])]
        x, s = x[take:], 0


def loop_filter(x, fn, warm=0.5):
    # Runs a stateful filter as if the loop had already been playing, so its start matches its end.
    k = length(warm)
    return fn(x[-k:] + x)[k:]


def finish_loop(x, peak=0.89):
    top = max(abs(v) for v in x) or 1
    return [v / top * peak for v in x]


NOTE_CACHE = {}


def cached(key, make):
    if key not in NOTE_CACHE:
        NOTE_CACHE[key] = make()
    return NOTE_CACHE[key]


def keys_note(m, seconds):
    # Soft electric piano: sine with a little 2nd/3rd harmonic, a slow tape wobble and a long fade.
    def make():
        n, f = length(seconds), midi(m)
        out, phase = [], 0.0
        for i in range(n):
            t = i / RATE
            phase += 2 * math.pi * f * (1 + 0.003 * math.sin(2 * math.pi * 0.6 * t)) / RATE
            out.append(math.sin(phase) + 0.22 * math.sin(2 * phase) + 0.06 * math.sin(3 * phase))
        return mul(out, env(n, 0.012, 2.2))
    return cached(("keys", m, seconds), make)


def bell_note(m, seconds):
    # Mellow bell for the lo-fi melody: two soft partials, quick strike.
    def make():
        n = length(seconds)
        return mul(tone(n, midi(m), ((1, 1.0), (3, 0.08))), env(n, 0.004, 3))
    return cached(("bell", m, seconds), make)


def marimba_note(m, seconds=0.35):
    # Bright, plucky wooden mallet.
    def make():
        n = length(seconds)
        return mul(tone(n, midi(m), ((1, 1.0), (4, 0.18), (10, 0.04))), env(n, 0.002, 4))
    return cached(("marimba", m, seconds), make)


def bass_note(m, seconds, shape="sine"):
    def make():
        n, f = length(seconds), midi(m)
        body = sweep(n, f, f, 1, shape)
        if shape != "sine":
            body = lowpass(body, f * 4)
        return mul(body, env(n, 0.006, 1.6))
    return cached(("bass", m, seconds, shape), make)


def drum_kick(soft):
    n = length(0.3)
    return mul(sweep(n, 120 if soft else 150, 45, 2.5), env(n, 0.002, 3 if soft else 4))


def drum_snare(rng, soft):
    n = length(0.22)
    body = mul(lowpass(noise(n, rng), 2500 if soft else 6000), env(n, 0.002, 4))
    knock = mul(sweep(n, 220, 170, 2), env(n, 0.001, 6))
    return mix((body, 0.8), (knock, 0.4))


def drum_hat(rng, seconds=0.05):
    n = length(seconds)
    return mul(highpass(noise(n, rng), 7000), env(n, 0.001, 4))


def lobby_music(rng):
    # Lo-fi: 75 BPM, Fmaj7-Em7-Dm7-Cmaj7, soft keys, a sparse bell melody, swung lazy drums, vinyl crackle.
    beat = 60 / 75
    bars = 12
    buf = [0.0] * length(bars * 4 * beat)
    chords = [(41, (53, 57, 60, 64)), (40, (52, 55, 59, 62)), (38, (50, 53, 57, 60)), (36, (48, 52, 55, 59))]
    scale = (72, 74, 76, 79, 81, 84)
    kick, snare = drum_kick(True), drum_snare(rng, True)
    hats = [drum_hat(rng, 0.04) for _ in range(4)]
    for bar in range(bars):
        t0 = bar * 4 * beat
        root, voicing = chords[bar % 4]
        for k, m in enumerate(voicing):
            place(buf, keys_note(m, 3.2), t0 + k * 0.025, 0.16)  # a lazy strum
            place(buf, keys_note(m + 12 if k == 3 else m, 1.6), t0 + 2.5 * beat, 0.07)
        place(buf, bass_note(root, 2.4), t0, 0.5)
        place(buf, bass_note(root + 7, 1.2), t0 + 2.5 * beat, 0.35)
        for b in (0, 1.5, 2.75):
            place(buf, kick, t0 + b * beat, 0.55)
        for b in (1, 3):
            place(buf, snare, t0 + b * beat + 0.02, 0.3)
        for e in range(8):
            swing = 0.14 * beat if e % 2 else 0
            place(buf, hats[rng.randrange(4)], t0 + e * beat / 2 + swing, 0.07 if e % 2 else 0.11)
        if bar >= 4:  # the first four bars are just the groove
            b = 0.0
            while b < 4:
                if rng.random() < 0.55:
                    place(buf, bell_note(rng.choice(scale), 1.4), t0 + b * beat, 0.16)
                b += rng.choice((0.5, 1.0, 1.0, 1.5))
    # Vinyl: soft hiss and sparse crackle.
    n = len(buf)
    hiss = loop_filter(noise(n, rng), lambda x: bandpass(x, 5000, 0.7))
    crackle = [rng.uniform(-1, 1) if rng.random() < 0.0004 else 0.0 for _ in range(n)]
    crackle = loop_filter(crackle, lambda x: highpass(x, 2000))
    buf = mix((buf, 1.0), (hiss, 0.006), (crackle, 0.25))
    return loop_filter(buf, lambda x: lowpass(x, 5200))


def combat_music(rng):
    # Cheerful and light: 120 BPM, C-G-Am-F, a marimba tune, offbeat chord bounces, a hopping bass, glockenspiel
    # sparkles in the second half.
    beat = 0.5
    bars = 16
    buf = [0.0] * length(bars * 4 * beat)
    chords = [(48, (60, 64, 67)), (43, (59, 62, 67)), (45, (60, 64, 69)), (41, (60, 65, 69))]
    R = None
    tune = [
        (76, R, 79, R, 76, 74, 72, R),
        (74, R, 79, R, 74, 72, 71, R),
        (72, R, 76, R, 81, 79, 76, R),
        (77, 76, 74, 72, 74, R, R, R),
        (76, R, 79, R, 76, 74, 72, R),
        (74, R, 79, R, 74, 72, 71, R),
        (72, 76, 81, 84, 83, 81, 79, R),
        (77, R, 76, R, 74, R, 72, R),
    ]
    kick, snare = drum_kick(False), drum_snare(rng, False)
    hats = [drum_hat(rng) for _ in range(4)]
    for bar in range(bars):
        t0 = bar * 4 * beat
        root, triad = chords[bar % 4]
        for e in range(8):
            t = t0 + e * beat / 2
            note = tune[bar % 8][e]
            if note is not None:
                place(buf, marimba_note(note, 0.45), t, 0.32)
            if e % 2:  # chord bounce on the offbeats
                for m in triad:
                    place(buf, marimba_note(m, 0.18), t, 0.09)
            place(buf, bass_note(root + (12 if e % 2 else 0), 0.24, "tri"), t, 0.4)
            place(buf, hats[rng.randrange(4)], t, 0.1 if e % 2 else 0.06)
        for b in (0, 2):
            place(buf, kick, t0 + b * beat, 0.6)
        for b in (1, 3):
            place(buf, snare, t0 + b * beat, 0.32)
        if bar >= 8:
            for k, m in enumerate(triad):
                place(buf, chime(midi(m + 24), 0.5), t0 + 3.5 * beat + k * 0.06, 0.08)
    return loop_filter(buf, lambda x: lowpass(x, 9000))


def match_ambience(rng, leaves=True):
    # Outdoors in the build phase: a faint, low breeze under rustling leaves and birds now and then (the breeze
    # is a bed, not the main sound: playtest 2026-11-05 found it overpowering).
    seconds = 40
    n = length(seconds)
    buf = [0.0] * n
    # Swells repeat a whole number of times per loop, so the level matches at the seam.
    level = [0.6 + 0.25 * math.sin(2 * math.pi * 2 * i / n) + 0.15 * math.sin(2 * math.pi * 5 * i / n + 1.3)
             for i in range(n)]
    tone_ = [260 + 90 * math.sin(2 * math.pi * 3 * i / n + 0.4) for i in range(n)]
    warm = length(1.0)
    wind = loop_filter(noise(n, rng), lambda x: lowpass(bandpass(x, tone_[-warm:] + tone_, 0.6), 600), 1.0)
    place(buf, mul(wind, level), 0, 0.12)
    t = 0.5
    while leaves and t < seconds:  # leaf rustles where the breeze gusts
        m = length(rng.uniform(0.6, 1.4))
        rustle = [rng.uniform(-1, 1) if rng.random() < 0.2 else 0.0 for _ in range(m)]
        place(buf, mul(bandpass(rustle, rng.uniform(3000, 4500), 1.0), swell(m, 0.4)), t, 0.12)
        t += rng.uniform(1.5, 4)
    t = 1.0
    while t < seconds:  # a bird: a few quick chirps
        f = rng.uniform(2600, 4200)
        for k in range(rng.randint(2, 5)):
            m = length(rng.uniform(0.05, 0.1))
            glide = rng.uniform(1.15, 1.45)
            chirp = mul(sweep(m, f, f * glide, 0.7), swell(m, 0.3))
            place(buf, chirp, t + k * rng.uniform(0.09, 0.16), rng.uniform(0.05, 0.12))
        t += rng.uniform(2.5, 6)
    return buf


def match_breeze(rng):
    # MatchAmbience without the leaf rustles (playtest 2026-11-05: too noticeable and repetitive): breeze and birds.
    return match_ambience(rng, leaves=False)


def bow_loose(rng):
    # Longbow loosing: the arrow's airy whoosh only, no string twang (playtest 2026-11-05).
    n = length(0.28)
    return mul(bandpass(noise(n, rng), ramp(n, 3200, 1400), 2.0), swell(n, 0.25))


# Batch 0.4.19.5: each weapon's hit on an enemy, build mode and placing (playtest 2026-11-05).


def bolt_hit(rng):
    # Crossbow bolt hit: a short, tight thock; quick, since bolts come three at a time.
    n = length(0.1)
    thock = mul(sweep(n, 1100, 600, 2, "tri"), env(n, 0.0005, 5))
    body = mul(sweep(n, 220, 110, 2), env(n, 0.001, 4))
    tap = mul(bandpass(noise(length(0.015), rng), 4000, 1.5), env(length(0.015), 0.0003, 3))
    return clip(mix((thock, 0.6), (body, 0.9), (tap, 0.5)), 1.5)


def hammer_hit(rng):
    # War Hammer hit: a heavy, round bonk with a crunch under it.
    n = length(0.32)
    bonk = mul(sweep(n, 190, 55, 2.5), env(n, 0.001, 3))
    wood = mul(mix((sweep(n, 520, 300, 3), 1.0), (sweep(n, 1180, 700, 3), 0.3)), env(n, 0.001, 5))
    m = length(0.1)
    crunch = mul(lowpass(noise(m, rng), ramp(m, 4000, 600, 0.5)), env(m, 0.0005, 4))
    return clip(mix((bonk, 1.2), (wood, 0.5), (crunch, 0.8)), 2.2)


def punch_hit(rng):
    # Unarmed hit: a meaty smack, shorter than the swing's punch so the two don't blur.
    n = length(0.14)
    smack = mul(bandpass(noise(n, rng), ramp(n, 2400, 500, 0.4), 1.0), env(n, 0.0005, 6))
    thump = mul(sweep(n, 140, 55, 2.5), env(n, 0.001, 3))
    return clip(mix((smack, 1.2), (thump, 1.1)), 2.0)


def sword_hit(rng):
    # Short Sword hit: a crisp slice into a thwack, no ring.
    n = length(0.08)
    slice = mul(bandpass(noise(n, rng), ramp(n, 6000, 2500, 0.6), 2.5), env(n, 0.0005, 3))
    m = length(0.16)
    thwack = mul(lowpass(noise(m, rng), ramp(m, 2500, 400, 0.5)), env(m, 0.001, 5))
    body = mul(sweep(m, 200, 80, 2), env(m, 0.001, 4))
    return clip(mix((slice, 0.8), (at(thwack, 0.01), 1.0), (at(body, 0.01), 0.7)), 1.6)


def wand_hit(rng):
    # Spark Wand hit: a little sparkle pop with a crackle; light, as the stream is quick.
    n = length(0.14)
    pop = mul(sweep(n, 900, 2200, 0.5, "tri"), env(n, 0.001, 4))
    crackle = mul(highpass(noise(n, rng), 3500), env(n, 0.001, 5))
    crackle = [v if rng.random() < 0.35 else v * 0.15 for v in crackle]
    return mix((pop, 0.6), (crackle, 0.6))


def arrow_hit(rng):
    # Longbow hit: a solid thwock, the shaft quivering after.
    n = length(0.3)
    hit = knock(0.14, 760, rng, 140)
    quiver = mul(tone(n, 95, ((1, 1.0), (2, 0.4))), env(n, 0.005, 3))
    quiver = mul(quiver, [0.5 + 0.5 * math.sin(2 * math.pi * 28 * i / RATE) for i in range(n)])
    return mix((hit, 1.0), (at(quiver, 0.02), 0.35))


def build_on(rng):
    # Build mode on (a trap picked): two quick rising wooden ticks.
    return mix((knock(0.07, 900, rng, 200), 0.8), (at(knock(0.08, 1250, rng, 260), 0.055), 0.8))


def build_off(rng):
    # Build mode off (put away): the same ticks falling.
    return mix((knock(0.07, 1150, rng, 240), 0.7), (at(knock(0.09, 820, rng, 180), 0.055), 0.7))


def build_tick(rng):
    # The trap ghost moving onto another tile: a tiny dry tick.
    n = length(0.025)
    blip = mul(sweep(n, 2300, 1900, 1, "tri"), env(n, 0.0005, 5))
    dry = mul(bandpass(noise(n, rng), 3500, 2.0), env(n, 0.0003, 6))
    return mix((blip, 0.5), (dry, 0.5))


def place_set(rng):
    # A defense placed: a solid wooden thunk landing, then a small click as it settles.
    n = length(0.3)
    land = knock(0.24, 380, rng, 75)
    dust = mul(lowpass(noise(n, rng), 900), env(n, 0.002, 4))
    click = knock(0.05, 1500, rng, 300)
    return clip(mix((land, 1.0), (dust, 0.3), (at(click, 0.075), 0.35)), 1.4)


# Batch 0.5.43.0: own sounds for every weapon, trap and enemy stand-in (the M5 sound pass), build stages and repair.


def jingle(seconds, rng, count=6, lo=2200, hi=4200):
    # Chain links rattling: short bright metal ticks scattered over `seconds`.
    parts = [([0.0], 0)]
    for _ in range(count):
        m = length(0.05)
        f = rng.uniform(lo, hi)
        tick = mul(tone(m, f, ((1, 1.0), (2.3, 0.4))), env(m, 0.0005, 5))
        parts.append((at(tick, rng.uniform(0, seconds)), rng.uniform(0.15, 0.3)))
    return mix(*parts)


def growl(seconds, f0, f1, rng, rough=0.5):
    # A throaty growl: a jittery buzz through two shifting vowel bands.
    n = length(seconds)
    out, phase = [], 0.0
    for i in range(n):
        t = i / max(n - 1, 1)
        f = (f0 + (f1 - f0) * t) * (1 + rough * (rng.random() - 0.5))
        phase += f / RATE
        out.append(2 * (phase % 1) - 1)
    vowel = mix((bandpass(out, ramp(n, 500, 800), 3.0), 1.0), (bandpass(out, ramp(n, 1100, 1300), 4.0), 0.5))
    return mul(vowel, swell(n, 0.25))


def string_thrum(seconds, f, wobble=22):
    # A plucked bowstring: harmonics fading with a little flutter.
    n = length(seconds)
    s = mul(tone(n, f, ((1, 1.0), (2, 0.6), (3, 0.3), (4, 0.15))), env(n, 0.001, 3))
    return mul(s, [1 + 0.2 * math.sin(2 * math.pi * wobble * i / RATE) for i in range(n)])


def thunk(seconds, f0, f1, rng, crunch=0.6):
    # A heavy body impact: a falling low sine under a short crunch of noise.
    n = length(seconds)
    body = mul(sweep(n, f0, f1, 2.5), env(n, 0.001, 3))
    m = length(min(seconds, 0.1))
    grit = mul(lowpass(noise(m, rng), ramp(m, 4000, 500, 0.5)), env(m, 0.0005, 4))
    return mix((body, 1.0), (grit, crunch))


def slice_(seconds, f0, f1, rng, q=2.5):
    # A blade cutting: a fast falling band of noise.
    n = length(seconds)
    return mul(bandpass(noise(n, rng), ramp(n, f0, f1, 0.6), q), env(n, 0.0005, 3))


def ice_shards(seconds, rng, count=7):
    # Glassy tinkles of ice or glass breaking.
    parts = [([0.0], 0)]
    for _ in range(count):
        parts.append((at(chime(rng.uniform(3000, 5200), 0.18), rng.uniform(0, seconds)), rng.uniform(0.12, 0.25)))
    return mix(*parts)


def wobble(n, rate, depth):
    return [1 + depth * math.sin(2 * math.pi * rate * i / RATE) for i in range(n)]


# Traps.


def icicle_crack(rng):
    # Icicle Tiles: ice spikes stabbing up, a crisp crack and glassy tinkles.
    n = length(0.08)
    crack = mul(highpass(noise(n, rng), 2500), env(n, 0.0003, 3))
    m = length(0.2)
    crunch = mul(bandpass(noise(m, rng), ramp(m, 5000, 2500), 2.0), env(m, 0.001, 3))
    return mix((crack, 0.9), (crunch, 0.5), (at(ice_shards(0.25, rng), 0.02), 1.0))


def bramble_snag(rng):
    # Bramble Bed: thorny vines whipping up, a woody creak and twig snaps.
    n = length(0.35)
    lash = whoosh(length(0.15), 800, 2500, rng, 2.5, 0.7)
    vine = mul(creak(length(0.2), 180, 120, rng, 0.5), env(length(0.2), 0.01, 1.5))
    parts = [(lash, 0.6), (at(vine, 0.08), 0.5)]
    for start in (0.1, 0.14, 0.21):
        parts.append((at(knock(0.05, rng.uniform(1600, 2200), rng, 400), start), 0.35))
    rustle = [rng.uniform(-1, 1) if rng.random() < 0.2 else 0.0 for _ in range(n)]
    parts.append((mul(bandpass(rustle, 3000, 1.0), swell(n, 0.3)), 0.6))
    return mix(*parts)


def lodestone_hum(rng):
    # Lodestone Rune: a deep magnetic throb that swells as it pulls.
    n = length(0.7)
    hum = mix((sweep(n, 70, 95, 1), 1.0), (sweep(n, 140, 190, 1), 0.4), (sweep(n, 211, 285, 1, "tri"), 0.15))
    throb = [0.6 + 0.4 * math.sin(2 * math.pi * 9 * i / RATE) for i in range(n)]
    shimmer = mul(bandpass(noise(n, rng), ramp(n, 600, 1400), 6.0), swell(n, 0.6))
    return clip(mix((mul(hum, throb, swell(n, 0.45)), 1.0), (shimmer, 0.25)), 1.3)


def jinx_chime(rng):
    # Jinx Sigil: a crooked bell, two notes clashing a semitone apart, with a dark hiss.
    n = length(0.6)
    hiss = mul(bandpass(noise(n, rng), 1800, 1.5), swell(n, 0.2))
    low = mul(sweep(n, 185, 175, 1, "tri"), env(n, 0.01, 2))
    return mix((chime(740, 0.7), 0.5), (at(chime(784, 0.7), 0.03), 0.4), (hiss, 0.25), (low, 0.3))


def gnome_horn(rng):
    # Gnome Hut sending gnomes: a tiny toy horn, toot-toot.
    return mix((brass(587, 0.1, 0.005), 0.7), (at(brass(784, 0.18, 0.005), 0.13), 0.7))


def decoy_taunt(rng):
    # Decoy Dummy: a wooden rattle and a squeaky toy squeeze to draw enemies in.
    parts = []
    for k in range(4):
        parts.append((at(knock(0.05, 1100 + 120 * (k % 2), rng, 250), k * 0.045), 0.5))
    n = length(0.22)
    squeak = mul(sweep(n, 900, 1500, 0.5, "tri"), swell(n, 0.4), wobble(n, 30, 0.15))
    return mix(*parts, (at(squeak, 0.2), 0.45))


def cannon_boom(rng):
    # Boulder Cannon: a deep, round cannon boom with a smoky tail.
    n = length(0.8)
    boom = mul(sweep(n, 120, 40, 3), env(n, 0.002, 2.5))
    blast = mul(lowpass(noise(n, rng), ramp(n, 2500, 200, 0.4)), env(n, 0.002, 2.5))
    crack = mul(highpass(noise(length(0.03), rng), 1500), env(length(0.03), 0.0003, 2))
    return clip(mix((boom, 1.0), (blast, 1.0), (crack, 0.5)), 1.8)


def prism_hum(rng):
    # Sun Prism: a short soft shimmer of light; it fires twice a second, so it's gentle.
    n = length(0.18)
    glow = mul(tone(n, 1320, ((1, 1.0), (1.5, 0.4), (2, 0.2))), swell(n, 0.15))
    air = mul(bandpass(noise(n, rng), 5000, 2.0), swell(n, 0.3))
    return mix((glow, 0.6), (air, 0.25))


def wisp_zip(rng):
    # Wisp Orb: a ghostly whistle zipping past.
    n = length(0.3)
    whistle = mul(sweep(n, 1400, 2200, 0.7), swell(n, 0.35), wobble(n, 11, 0.25))
    return mix((whistle, 0.4), (whoosh(n, 1500, 3500, rng, 3.0, 0.4), 0.6))


def thornwheel_rasp(rng):
    # Thornwheel: a spinning spiked wheel grinding and ticking.
    n = length(0.35)
    pulse = [0.5 + 0.5 * math.sin(2 * math.pi * 24 * i / RATE) for i in range(n)]
    grind = mul(bandpass(noise(n, rng), 1300, 2.0), pulse, swell(n, 0.3))
    parts = [(grind, 0.8)]
    for k in range(7):
        parts.append((at(knock(0.03, 1900, rng, 500), k * 0.042), 0.25))
    return mix(*parts)


def chakram_whirr(rng):
    # Chakram Launcher hit: a ringing steel disc slicing, "shing".
    n = length(0.4)
    ring = mul(tone(n, 2100, ((1, 1.0), (1.47, 0.5), (2.9, 0.2))), env(n, 0.001, 3), wobble(n, 18, 0.3))
    return mix((slice_(0.1, 7000, 3000, rng), 0.7), (ring, 0.35))


def flower_chime(rng):
    # Healing Flower: a soft, warm two-note chime.
    return mix((chime(1047, 0.6), 0.4), (at(chime(1319, 0.6), 0.07), 0.35), (at(sparkle(0.3, rng, 4), 0.05), 0.5))


def banner_flap(rng):
    # War Banner: cloth snapping in the wind, two flaps.
    parts = []
    for start, f in ((0.0, 900), (0.12, 700)):
        m = length(0.1)
        flutter = [0.6 + 0.4 * math.sin(2 * math.pi * 60 * i / RATE) for i in range(m)]
        flap = mul(lowpass(noise(m, rng), ramp(m, 2500, f, 0.5)), env(m, 0.002, 3), flutter)
        parts.append((at(flap, start), 1.0))
    return mix(*parts)


def bounty_tag(rng):
    # Bounty Board marking an enemy: a pin knock and a coin clink.
    return mix((knock(0.06, 1300, rng, 300), 0.5), (at(chime(2637, 0.3), 0.05), 0.35), (at(chime(3520, 0.3), 0.1), 0.3))


def crystal_hum(rng):
    # Mana Crystal: a soft glassy hum with a bright ring.
    n = length(0.6)
    sway = [0.75 + 0.25 * math.sin(2 * math.pi * 6 * i / RATE) for i in range(n)]
    hum = mul(tone(n, 880, ((1, 1.0), (2.01, 0.4), (3.02, 0.15))), swell(n, 0.3), sway)
    return mix((hum, 0.6), (sparkle(0.4, rng, 4, 3500, 5000), 0.6))


# Weapons: strikes.


def arbalest_shot(rng):
    # Arbalest: a heavy crank release, a deep string thrum and a thick bolt launching.
    n = length(0.2)
    release = mul(lowpass(noise(n, rng), ramp(n, 3000, 400, 0.5)), env(n, 0.0005, 4))
    thrum = lowpass(string_thrum(0.35, 85), 1200)
    zip_ = mul(bandpass(noise(n, rng), ramp(n, 2500, 900), 2.5), env(n, 0.002, 2))
    return clip(mix((release, 0.8), (thrum, 1.0), (zip_, 0.4), (knock(0.15, 260, rng, 80), 0.6)), 1.6)


def hook_shot(rng):
    # Hook Crossbow: a snappy shot and the chain paying out behind the hook.
    n = length(0.12)
    shot = mul(sweep(n, 600, 220, 2.5, "tri"), env(n, 0.001, 4))
    puff = mul(bandpass(noise(n, rng), ramp(n, 3000, 900), 1.5), env(n, 0.001, 3))
    return mix((shot, 0.7), (puff, 0.7), (at(jingle(0.25, rng, 7), 0.03), 1.0))


def maul_slam(rng):
    # Maul: a slow, very heavy whoosh down.
    n = length(0.45)
    return mix((whoosh(n, 180, 900, rng, 2.0, 0.7), 1.0), (mul(lowpass(noise(n, rng), 200), swell(n, 0.7)), 0.8))


def flail_whoosh(rng):
    # Flail: the spiked ball whirring round on its chain.
    n = length(0.4)
    air = bandpass(noise(n, rng), ramp(n, 500, 1300, 0.8), 2.5)
    spin = [0.4 + 0.6 * math.sin(2 * math.pi * 7 * i / RATE) ** 2 for i in range(n)]
    return mix((mul(air, spin, swell(n, 0.6)), 1.0), (jingle(0.35, rng, 5, 1800, 3200), 0.7))


def greatsword_swing(rng):
    # Greatsword: a long, broad blade sweep.
    n = length(0.42)
    return mix((whoosh(n, 450, 2200, rng, 2.5, 0.6), 1.0), (whoosh(n, 200, 600, rng, 2.0, 0.6), 0.5))


def dagger_stab(rng):
    # Twin Daggers: a tiny quick flick of a blade; very short at their pace.
    return whoosh(length(0.09), 2500, 6000, rng, 4.0, 0.5)


def spear_thrust(rng):
    # Spear: a sharp forward jab of air.
    n = length(0.15)
    return mul(bandpass(noise(n, rng), ramp(n, 900, 3200, 0.5), 3.0), env(n, 0.03, 2.5))


def halberd_sweep(rng):
    # Halberd: a wide, weighty sweep with a faint metal edge.
    n = length(0.38)
    edge = mul(tone(n, 1650, ((1, 1.0), (2.7, 0.3))), swell(n, 0.6))
    return mix((whoosh(n, 350, 1600, rng, 2.5, 0.6), 1.0), (edge, 0.04))


def sunbeam_pulse(rng):
    # Sunbeam Staff: a short warm blip of light; six a second, so it's soft and tiny.
    n = length(0.07)
    blip = mul(tone(n, 1760, ((1, 1.0), (1.5, 0.3))), env(n, 0.004, 2.5))
    return mix((blip, 0.6), (mul(bandpass(noise(n, rng), 6000, 2.0), env(n, 0.002, 3)), 0.25))


def jinx_cast(rng):
    # Jinx Book: a page flip and a dark, wobbling spell leaving.
    n = length(0.4)
    flip = mul(bandpass(noise(length(0.06), rng), 3500, 1.0), env(length(0.06), 0.002, 2))
    spell = mul(sweep(n, 330, 220, 1, "tri"), swell(n, 0.25), wobble(n, 7, 0.3))
    return mix((flip, 0.5), (at(spell, 0.03), 0.5), (at(whoosh(n, 400, 1200, rng, 3.0, 0.3), 0.03), 0.6))


def shortbow_loose(rng):
    # Shortbow: a light, quick string snap and a small whiff.
    n = length(0.12)
    snap = mul(sweep(n, 520, 380, 2, "tri"), env(n, 0.0005, 5))
    return mix((snap, 0.5), (mul(bandpass(noise(n, rng), ramp(n, 4000, 2000), 2.5), swell(n, 0.2)), 0.7))


def volley_loose(rng):
    # Volley Bow: one string and five arrows hissing out together.
    parts = [(lowpass(string_thrum(0.25, 150), 1500), 0.5)]
    for k in range(5):
        m = length(0.25)
        f = 2600 + 350 * k
        parts.append((at(mul(bandpass(noise(m, rng), ramp(m, f, f * 0.5), 2.5), swell(m, 0.25)), k * 0.012), 0.35))
    return mix(*parts)


# Weapons: hits.


def arbalest_hit(rng):
    # Arbalest hit: a heavy bolt punching through with a thick thock.
    return clip(mix((thunk(0.3, 200, 60, rng, 0.9), 1.0), (knock(0.12, 600, rng, 120), 0.6)), 2.0)


def hook_hit(rng):
    # Hook Crossbow hit: the hook biting in, a clink and a tug.
    m = length(0.15)
    clink = mul(tone(m, 2400, ((1, 1.0), (2.6, 0.3))), env(m, 0.0005, 4))
    return mix((thunk(0.12, 260, 120, rng, 0.5), 0.8), (clink, 0.35), (at(jingle(0.1, rng, 3), 0.03), 0.6))


def maul_hit(rng):
    # Maul hit: an enormous crunching bonk.
    n = length(0.5)
    rumble = mul(lowpass(noise(n, rng), 300), env(n, 0.002, 2.5))
    return clip(mix((thunk(0.45, 150, 35, rng, 1.2), 1.3), (rumble, 1.0), (knock(0.2, 300, rng, 60), 0.5)), 2.4)


def flail_hit(rng):
    # Flail hit: a spiked ball thudding in with the chain rattling.
    return clip(mix((thunk(0.25, 180, 60, rng, 0.9), 1.1), (at(jingle(0.15, rng, 5), 0.01), 0.8)), 2.0)


def greatsword_hit(rng):
    # Greatsword hit: a heavy chop.
    return clip(mix((slice_(0.1, 5000, 1800, rng), 0.9), (at(thunk(0.3, 170, 55, rng, 1.0), 0.01), 1.1)), 2.0)


def dagger_hit(rng):
    # Twin Daggers hit: a tiny quick slice and tick.
    return mix((slice_(0.05, 7500, 3500, rng, 3.0), 0.9), (at(thunk(0.06, 300, 160, rng, 0.4), 0.005), 0.5))


def spear_hit(rng):
    # Spear hit: a sharp piercing thock.
    return clip(mix((slice_(0.04, 6000, 4000, rng, 3.0), 0.6), (at(knock(0.12, 820, rng, 150), 0.01), 1.0)), 1.5)


def halberd_hit(rng):
    # Halberd hit: an axe chopping in.
    chop = at(knock(0.2, 420, rng, 90), 0.01)
    body = at(thunk(0.25, 160, 60, rng, 0.6), 0.01)
    return clip(mix((slice_(0.08, 4500, 1500, rng), 0.8), (chop, 1.0), (body, 0.8)), 2.0)


def sunbeam_hit(rng):
    # Sunbeam Staff hit: a tiny sizzle; quiet, many a second.
    n = length(0.08)
    sizzle = mul(highpass(noise(n, rng), 4000), env(n, 0.001, 3))
    sizzle = [v if rng.random() < 0.4 else v * 0.1 for v in sizzle]
    return mix((sizzle, 0.7), (mul(sweep(n, 1500, 2400, 0.5), env(n, 0.001, 4)), 0.3))


def jinx_hit(rng):
    # Jinx Book hit: a hollow, eerie pop.
    n = length(0.25)
    pop = mul(sweep(n, 500, 180, 2, "tri"), env(n, 0.002, 3))
    return mix((pop, 0.8), (at(chime(1480, 0.3), 0.01), 0.15), (chime(1568, 0.3), 0.12))


def shortbow_hit(rng):
    # Shortbow hit: a small, light thwock.
    return knock(0.08, 1050, rng, 200)


def volley_hit(rng):
    # Volley Bow hit: a short soft thwock; five can land at once.
    return mix((knock(0.07, 900, rng, 180), 1.0), (slice_(0.02, 5000, 3000, rng), 0.3))


def bomb_toss(rng):
    # Alchemist's Bombs: a bottle flung, glass clinking and liquid sloshing.
    n = length(0.25)
    slosh = mul(bandpass(noise(n, rng), ramp(n, 400, 900), 4.0), swell(n, 0.4))
    return mix((whoosh(length(0.22), 600, 1600, rng, 3.0, 0.6), 0.7), (slosh, 0.6), (chime(2900, 0.15), 0.12))


def bomb_blast(rng):
    # Alchemist's Bombs: glass shattering into a fizzy boom.
    n = length(0.7)
    boom = mul(sweep(n, 110, 40, 3), env(n, 0.002, 2.5))
    blast = mul(lowpass(noise(n, rng), ramp(n, 3000, 250, 0.4)), env(n, 0.002, 2.2))
    fizz = mul(bandpass(noise(n, rng), 4500, 1.0), env(n, 0.05, 1.5))
    fizz = [v if rng.random() < 0.3 else 0.0 for v in fizz]
    return clip(mix((ice_shards(0.12, rng, 6), 1.0), (boom, 1.0), (blast, 1.0), (fizz, 0.5)), 1.8)


def bomb_hit(rng):
    # A bomb's blast hitting one enemy: a quick soft thump.
    return thunk(0.12, 220, 90, rng, 0.4)


def jinx_blast(rng):
    # Jinx Book's rune exploding: a dark arcane whump with a clashing ring.
    n = length(0.6)
    whump = mul(sweep(n, 160, 50, 2.5), env(n, 0.003, 2.5))
    air = mul(lowpass(noise(n, rng), ramp(n, 2000, 300, 0.5)), env(n, 0.003, 2.5))
    return clip(mix((whump, 1.0), (air, 0.8), (chime(740, 0.5), 0.25), (chime(784, 0.5), 0.2)), 1.6)


# Enemies and bosses.


def archer_loose(rng):
    # Goblin Archer: a crude, slack bow twang.
    n = length(0.2)
    hiss = mul(bandpass(noise(n, rng), ramp(n, 3000, 1500), 2.5), env(n, 0.005, 2))
    return mix((lowpass(string_thrum(0.3, 120, 14), 1500), 0.8), (at(hiss, 0.02), 0.35))


def arrow_thunk(rng):
    # An enemy arrow landing in wood or the ground.
    n = length(0.25)
    shake = [0.5 + 0.5 * math.sin(2 * math.pi * 32 * i / RATE) for i in range(n)]
    quiver = mul(tone(n, 110, ((1, 1.0), (2, 0.3))), env(n, 0.005, 3), shake)
    return mix((knock(0.12, 600, rng, 110), 1.0), (at(quiver, 0.02), 0.3))


def shaman_cast(rng):
    # Orc Shaman: a guttural grunt and a sickly spell whooshing off.
    n = length(0.4)
    spell = mul(sweep(n, 280, 420, 1, "tri"), swell(n, 0.3), wobble(n, 9, 0.35))
    air = whoosh(length(0.35), 600, 1800, rng)
    return mix((growl(0.25, 110, 90, rng), 0.6), (at(spell, 0.1), 0.4), (at(air, 0.1), 0.6))


def spell_land(rng):
    # An Orc Shaman's bolt landing: a fizzing magic splash.
    n = length(0.35)
    splash = mul(bandpass(noise(n, rng), ramp(n, 2500, 700), 1.5), env(n, 0.002, 2.5))
    pop = mul(sweep(length(0.15), 600, 200, 2, "tri"), env(length(0.15), 0.001, 3))
    return mix((splash, 0.8), (pop, 0.6), (at(sparkle(0.2, rng, 5, 1500, 3000), 0.02), 0.6))


def boss_warn(rng):
    # A boss winding up (and the new-lane warning): a low war horn blast.
    n = length(0.9)
    horn = mix((brass(110, 0.9, 0.08), 1.0), (brass(165, 0.9, 0.1), 0.5))
    rasp = mul(bandpass(noise(n, rng), 700, 2.0), swell(n, 0.2))
    return clip(mix((horn, 1.0), (rasp, 0.15)), 1.5)


def boss_slam(rng):
    # A boss slamming the ground: a massive boom, cracking stone and rumble.
    n = length(1.0)
    boom = mul(sweep(n, 90, 28, 3), env(n, 0.002, 2.5))
    rumble = mul(lowpass(noise(n, rng), 180), env(n, 0.01, 1.6))
    crack = mul(bandpass(noise(length(0.12), rng), 1500, 1.0), env(length(0.12), 0.0005, 2))
    parts = [(boom, 1.2), (rumble, 2.0), (crack, 0.6)]
    for _ in range(6):
        parts.append((at(knock(0.06, rng.uniform(500, 900), rng, 200), rng.uniform(0.1, 0.5)), 0.2))
    return clip(mix(*parts), 2.0)


def boss_roar(rng):
    # A boss roaring.
    n = length(1.0)
    breath = mul(bandpass(noise(n, rng), 900, 1.0), swell(n, 0.25))
    return clip(mix((growl(1.0, 95, 70, rng, 0.7), 1.0), (growl(1.0, 142, 105, rng, 0.7), 0.5), (breath, 0.4)), 1.8)


def boss_throw(rng):
    # A boss hurling something: a heavy grunt and a big whoosh.
    return mix((growl(0.2, 120, 100, rng), 0.5), (at(whoosh(length(0.45), 200, 900, rng, 2.0, 0.5), 0.08), 1.0))


def boulder_land(rng):
    # A boulder crashing down: a heavy thud and rocks scattering.
    n = length(0.5)
    parts = [(thunk(0.5, 110, 35, rng, 1.2), 1.2), (mul(lowpass(noise(n, rng), 400), env(n, 0.002, 2.5)), 0.9)]
    for _ in range(8):
        parts.append((at(knock(0.05, rng.uniform(700, 1400), rng, 250), rng.uniform(0.05, 0.4)), 0.2))
    return clip(mix(*parts), 2.0)


def log_roll(rng):
    # A rolling log: a low rumble with wooden knocks as it turns.
    n = length(0.9)
    parts = [(mul(lowpass(noise(n, rng), 160), swell(n, 0.3)), 1.6)]
    for k in range(6):
        parts.append((at(knock(0.1, 260, rng, 70), 0.05 + k * 0.13), 0.35))
    return clip(mix(*parts), 1.5)


def mortar_fire(rng):
    # A mortar firing: a deep hollow "foomp".
    n = length(0.45)
    foomp = mul(sweep(n, 140, 60, 2), env(n, 0.005, 2.5))
    air = mul(lowpass(noise(n, rng), ramp(n, 1500, 200, 0.5)), env(n, 0.003, 3))
    return clip(mix((foomp, 1.0), (air, 0.9)), 1.6)


def boar_charge(rng):
    # A boar charging off: a snort and scrabbling hooves.
    n = length(0.2)
    snort = mul(bandpass(noise(n, rng), 600, 1.5), swell(n, 0.3), [0.6 + 0.4 * math.sin(2 * math.pi * 40 * i / RATE) for i in range(n)])
    parts = [(snort, 1.0), (at(growl(0.15, 160, 120, rng), 0.05), 0.4)]
    for k in range(6):
        parts.append((at(knock(0.05, 500, rng, 100), 0.2 + k * 0.07), 0.4))
    return mix(*parts)


def wall_slam(rng):
    # A hard knock into a wall: a heavy body slam with crumbling bits.
    n = length(0.4)
    slam = mul(sweep(n, 100, 35, 2), env(n, 0.001, 3))
    body = mul(lowpass(noise(n, rng), 800), env(n, 0.001, 3))
    parts = [(slam, 1.2), (body, 1.0)]
    for _ in range(4):
        parts.append((at(knock(0.04, rng.uniform(900, 1500), rng, 300), rng.uniform(0.05, 0.25)), 0.15))
    return clip(mix(*parts), 2.0)


# Building and repair.


def build_frame(rng):
    # A trap's frame going up: three quick hammer knocks.
    return mix(*((at(knock(0.09, f, rng, 140), k * 0.16), 0.8) for k, f in enumerate((520, 560, 500))))


def build_done(rng):
    # A trap finished: a dusty poof and a bright little ding.
    n = length(0.35)
    poof = mul(lowpass(noise(n, rng), ramp(n, 1500, 300, 0.5)), env(n, 0.01, 2.5))
    return mix((poof, 0.7), (at(chime(1568, 0.5), 0.04), 0.35), (at(chime(2093, 0.5), 0.09), 0.25))


def repair_start(rng):
    # Repair under way: a wrench ratcheting.
    parts = []
    for k in range(5):
        m = length(0.02)
        parts.append((at(mul(bandpass(noise(m, rng), 3000, 2.0), env(m, 0.0005, 3)), k * 0.05), 0.5))
        parts.append((at(knock(0.03, 1400, rng, 400), k * 0.05), 0.25))
    return mix(*parts)


def repair_done(rng):
    # Repair finished: a firm tap and a rising two-note ding.
    return mix((knock(0.1, 700, rng, 150), 0.7), (at(chime(1319, 0.45), 0.08), 0.3), (at(chime(1760, 0.5), 0.16), 0.3))


LOOPS = {"LobbyMusic", "CombatMusic", "MatchAmbience", "MatchBreeze"}


# Each sound and the import batch it belongs to; a batch is one folder, assets/sounds/<batch>/, imported in
# one go. Keep the order: a sound's seed is its place in this list.
SOUNDS = {
    "BlasterShot": blaster_shot,
    "HammerSwing": hammer_swing,
    "HammerSlam": hammer_slam,
    "FoamBurst": foam_burst,
    "GroundPound": ground_pound,
    "EnemyHit": enemy_hit,
    "EnemyPop": enemy_pop,
    "CoreHit": core_hit,
    "SpringBoing": spring_boing,
    "GlovePunch": glove_punch,
    "BonkerThunk": bonker_thunk,
    "SprinklerSplash": sprinkler_splash,
    "ZapCrackle": zap_crackle,
    "MagmaGlob": magma_glob,
    "PlaceDefense": place_defense,
    "SellDefense": sell_defense,
    "PlaceDenied": place_denied,
    "PunchSwing": punch_swing,
    "Punch": punch,
    "ArmorClank": armor_clank,
    "ArmorBreak": armor_break,
    "UpgradeDefense": upgrade_defense,
    "DefenseDazed": defense_dazed,
    "WaveStart": wave_start,
    "WaveCleared": wave_cleared,
    "ShutterLift": shutter_lift,
    "ShutterClang": shutter_clang,
    "ShopBuy": shop_buy,
    "BarricadePlace": barricade_place,
    "BarricadeHit": barricade_hit,
    "BarricadeBreak": barricade_break,
    "BarricadeRestore": barricade_restore,
    "PerkDeal": perk_deal,
    "PerkPick": perk_pick,
    "ComboMultiplier": combo_multiplier,
    "StatusRooted": status_rooted,
    "StatusStaggered": status_staggered,
    "StatusSlowed": status_slowed,
    "StatusRusted": status_rusted,
    "OfferShow": offer_show,
    "PurchaseGranted": purchase_granted,
    "SnapTilesPop": snap_tiles_pop,
    "GooSquelch": goo_squelch,
    "CoalsFlare": coals_flare,
    "MouseTrapSnap": mouse_trap_snap,
    "FrostWhoosh": frost_whoosh,
    "FlameWhoosh": flame_whoosh,
    "RustHiss": rust_hiss,
    "ClawClamp": claw_clamp,
    "DartPop": dart_pop,
    "CorkThunk": cork_thunk,
    "WreckingSwoosh": wrecking_swoosh,
    "SwordSwish": sword_swish,
    "SwordWhack": sword_whack,
    "WandZap": wand_zap,
    "BowTwang": bow_twang,
    "BoomerangThrow": boomerang_throw,
    "BoomerangWhirr": boomerang_whirr,
    "BoomerangHit": boomerang_hit,
    "WallThud": wall_thud,
    "HedgePrick": hedge_prick,
    "StormShower": storm_shower,
    "ThunderCrack": thunder_crack,
    "LevelUp": level_up,
    "FormLevelUp": form_level_up,
    "Unlock": unlock,
    "Achievement": achievement,
    "GoalDone": goal_done,
    "MenuOpen": menu_open,
    "MenuClose": menu_close,
    "PartyJoin": party_join,
    "UiClick": ui_click,
    "SeasonTier": season_tier,
    "LobbyMusic": lobby_music,
    "CombatMusic": combat_music,
    "MatchAmbience": match_ambience,
    "MatchBreeze": match_breeze,
    "BowLoose": bow_loose,
    "UiHover": ui_hover,
    "UiTap": ui_tap,
    "BoltHit": bolt_hit,
    "HammerHit": hammer_hit,
    "PunchHit": punch_hit,
    "SwordHit": sword_hit,
    "WandHit": wand_hit,
    "ArrowHit": arrow_hit,
    "BuildOn": build_on,
    "BuildOff": build_off,
    "BuildTick": build_tick,
    "PlaceSet": place_set,
    "IcicleCrack": icicle_crack,
    "BrambleSnag": bramble_snag,
    "LodestoneHum": lodestone_hum,
    "JinxChime": jinx_chime,
    "GnomeHorn": gnome_horn,
    "DecoyTaunt": decoy_taunt,
    "CannonBoom": cannon_boom,
    "PrismHum": prism_hum,
    "WispZip": wisp_zip,
    "ThornwheelRasp": thornwheel_rasp,
    "ChakramWhirr": chakram_whirr,
    "FlowerChime": flower_chime,
    "BannerFlap": banner_flap,
    "BountyTag": bounty_tag,
    "CrystalHum": crystal_hum,
    "ArbalestShot": arbalest_shot,
    "HookShot": hook_shot,
    "MaulSlam": maul_slam,
    "FlailWhoosh": flail_whoosh,
    "GreatswordSwing": greatsword_swing,
    "DaggerStab": dagger_stab,
    "SpearThrust": spear_thrust,
    "HalberdSweep": halberd_sweep,
    "SunbeamPulse": sunbeam_pulse,
    "JinxCast": jinx_cast,
    "ShortbowLoose": shortbow_loose,
    "VolleyLoose": volley_loose,
    "ArbalestHit": arbalest_hit,
    "HookHit": hook_hit,
    "MaulHit": maul_hit,
    "FlailHit": flail_hit,
    "GreatswordHit": greatsword_hit,
    "DaggerHit": dagger_hit,
    "SpearHit": spear_hit,
    "HalberdHit": halberd_hit,
    "SunbeamHit": sunbeam_hit,
    "JinxHit": jinx_hit,
    "ShortbowHit": shortbow_hit,
    "VolleyHit": volley_hit,
    "BombToss": bomb_toss,
    "BombBlast": bomb_blast,
    "BombHit": bomb_hit,
    "JinxBlast": jinx_blast,
    "ArcherLoose": archer_loose,
    "ArrowThunk": arrow_thunk,
    "ShamanCast": shaman_cast,
    "SpellLand": spell_land,
    "BossWarn": boss_warn,
    "BossSlam": boss_slam,
    "BossRoar": boss_roar,
    "BossThrow": boss_throw,
    "BoulderLand": boulder_land,
    "LogRoll": log_roll,
    "MortarFire": mortar_fire,
    "BoarCharge": boar_charge,
    "WallSlam": wall_slam,
    "BuildFrame": build_frame,
    "BuildDone": build_done,
    "RepairStart": repair_start,
    "RepairDone": repair_done,
}
FIRST_OF_BATCH = {
    "BlasterShot": "0.1",
    "PunchSwing": "0.2.14.1",
    "SnapTilesPop": "0.3.5.1",
    "StormShower": "0.4.0.7",
    "LevelUp": "0.4.18.1",
    "SeasonTier": "0.4.18.4",
    "LobbyMusic": "0.4.18.5",
    "MatchBreeze": "0.4.19.2",
    "UiHover": "0.4.19.4",
    "BoltHit": "0.4.19.5",
    "IcicleCrack": "0.5.43.0",
}


def batches():
    batch = None
    for name in SOUNDS:
        batch = FIRST_OF_BATCH.get(name, batch)
        yield name, batch


if __name__ == "__main__":
    # Run: python scripts/gen_sounds.py [batch]  (no batch = all of them)
    only = sys.argv[1] if len(sys.argv) > 1 else None
    for i, (name, batch) in enumerate(batches()):
        if only is None or batch == only:
            done = finish_loop if name in LOOPS else finish
            save(batch, name, done(SOUNDS[name](random.Random(i))))
            print(f"{batch}/{name}")

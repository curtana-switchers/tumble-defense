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
}
FIRST_OF_BATCH = {"BlasterShot": "0.1", "PunchSwing": "0.2.14.1"}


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
            save(batch, name, finish(SOUNDS[name](random.Random(i))))
            print(f"{batch}/{name}")

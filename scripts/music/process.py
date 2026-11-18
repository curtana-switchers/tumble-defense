# Splits map songs into Melody (other+vocals) and Beat (drums+bass) stems with Demucs, trims both to the song's
# length (tail silence cut, short fade), applies one loudness gain to both, encodes OGG. Full songs (lobby, VIP,
# bosses) are only trimmed, normalized and encoded.
# usage: python process.py <src root> <out root> <plan.tsv>   (plan lines: src_relpath<TAB>out_name<TAB>split|full)
import os, subprocess, sys, json, re, shutil

src_root, out_root, plan_path = sys.argv[1:4]
VENV_PY = os.path.expanduser("~/.venvs/demucs/Scripts/python.exe")
WORK = os.path.join(src_root, "_stems")
TARGET_LUFS = -16.0
FADE = 1.5


def run(args, **kw):
    r = subprocess.run(args, capture_output=True, text=True, **kw)
    if r.returncode != 0:
        raise RuntimeError(" ".join(args) + "\n" + r.stderr[-2000:])
    return r


def end_of_sound(path):
    # last time the mix is above -45 dB
    r = run(["ffmpeg", "-hide_banner", "-i", path, "-af", "silencedetect=n=-45dB:d=0.5", "-f", "null", "-"])
    dur = float(json.loads(run(["ffprobe", "-v", "quiet", "-print_format", "json", "-show_format", path]).stdout)["format"]["duration"])
    starts = [float(x) for x in re.findall(r"silence_start: ([\d.]+)", r.stderr)]
    ends = [float(x) for x in re.findall(r"silence_end: ([\d.]+)", r.stderr)]
    if starts and (len(ends) < len(starts)) and starts[-1] > dur * 0.5:
        return starts[-1] + 0.3
    return dur


def loudness(path):
    r = run(["ffmpeg", "-hide_banner", "-i", path, "-af", "loudnorm=print_format=json", "-f", "null", "-"])
    s = r.stderr[r.stderr.rindex("{"):]
    return float(json.loads(s[: s.index("}") + 1])["input_i"])


def encode(inputs, out, length, gain_db):
    os.makedirs(os.path.dirname(out), exist_ok=True)
    args = ["ffmpeg", "-hide_banner", "-y"]
    for i in inputs:
        args += ["-i", i]
    mix = "".join(f"[{n}:a]" for n in range(len(inputs)))
    pre = f"{mix}amix=inputs={len(inputs)}:normalize=0," if len(inputs) > 1 else f"{mix}"
    chain = (f"{pre}atrim=0:{length:.3f},afade=t=in:d=0.03,afade=t=out:st={length - FADE:.3f}:d={FADE},"
             f"volume={gain_db:.2f}dB,alimiter=limit=0.95[o]")
    args += ["-filter_complex", chain, "-map", "[o]", "-ar", "48000", "-c:a", "libvorbis", "-q:a", "5", out]
    run(args)


report = []
for line in open(plan_path, encoding="utf-8"):
    line = line.rstrip("\n")
    if not line or line.startswith("#"):
        continue
    rel, name, kind = line.split("\t")
    src = os.path.join(src_root, rel)
    length = end_of_sound(src)
    gain = TARGET_LUFS - loudness(src)
    if kind == "split":
        stems_dir = os.path.join(WORK, name)
        if not os.path.isdir(os.path.join(stems_dir, "htdemucs")):
            run([VENV_PY, "-m", "demucs", "-n", "htdemucs", "-o", stems_dir, "--filename", "{stem}.{ext}", src])
        d = os.path.join(stems_dir, "htdemucs")
        st = {s: os.path.join(d, s + ".wav") for s in ("drums", "bass", "other", "vocals")}
        encode([st["other"], st["vocals"]], os.path.join(out_root, name + "Melody.ogg"), length, gain)
        encode([st["drums"], st["bass"]], os.path.join(out_root, name + "Beat.ogg"), length, gain)
        vox = loudness(st["vocals"])
        report.append(f"{name}\t{length:.1f}s\tgain {gain:+.1f}dB\tvocals {vox:.1f} LUFS")
    else:
        encode([src], os.path.join(out_root, name + ".ogg"), length, gain)
        report.append(f"{name}\t{length:.1f}s\tgain {gain:+.1f}dB")
    print(report[-1], flush=True)

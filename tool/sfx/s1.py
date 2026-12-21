"""Birinci Sezon sesleri: hikaye efektleri (MP3) ve Tamag ortam döngüsü (OGG).
Kaynak: Freesound CC0 kayıtları (kaynaklar.json) + kodla sentez. Freesound
20 Ara'da bu makineye 403 verdi; kahkaha 21 Ara'da eklendi (559107).
Ham: <id>.wav 44.1 kHz mono; ruzgar.wav = assets/audio/ambience/ruzgar.ogg,
tislama.wav = assets/audio/sfx/yilan_tislama.mp3 çözülmüş hali.
Kullanım: python3 -I s1.py HAM_KLASOR SFX_CIKTI AMBIENCE_CIKTI"""
import os, re, subprocess, sys, wave
import numpy as np

RAW, SFX_OUT, AMB_OUT = sys.argv[1:4]
SR = 44100
rng = np.random.default_rng(2026)

def load(i):
    w = wave.open(os.path.join(RAW, f"{i}.wav"))
    return np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768

def norm(x):
    return x / max(1e-6, np.abs(x).max())

def fade(x, fin=0.005, fout=0.05):
    x = x.copy(); a, b = int(fin * SR), int(fout * SR)
    if a: x[:a] *= np.linspace(0, 1, a)
    if b: x[-b:] *= np.linspace(1, 0, b) ** 2
    return x

def seg(i, a=0.0, b=None, fin=0.005, fout=0.05, gain_db=0.0, rate=1.0):
    x = load(i)[int(a * SR): int(b * SR) if b else None].copy()
    if rate != 1.0:
        n = int(len(x) / rate)
        x = np.interp(np.arange(n) * rate, np.arange(len(x)), x).astype(np.float32)
    return fade(norm(x), fin, fout) * 10 ** (gain_db / 20)

def mix(*parts):
    n = max(int(t * SR) + len(s) for t, s in parts)
    y = np.zeros(n, np.float32)
    for t, s in parts:
        k = int(t * SR); y[k:k + len(s)] += s
    return y

def lp_fast(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 / np.sqrt(1 + (f / fc) ** 4)
    return np.fft.irfft(X, len(x)).astype(np.float32)

def reverb(x, t=1.2, wet=0.35):
    n = int(t * SR); ir = rng.standard_normal(n).astype(np.float32) * np.exp(-np.linspace(0, 7, n))
    w = np.convolve(x, ir)[: len(x) + n] if len(x) < 30000 else np.fft.irfft(
        np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n), len(x) + n)
    w = np.pad(w, (0, max(0, len(x) + n - len(w))))[: len(x) + n]
    y = np.zeros(len(x) + n, np.float32); y[: len(x)] += x
    return y + norm(w).astype(np.float32) * wet * np.abs(x).max()

def tone(freqs, dur, decay, amps=None):
    t = np.arange(int(dur * SR)) / SR; y = np.zeros_like(t)
    for k, f in enumerate(freqs):
        y += (amps[k] if amps else 1 / (k + 1)) * np.sin(2 * np.pi * f * t) * np.exp(-t * decay * (1 + k * 0.4))
    return fade(y.astype(np.float32), 0.001, 0.02)

def clink(f0):
    # Metal: uyumsuz kısmi tonlar.
    return tone([f0, f0 * 2.76, f0 * 5.40, f0 * 8.93], 0.45, 9)

def akce():
    parts = []; t = 0.0
    for k in range(7):
        parts.append((t, clink(rng.uniform(2400, 3600)) * rng.uniform(0.4, 1))); t += rng.uniform(0.04, 0.13)
    return reverb(mix(*parts), 0.4, 0.15)

def zincir():
    snap = seg(441666, 0.0, 0.5, fout=0.2) * 0.6
    hit = seg(698583, 0.0, 0.6, fout=0.3)
    parts = [(0, hit), (0.02, snap)]
    t = 0.12
    for k in range(9):
        parts.append((t, clink(rng.uniform(900, 1700)) * rng.uniform(0.3, 0.8))); t += rng.uniform(0.05, 0.16)
    return reverb(mix(*parts), 0.6, 0.2)

def su_damlasi():
    t = np.arange(int(0.12 * SR)) / SR
    f = 900 + 1400 * (t / t[-1]) ** 0.5
    d = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 35)
    return reverb(fade(d.astype(np.float32), 0.001, 0.03), 2.2, 0.55)

def rumble(dur, fc=60, seed=1):
    r = np.random.default_rng(seed); n = int(dur * SR)
    x = lp_fast(r.standard_normal(n).astype(np.float32), fc)
    env = lp_fast(np.abs(r.standard_normal(n)).astype(np.float32), 3) + 0.4
    return fade(norm(x * env), 0.4, 0.8)

def deprem():
    parts = [(0, rumble(3.2, 55)), (0.3, seg(522099, gain_db=-4)), (1.1, seg(431019, gain_db=-8)),
             (1.6, seg(431019, rate=0.8, gain_db=-10)), (2.0, seg(431019, rate=0.9, gain_db=-9))]
    return mix(*parts)

def tas_kapi():
    n = int(2.6 * SR); r = np.random.default_rng(7)
    grit = lp_fast(r.standard_normal(n).astype(np.float32), 700)
    am = 0.6 + 0.4 * np.sin(2 * np.pi * 13 * np.arange(n) / SR) * lp_fast(r.standard_normal(n).astype(np.float32), 4)
    g = fade(norm(grit * am), 0.3, 0.5) * 0.6
    return mix((0, rumble(2.8, 70, 3)), (0, g), (2.5, seg(431019, rate=0.6)))

def kanat():
    w = seg(701104, 0.0, 1.0, fin=0.02, fout=0.3)
    beats = [(k * 0.55, lp_fast(w, 900) * (1 - k * 0.12)) for k in range(5)]
    return mix(*beats)

def dev_bogurme():
    return reverb(seg(676482, rate=0.62, fin=0.02, fout=0.5), 1.5, 0.3)

def ejderha():
    roar = seg(676482, rate=0.78, fin=0.02, fout=0.6)
    return reverb(mix((0, roar), (0.1, seg(244926, 0, 2.2, fout=0.8, gain_db=-5)),
                      (0.0, seg("tislama", 0, 1.6, fout=0.6, gain_db=-8, rate=0.8))), 1.2, 0.25)

def civciv():
    parts = []; t = 0.0
    for k in range(10):
        d = rng.uniform(0.12, 0.22); tt = np.arange(int(d * SR)) / SR
        f0 = rng.uniform(2200, 3200); f = f0 * (1 + 0.5 * np.sin(np.pi * tt / d)) + 120 * np.sin(2 * np.pi * 40 * tt)
        c = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * tt / d) ** 0.6
        parts.append((t, c.astype(np.float32) * rng.uniform(0.4, 1))); t += rng.uniform(0.08, 0.25)
    return reverb(mix(*parts), 0.8, 0.2)

def kam_davulu():
    b = seg(419774, fout=0.3)
    return mix(*[(k * 0.42, b * (1.0 if k % 2 == 0 else 0.7)) for k in range(6)])

def kahkaha():
    # Arçura: ince, uzun, ağaçlar arasında yankılanan kahkaha (Freesound 559107).
    x = seg(559107, 0.6, 4.2, fin=0.02, fout=0.5)
    echo = mix((0, x), (0.32, x * 0.35), (0.71, x * 0.15))
    return reverb(echo, 2.0, 0.4)

def tamag_loop(length=30.0):
    x = load("ruzgar")[: int((length + 3) * SR)]
    n = int(length * SR)
    w = np.interp(np.arange(int(len(x) / 0.7)) * 0.7, np.arange(len(x)), x)[:n].astype(np.float32)
    w = lp_fast(w, 500)
    # Döngü: kuyruğu başa bindirmek yerine çok yavaş gelen bir uğultu + damlalar.
    X = int(3 * SR); t = np.linspace(0, np.pi / 2, X)
    w[:X] = w[:X] * np.sin(t) + w[n - X:n] * np.cos(t); w = w[: n - X]
    L = len(w)
    drone = rumble(L / SR + 1, 45, 11)[:L] * 0.5
    y = norm(w) + drone
    d = su_damlasi()
    for s in (2.3, 9.1, 14.0, 21.7):
        k = int(s * SR); m = min(len(d), L - k); y[k:k + m] += d[:m] * 0.25
    return y

SFX = {
    "akce": (-19, akce), "zincir_kirilma": (-15, zincir), "su_damlasi": (-22, su_damlasi),
    "deprem": (-14, deprem), "tas_kapi": (-15, tas_kapi), "kanat_cirpma": (-16, kanat),
    "dev_bogurme": (-14, dev_bogurme), "ejderha_kukreme": (-14, ejderha), "civciv_cigligi": (-18, civciv),
    "kam_davulu": (-15, kam_davulu), "kahkaha": (-17, kahkaha),
}
AMB = {"tamag": (-27, tamag_loop)}

def lufs(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1])

def write(y, path_wav):
    y = y / max(1e-6, np.abs(y).max()) * 0.5
    with wave.open(path_wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())

def build(table, out, ext, loop_mode):
    os.makedirs(out, exist_ok=True)
    for name, (target, fn) in table.items():
        tmp = os.path.join(out, name + ".tmp.wav")
        write(fn(), tmp)
        gain = target - lufs(tmp)
        af = f"highpass=f=35,volume={gain:.2f}dB" + ("" if loop_mode else ",alimiter=limit=0.84:level=false")
        dst = os.path.join(out, f"{name}.{ext}")
        codec = ["-c:a", "libvorbis", "-q:a", "3"] if ext == "ogg" else ["-b:a", "128k"]
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-af", af, *codec, dst], check=True)
        os.remove(tmp)
        print(f"{name:16} {lufs(dst):6.1f} LUFS  {os.path.getsize(dst)//1024} KB")

build(SFX, SFX_OUT, "mp3", False)
build(AMB, AMB_OUT, "ogg", True)

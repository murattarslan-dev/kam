"""Savaş efektleri (21 Ara, Murat: "sesler zayıf"): isabet, kritik, kan, ıska,
ölüm, iyileşme, zehir, yanma, güç (evrim/mucize).
Kaynak: Freesound CC0 kayıtları (kaynaklar.json) + kodla sentez.
Ham: <id>.wav 44.1 kHz mono (Freesound HQ önizlemeden çözülmüş).
Kullanım: python3 -I savas.py HAM_KLASOR SFX_CIKTI"""
import os, re, subprocess, sys, wave
import numpy as np

RAW, SFX_OUT = sys.argv[1:3]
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

def rumble(dur, fc=60, seed=1):
    r = np.random.default_rng(seed); n = int(dur * SR)
    x = lp_fast(r.standard_normal(n).astype(np.float32), fc)
    env = lp_fast(np.abs(r.standard_normal(n)).astype(np.float32), 3) + 0.4
    return fade(norm(x * env), 0.4, 0.8)

def hp_fast(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 - 1 / np.sqrt(1 + (f / fc) ** 4)
    return np.fft.irfft(X, len(x)).astype(np.float32)

def sub(f0=62, dur=0.35, decay=14, sweep=0.5):
    # Gövde vuruşu: aşağı kayan alçak sinüs (telefon hoparlöründe de "tok" duyulsun diye 2. harmonikli).
    t = np.arange(int(dur * SR)) / SR
    f = f0 * (1 + sweep * np.exp(-t * 30))
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = (np.sin(ph) + 0.35 * np.sin(2 * ph)) * np.exp(-t * decay)
    return fade(y.astype(np.float32), 0.001, 0.03)

def crack(dur=0.06, fc=2500, seed=3):
    r = np.random.default_rng(seed); n = int(dur * SR)
    x = hp_fast(r.standard_normal(n).astype(np.float32), fc)
    return fade(norm(x) * np.exp(-np.arange(n) / SR * 60).astype(np.float32), 0.0005, 0.01)

def vurus():
    # Her isabette saldırı sesinin altına binen tok darbe.
    return mix((0, seg(490769, 0.03, 0.27, 0.001, 0.05)), (0.005, sub() * 0.9), (0.0, crack() * 0.35))

def vurus_kritik():
    # Kritik: ağır darbe, uzun alçak gümbürtü ve kısa yankı.
    boom = lp_fast(seg(718005, 0.0, 1.4, 0.001, 0.5), 2500)
    return reverb(mix((0, seg(490769, 0.03, 0.27, 0.001, 0.05)), (0.0, sub(48, 0.7, 7, 0.8) * 1.2),
                      (0.0, crack(0.09, 1800, 5) * 0.5), (0.02, boom * 0.7)), 0.6, 0.18)

def kan():
    # Yakın dövüş isabetinde hafif kan/et sesi.
    return mix((0, seg(411671, 0.07, 0.38, 0.002, 0.08)), (0.0, seg(406464, 0.06, 0.4, 0.001, 0.1) * 0.6))

def iska():
    return seg(389590, 0.0, 0.32, 0.002, 0.08)

def olum():
    # Yere düşüş: gövde çarpması ve toz.
    fall = seg(417994, 0.2, 1.5, 0.01, 0.4)
    return mix((0, fall), (0.06, sub(45, 0.6, 8, 0.4) * 0.8))

def iyilesme():
    # Yumuşak, yükselen çan parıltısı.
    return reverb(mix((0, seg(876169, 0.0, 1.8, 0.002, 0.6)), (0.05, seg(562292, 0.0, 1.1, 0.002, 0.4) * 0.45)), 0.8, 0.2)

def zehir():
    # Yeşil zehir: ıslak fokurtu ve tıslama.
    bub = seg(533147, 2.2, 3.2, 0.05, 0.3)
    hiss = hp_fast(rng.standard_normal(int(0.7 * SR)).astype(np.float32), 4000)
    hiss = fade(norm(hiss) * np.exp(-np.arange(len(hiss)) / SR * 5).astype(np.float32), 0.05, 0.2)
    return mix((0, seg(773909, 0.03, 0.8, 0.002, 0.2)), (0.1, bub * 0.7), (0.05, hiss * 0.18))

def yanma():
    # Ateş isabeti / yanma: alev patlaması ve çıtırtı kuyruğu.
    return mix((0, seg(442871, 0.0, 0.43, 0.001, 0.1)), (0.04, seg(431174, 0.0, 1.05, 0.002, 0.4) * 0.85),
               (0.0, sub(70, 0.3, 12, 0.3) * 0.5))

def guc():
    # Evrim ve mucize: yükselen güç ve parıltı patlaması.
    return reverb(mix((0, seg(683185, 0.0, 1.9, 0.002, 0.5)), (0.75, seg(880771, 0.0, 1.8, 0.002, 0.6) * 0.6),
                      (0.85, sub(55, 0.8, 5, 0.6) * 0.7)), 1.0, 0.22)

SFX = {
    "vurus": (-14, vurus), "vurus_kritik": (-13, vurus_kritik), "kan": (-17, kan), "iska": (-18, iska),
    "olum": (-15, olum), "iyilesme": (-17, iyilesme), "zehir": (-16, zehir), "yanma": (-15, yanma),
    "guc": (-15, guc),
}

def lufs(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "apad=whole_dur=1.2,ebur128", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1])

def write(y, path_wav):
    y = y / max(1e-6, np.abs(y).max()) * 0.5
    with wave.open(path_wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())

def build(table, out, ext, loop_mode):
    # Kısa vuruşlar sınırlayıcıda ezilir: hedefe yaklaşana dek kazancı artırıp yeniden kodlar.
    os.makedirs(out, exist_ok=True)
    for name, (target, fn) in table.items():
        tmp = os.path.join(out, name + ".tmp.wav")
        write(fn(), tmp)
        gain = target - lufs(tmp)
        dst = os.path.join(out, f"{name}.{ext}")
        codec = ["-c:a", "libvorbis", "-q:a", "3"] if ext == "ogg" else ["-b:a", "128k"]
        for _ in range(4):
            af = f"highpass=f=35,volume={gain:.2f}dB" + ("" if loop_mode else ",alimiter=limit=0.84:level=false")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-af", af, *codec, dst], check=True)
            miss = target - lufs(dst)
            if abs(miss) < 0.7 or gain > 18:
                break
            gain += miss
        os.remove(tmp)
        print(f"{name:16} {lufs(dst):6.1f} LUFS  {os.path.getsize(dst)//1024} KB")



build(SFX, SFX_OUT, "mp3", False)

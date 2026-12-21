"""İkinci Sezon sesleri: hikaye efektleri (MP3) ve yangın ortam döngüsü (OGG).
Kaynak: Freesound CC0 kayıtları (kaynaklar.json) + kodla sentez.
Ham: <id>.wav 44.1 kHz mono (Freesound HQ önizlemeden çözülmüş).
Kullanım: python3 -I s2.py HAM_KLASOR SFX_CIKTI AMBIENCE_CIKTI"""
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

def rumble(dur, fc=60, seed=1):
    r = np.random.default_rng(seed); n = int(dur * SR)
    x = lp_fast(r.standard_normal(n).astype(np.float32), fc)
    env = lp_fast(np.abs(r.standard_normal(n)).astype(np.float32), 3) + 0.4
    return fade(norm(x * env), 0.4, 0.8)

def hp_fast(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 - 1 / np.sqrt(1 + (f / fc) ** 4)
    return np.fft.irfft(X, len(x)).astype(np.float32)

def fisilti():
    # Babanın hayali / Al Karısı'nın sesi: üst üste, yankılı fısıltılar.
    a = lp_fast(seg(234044, 0.6, 4.1, fin=0.3, fout=0.6), 4500)
    b = lp_fast(seg(570851, 1.2, 2.4, fin=0.1, fout=0.4, rate=0.9, gain_db=-6), 4000)
    c = lp_fast(seg(570851, 5.4, 6.6, fin=0.1, fout=0.4, rate=0.85, gain_db=-8), 4000)
    return reverb(mix((0, a), (0.8, b), (2.2, c)), 2.0, 0.45)

def albasti():
    # Al Karısı'nın imzası: ince, buz gibi bir çınlama (cam şarkısı + titreyen tiz ton).
    g = seg(145513, 2.0, 5.0, fin=0.6, fout=1.0, rate=1.5)
    t = np.arange(len(g)) / SR
    env = np.sin(np.pi * t / t[-1]) ** 2
    shimmer = (np.sin(2 * np.pi * 2637 * t) + 0.5 * np.sin(2 * np.pi * 3951 * t)) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t))
    y = hp_fast(g, 600) * env + shimmer.astype(np.float32) * env * 0.12
    return reverb(y.astype(np.float32), 2.5, 0.5)

def tas_catlama():
    # Kutlu Dağ kayası: çatırdayan çatlaklar, sonra kopan kaya ve gürleme.
    cracks = seg(489905, 0.8, 3.2, fin=0.01, fout=0.3)
    crash = seg(703247, 0.0, 2.4, fin=0.005, fout=0.8)
    return reverb(mix((0, cracks * 0.8), (1.9, crash), (1.9, rumble(2.6, 60, 5) * 0.7)), 1.6, 0.3)

def budama():
    # Ülgen'in bahçesi: bıçak/makas dalı keser, dal kırılıp düşer.
    snip = seg(707531, 2.55, 3.15, fin=0.003, fout=0.15)
    snap = seg(452570, 0.0, 0.5, fin=0.002, fout=0.2, gain_db=-4)
    return reverb(mix((0, snip), (0.35, snap)), 0.6, 0.15)

def yangin_loop():
    # Yanan oba: çıtırdayan büyük ateş, dikişsiz döngü (uç kısımlar çapraz geçişli).
    x = load(249418)
    n = len(x); X = int(1.5 * SR); t = np.linspace(0, np.pi / 2, X)
    y = x[: n - X].copy()
    y[:X] = x[:X] * np.sin(t) + x[n - X:] * np.cos(t)
    wind = lp_fast(rumble(len(y) / SR + 0.1, 120, 9)[: len(y)], 400) * 0.25
    return norm(y) + wind

SFX = {
    "fisilti": (-20, fisilti), "albasti": (-19, albasti),
    "tas_catlama": (-14, tas_catlama), "budama": (-17, budama),
}
AMB = {"yangin": (-27, yangin_loop)}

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

"""Üçüncü Sezon sesleri: hikaye efektleri (MP3).
Kaynak: Freesound CC0 kayıtları (kaynaklar.json) + kodla sentez.
Ham: <id>.wav 44.1 kHz mono (Freesound HQ önizlemeden çözülmüş).
Kullanım: python3 -I s3.py HAM_KLASOR SFX_CIKTI"""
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

def kisneme():
    # Tulpar / Tarkan'ın atı: tek, uzun bir kişneme ve hafif açık hava yankısı.
    return reverb(seg(59569, 0.15, 2.4, fin=0.01, fout=0.4), 1.0, 0.2)

def at_nali():
    # Dörtnala uzaklaşan at (veda): toprakta nal sesi, gittikçe kısılıp boğuklaşır.
    x = seg(175356, 0.2, 5.8, fin=0.05, fout=0.05)
    t = np.arange(len(x)) / SR
    far = np.clip((t - 1.5) / (t[-1] - 1.5), 0, 1)
    y = x * (1 - far) ** 1.6 + lp_fast(x, 900) * (1 - far) * far * 0.8
    return fade(y.astype(np.float32), 0.05, 0.4)

def capa():
    # Kayra'nın çapası: üç vuruş; çelik toprağa girer, kesekler dağılır.
    x = load(707535)
    def grain(a):
        g = x[int(a * SR): int((a + 0.32) * SR)].copy()
        return fade(norm(g), 0.002, 0.15)
    t = np.arange(int(0.25 * SR)) / SR
    thud = (np.sin(2 * np.pi * 70 * t) * np.exp(-t * 28)).astype(np.float32)
    hits = [(0.0, grain(1.0)), (1.15, grain(2.3) * 0.9), (2.3, grain(3.2))]
    parts = [(a, g) for a, g in hits] + [(a, thud * 0.7) for a, _ in hits]
    return reverb(mix(*parts), 0.4, 0.12)

def koruk():
    # Demir dağın körükleri: iki uzun hava basışı, her basışta ateş harlanır.
    bed = seg(386149, 0.0, 4.8, fin=0.3, fout=0.6) * 0.5
    n = len(bed); t = np.arange(n) / SR
    air = lp_fast(rng.standard_normal(n).astype(np.float32), 700)
    env = np.zeros(n, np.float32)
    for a in (0.3, 2.5):
        k = (t - a) / 1.6
        env += np.where((k > 0) & (k < 1), np.sin(np.pi * np.clip(k, 0, 1) ** 0.6), 0).astype(np.float32)
    roar = hp_fast(bed, 1500) * env * 1.5
    return fade(norm(air) * env * 0.8 + bed + roar, 0.2, 0.6)

def kervan():
    # Göç kervanı: adımlayan atlar, gıcırdayan arabalar, deve çanları.
    steps = seg(459816, 6.9, 12.4, fin=0.3, fout=0.8)
    creak = lp_fast(seg(815606, 2.6, 4.2, fin=0.2, fout=0.4, rate=0.7), 2200) * 0.5
    bell = lambda f: tone([f, f * 2.76, f * 5.4], 1.4, 3.5, [1, 0.5, 0.25])
    bells = [(0.4, bell(620) * 0.35), (1.7, bell(540) * 0.3), (2.9, bell(620) * 0.3),
             (3.6, bell(760) * 0.22), (4.6, bell(540) * 0.28)]
    return reverb(mix((0, steps), (1.2, creak), *bells), 0.8, 0.15)

SFX = {
    "kisneme": (-17, kisneme), "at_nali": (-18, at_nali), "capa": (-17, capa),
    "koruk": (-19, koruk), "kervan": (-21, kervan),
}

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

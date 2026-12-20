"""Önsöz sesleri: hikaye efektleri (MP3) ve ortam döngüleri (OGG).
Kaynaklar Freesound CC0 (kaynaklar.json). Ham kayıtlar <id>.wav, 44.1 kHz mono.
Kullanım: python3 -I onsoz.py HAM_KLASOR SFX_CIKTI AMBIENCE_CIKTI"""
import json, os, re, subprocess, sys, wave
import numpy as np

RAW, SFX_OUT, AMB_OUT = sys.argv[1:4]
SR = 44100

def load(i):
    w = wave.open(os.path.join(RAW, f"{i}.wav"))
    return np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768

def seg(i, a=0.0, b=None, fin=0.005, fout=0.05, gain_db=0.0, rate=1.0):
    x = load(i)[int(a * SR): int(b * SR) if b else None].copy()
    if rate != 1.0:
        n = int(len(x) / rate)
        x = np.interp(np.arange(n) * rate, np.arange(len(x)), x).astype(np.float32)
    x /= max(1e-6, np.abs(x).max())
    nfi, nfo = int(fin * SR), int(fout * SR)
    if nfi: x[:nfi] *= np.linspace(0, 1, nfi)
    if nfo: x[-nfo:] *= np.linspace(1, 0, nfo) ** 2
    return x * 10 ** (gain_db / 20)

def mix(*parts):
    n = max(int(t * SR) + len(s) for t, s in parts)
    y = np.zeros(n, np.float32)
    for t, s in parts:
        k = int(t * SR); y[k:k + len(s)] += s
    return y

def loop(i, a, length=30.0, xf=3.0, gain_db=0.0):
    """Dikişsiz döngü: kuyruğun devamı başa eşit güçle karıştırılır."""
    x = load(i)
    L, X = int(length * SR), int(xf * SR)
    s = x[int(a * SR): int(a * SR) + L + X].copy()
    t = np.linspace(0, np.pi / 2, X)
    y = s[:L].copy()
    y[:X] = s[:X] * np.sin(t) + s[L:L + X] * np.cos(t)
    return y * 10 ** (gain_db / 20)

def heartbeat():
    # Çocuğun kalbi (hızlı, hafif) ve yanında kurdun ağır, eski kalbi.
    beat = seg(410378, 0, 0.36, fout=0.08)
    heavy = seg(410378, 0, 0.36, fout=0.1, rate=0.7)
    parts = [(0.0 + k * 0.62, beat * 0.45) for k in range(5)]
    parts += [(0.35 + k * 1.15, heavy) for k in range(3)]
    return mix(*parts)

SFX = {  # ad: (hedef LUFS, sinyal)
    "kalp_atisi":    (-16, heartbeat),
    "yilan_tislama": (-15, lambda: mix((0, seg(553374, 0.2, 2.8, fin=0.15, fout=0.6)),
                                       (0.3, seg(540162, 0.85, 2.4, fin=0.05, fout=0.5, gain_db=-3)))),
    "kilic_cekme":   (-15, lambda: seg(107589, 0.0, 1.0, fout=0.3)),
    "baykus":        (-20, lambda: seg(465697, 0.15, 4.3, fin=0.05, fout=0.6)),
    "oksuruk":       (-20, lambda: seg(383781, 1.95, 3.9, fin=0.02, fout=0.4)),
}

AMB = {  # ad: (hedef LUFS, sinyal)
    "orman_sabah": (-26, lambda: loop(462137, 1.0, 30)),
    "dere":        (-27, lambda: loop(584270, 5.0, 30)),
    "ocak":        (-25, lambda: loop(680634, 10.0, 30)),
    "gece_orman":  (-28, lambda: loop(851345, 4.0, 28) + loop(534353, 0.5, 28, gain_db=-14)),
    "ruzgar":      (-26, lambda: loop(185070, 8.0, 30)),
    "kazan":       (-27, lambda: loop(370933, 20.0, 30)),
    "atlar":       (-25, lambda: loop(368583, 0.5, 26, xf=2.0)),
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
        # Döngüde limiter kullanılmaz (uzunluğu bozar); efektlerde tepe -1,5 dBTP.
        af = f"highpass=f=35,volume={gain:.2f}dB" + ("" if loop_mode else ",alimiter=limit=0.84:level=false")
        dst = os.path.join(out, f"{name}.{ext}")
        codec = ["-c:a", "libvorbis", "-q:a", "3"] if ext == "ogg" else ["-b:a", "128k"]
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-af", af, *codec, dst], check=True)
        os.remove(tmp)
        print(f"{name:14} {lufs(dst):6.1f} LUFS  {os.path.getsize(dst)//1024} KB")

build(SFX, SFX_OUT, "mp3", False)
build(AMB, AMB_OUT, "ogg", True)

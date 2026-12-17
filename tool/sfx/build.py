"""Ses efektlerini Freesound CC0 kayıtlarından kurar.
Kullanım: python3 -I build.py RAW_DIR OUT_DIR"""
import json, os, subprocess, sys, wave
import numpy as np

RAW, OUT = sys.argv[1], sys.argv[2]
SR = 44100

def load(i):
    w = wave.open(os.path.join(RAW, f"{i}.wav"))
    return np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768

def seg(i, a=0.0, b=None, fin=0.005, fout=0.05, gain_db=0.0, rate=1.0):
    x = load(i)
    x = x[int(a * SR): int(b * SR) if b else None].copy()
    if rate != 1.0:  # perde/hız değişimi (yeniden örnekleme)
        n = int(len(x) / rate)
        x = np.interp(np.arange(n) * rate, np.arange(len(x)), x).astype(np.float32)
    x /= max(1e-6, np.abs(x).max())
    nfi, nfo = int(fin * SR), int(fout * SR)
    if nfi: x[:nfi] *= np.linspace(0, 1, nfi)
    if nfo: x[-nfo:] *= np.linspace(1, 0, nfo) ** 2
    return x * 10 ** (gain_db / 20)

def mix(*parts):  # (başlangıç_sn, sinyal)
    n = max(int(t * SR) + len(s) for t, s in parts)
    y = np.zeros(n, np.float32)
    for t, s in parts:
        k = int(t * SR); y[k:k + len(s)] += s
    return y

SOUNDS = {
    # Arayüz (tepe seviyesi düşük tutulur, sık çalar)
    "tiklama":      (-22, lambda: seg(878238, 0, 0.16, fout=0.04)),
    "uyari":        (-16, lambda: mix((0, seg(419774, 0, 0.8, fout=0.3, rate=0.85)),
                                     (0.19, seg(419774, 0, 0.8, fout=0.35, gain_db=-4)))),
    "parsomen_ac":  (-20, lambda: seg(202107, 0.6, 2.1, fin=0.05, fout=0.35)),
    "sayfa_gecis":  (-22, lambda: seg(701104, 0.2, 1.15, fin=0.02, fout=0.4)),
    "kart_sec":     (-20, lambda: seg(84322, 0.05, 0.85, fout=0.15)),
    # Savaş
    "saldiri_kilic":  (-12, lambda: seg(441666, 0, 0.9, fout=0.3)),
    "saldiri_isirik": (-12, lambda: seg(467701, 0.35, 1.6, fin=0.01, fout=0.4)),
    "darbe":          (-12, lambda: mix((0, seg(266823, 0, 0.6, fout=0.2)),
                                           (0, seg(419774, 0, 0.7, fout=0.3, rate=0.6, gain_db=-3)))),
    "saldiri_sihir":  (-12, lambda: seg(703249, 0, 1.5, fout=0.6)),
    "saldiri_ates":   (-12, lambda: mix((0, seg(442872, 0, 0.87, fout=0.3, gain_db=-3)),
                                        (0.03, seg(244926, 0.05, 1.6, fin=0.05, fout=0.5)))),
    "saldiri_tas":    (-12, lambda: mix((0, seg(522099, 0, 1.0, fout=0.35)),
                                        (0, seg(431019, 0, 0.35, fout=0.15, gain_db=-2)))),
    "saldiri_sopa":   (-12, lambda: mix((0, seg(698583, 1.05, 1.35, fin=0.002, fout=0.12, gain_db=-2)),
                                        (0.005, seg(330997, 0.08, 0.66, fin=0.002, fout=0.2)),
                                        (0, seg(419774, 0, 0.6, fout=0.25, rate=0.55, gain_db=-6)))),
    # Töz: kam davulu + ağız kopuzu (komus) + büyü parıltısı
    "toz": (-12, lambda: mix((0.00, seg(419774, 0, 0.8, fout=0.3, rate=0.75)),
                             (0.04, seg(82545, 0, 1.5, fout=0.6, gain_db=-8)),
                             (0.30, seg(419774, 0, 0.8, fout=0.3, rate=0.9, gain_db=-4)),
                             (0.05, seg(440716, 0.0, 1.7, fin=0.1, fout=0.7, gain_db=-5)),
                             (0.12, seg(351408, 1.25, 3.6, fin=0.03, fout=1.0, gain_db=-1)))),
    # Kahraman sesi örneği: Bozkurt
    "bozkurt_uluma_a": (-15, lambda: seg(472402, 0, 4.51, fin=0.08, fout=1.0)),
    "bozkurt_uluma_b": (-15, lambda: seg(378334, 0.6, 4.8, fin=0.3, fout=1.2)),
    "bozkurt_hirlama": (-13, lambda: seg(676482, 0.6, 2.28, fin=0.2, fout=0.25)),
}

os.makedirs(OUT, exist_ok=True)
for name, (peak_db, fn) in SOUNDS.items():
    y = fn()
    # Hedef: 40 ms'lik en yüksek RMS = peak_db değeri (algılanan yükseklik eşitlenir);
    # tepe -1 dBFS'yi en fazla 4 dB aşabilir, fazlası yumuşak kırpılır.
    hop = int(0.04 * SR)
    rms = max(np.sqrt(np.mean(y[k:k + hop] ** 2)) for k in range(0, len(y) - hop, hop // 2))
    g = 10 ** (peak_db / 20) / rms
    g = min(g, 10 ** (3 / 20) / np.abs(y).max())
    y = y * g
    lim = 10 ** (-1 / 20)
    y = np.where(np.abs(y) > lim * 0.7, np.sign(y) * (lim * 0.7 + lim * 0.3 * np.tanh((np.abs(y) - lim * 0.7) / (lim * 0.3))), y)
    tmp = os.path.join(OUT, name + ".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-af", "highpass=f=35",
                    "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-af", "highpass=f=35",
                    "-b:a", "128k", os.path.join(OUT, name + ".mp3")], check=True)
    os.remove(tmp)
    print(f"{name:16} {len(y)/SR:4.2f} sn")

"""Sayfadaki modelleri (GLB + hareket bilgisi) oyuna paketler.

python3 oyuna.py <glb klasörü> <json klasörü> <çıktı klasörü> [ad ...]

Gölgelendiricinin göremediği iki bilgi köşe rengine işlenir: duran pozdaki yer
(kuruma, rün ve köz desenleri bedenle birlikte kaysın diye) ve ay kalkanının
noktaları. Yol çizelgelerindeki düz aralıklar atılır. Kambar Ata'nın toz
yılkısı için Tulpar'ın kanatsız, yalnız koşan bedeni ayrıca yazılır.
"""

import json
import os
import struct
import sys

import numpy as np

TUR = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
SAY = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
RENKLI = ('kambar', 'alKarisi', 'yalcuk')


def oku(yol):
    b = open(yol, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + n])
    m = struct.unpack('<I', b[20 + n:24 + n])[0]
    return j, b[28 + n:28 + n + m]


def dizi(j, veri, i):
    a = j['accessors'][i]
    v = j['bufferViews'][a['bufferView']]
    t, k = np.dtype(TUR[a['componentType']]), SAY[a['type']]
    adim = v.get('byteStride', t.itemsize * k)
    bas = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    ham = np.frombuffer(veri, np.uint8, count=adim * (a['count'] - 1) + t.itemsize * k, offset=bas)
    ix = np.arange(a['count'])[:, None] * adim + np.arange(t.itemsize * k)[None]
    d = ham[ix].copy().view(t).reshape(a['count'], k)
    if a.get('normalized'):
        d = np.maximum(d / np.iinfo(t).max, -1.0)
    return d


class Yaz:
    """Yalnız kullanılan verileri taşıyan yeni bir GLB."""

    def __init__(self, j, veri):
        self.j, self.veri = j, veri
        self.eski, self.blok, self.boy, self.gorus = {}, [], 0, []

    def _ekle(self, b):
        self.blok.append(b + b'\0' * (-len(b) % 4))
        yer, self.boy = self.boy, self.boy + len(self.blok[-1])
        return yer

    def gorusler(self):
        """Kullanılan her erişicinin görüşünü olduğu gibi taşır."""
        j, kul = self.j, set()
        for m in j['meshes']:
            for p in m['primitives']:
                kul |= {p['indices'], *p['attributes'].values()}
        for s in j.get('skins', []):
            kul.add(s['inverseBindMatrices'])
        for a in j.get('animations', []):
            for s in a['samplers']:
                kul |= {s['input'], s['output']}
        sira = sorted(kul)
        yeni_e = {e: i for i, e in enumerate(sira)}
        gv = {}

        def gor(i):
            if i not in gv:
                v = dict(j['bufferViews'][i])
                bas = v.get('byteOffset', 0)
                v['byteOffset'] = self._ekle(self.veri[bas:bas + v['byteLength']])
                gv[i] = len(self.gorus)
                self.gorus.append(v)
            return gv[i]

        erisim = []
        for e in sira:
            a = dict(j['accessors'][e])
            a['bufferView'] = gor(a['bufferView'])
            erisim.append(a)
        for g in j.get('images', []):
            g['bufferView'] = gor(g['bufferView'])
        for m in j['meshes']:
            for p in m['primitives']:
                p['indices'] = yeni_e[p['indices']]
                p['attributes'] = {k: yeni_e[v] for k, v in p['attributes'].items()}
        for s in j.get('skins', []):
            s['inverseBindMatrices'] = yeni_e[s['inverseBindMatrices']]
        for a in j.get('animations', []):
            for s in a['samplers']:
                s['input'], s['output'] = yeni_e[s['input']], yeni_e[s['output']]
        j['accessors'] = erisim

    def dizi_ekle(self, d, tur, hedef=None, **ek):
        kod = {v: k for k, v in TUR.items()}[d.dtype.type]
        v = {'buffer': 0, 'byteOffset': self._ekle(d.tobytes()), 'byteLength': d.nbytes}
        if hedef:
            v['target'] = hedef
        self.gorus.append(v)
        self.j['accessors'].append({'bufferView': len(self.gorus) - 1, 'componentType': kod, 'count': len(d), 'type': tur, **ek})
        return len(self.j['accessors']) - 1

    def kaydet(self, yol):
        j = self.j
        j['bufferViews'], j['buffers'] = self.gorus, [{'byteLength': self.boy}]
        t = json.dumps(j, separators=(',', ':')).encode()
        t += b' ' * (-len(t) % 4)
        v = b''.join(self.blok)
        with open(yol, 'wb') as f:
            f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(v)))
            f.write(struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(v), b'BIN\0') + v)


def renk(j, veri, bilgi):
    """Her parça için köşe rengi: duran pozdaki yer ve kalkan payı."""
    kemik = [j['nodes'][i].get('name') for i in j['skins'][0]['joints']]
    ters = dizi(j, veri, j['skins'][0]['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
    for m in j['meshes']:
        for p in m['primitives']:
            q, i, w = (dizi(j, veri, p['attributes'][k]) for k in ('POSITION', 'JOINTS_0', 'WEIGHTS_0'))
            k = np.zeros(len(q))
            if 'kalkan' in kemik and 'ay' in bilgi:
                b = kemik.index('kalkan')
                k = (w * (i == b)).sum(1)
                v = np.concatenate([q, np.ones((len(q), 1))], 1)[(i[:, 0] == b) & (w[:, 0] > 0.9)] @ ters[b].T
                r = np.sort(np.hypot(v[:, 0], v[:, 2]))
                bilgi['ay']['r'] = round(float(r[int(len(r) * 0.97)]), 3)
            yield p, np.concatenate([q * 0.5 + 0.5, (k > 0.5)[:, None]], 1)


def isle(ad, glb, js, cikti):
    j, veri = oku(f'{glb}/{ad}.glb')
    bilgi = json.load(open(f'{js}/{ad}.json'))
    y = Yaz(j, veri)
    eklenecek = list(renk(j, veri, bilgi)) if ad.split('_')[0] in RENKLI else []
    y.gorusler()
    for p, r in eklenecek:
        p['attributes']['COLOR_0'] = y.dizi_ekle(np.round(r * 65535).astype(np.uint16), 'VEC4', 34962, normalized=True)
    y.kaydet(f'{cikti}/{ad}.glb')
    iz = bilgi.get('yol', {}).get('iz')
    if iz:
        bilgi['yol']['iz'] = seyrelt(iz)
    json.dump(bilgi, open(f'{cikti}/{ad}.json', 'w'), separators=(',', ':'))


def seyrelt(iz):
    """Doğrunun üstünde kalan ara noktaları atar."""
    c = [iz[0]]
    for n in range(1, len(iz) - 1):
        a, b, s = c[-1], iz[n], iz[n + 1]
        u = (b[0] - a[0]) / (s[0] - a[0])
        if any(abs(a[k] + (s[k] - a[k]) * u - b[k]) > 1e-4 for k in range(1, len(b))):
            c.append(b)
    return c + [iz[-1]]


def yilki(glb, cikti):
    j, veri = oku(f'{glb}/tulpar_2.glb')
    kemik = [j['nodes'][i].get('name') for i in j['skins'][0]['joints']]
    kanat = [i for i, k in enumerate(kemik) if k.startswith('kanat')]
    y = Yaz(j, veri)
    yeni = []
    for m in j['meshes']:
        for p in m['primitives']:
            i, w = (dizi(j, veri, p['attributes'][k]) for k in ('JOINTS_0', 'WEIGHTS_0'))
            pay = (w * np.isin(i, kanat)).sum(1)
            u = dizi(j, veri, p['indices']).reshape(-1, 3)
            q = dizi(j, veri, p['attributes']['POSITION']) * 0.5 + 0.5
            r = np.concatenate([q, np.zeros((len(q), 1))], 1)
            yeni.append((p, r, u[pay[u].sum(1) < 1.2].astype(np.uint32).reshape(-1, 1)))
    j['animations'] = [a for a in j['animations'] if a['name'] == 'kosu']
    y.gorusler()
    for p, r, u in yeni:
        p['attributes']['COLOR_0'] = y.dizi_ekle(np.round(r * 65535).astype(np.uint16), 'VEC4', 34962, normalized=True)
        p['indices'] = y.dizi_ekle(u, 'SCALAR', 34963)
    y.kaydet(f'{cikti}/yilki.glb')


if __name__ == '__main__':
    glb, js, cikti, *adlar = sys.argv[1:]
    os.makedirs(cikti, exist_ok=True)
    for ad in [a for a in adlar if a != 'yilki'] if adlar else sorted(f[:-4] for f in os.listdir(glb) if f.endswith('.glb')):
        isle(ad, glb, js, cikti)
        print(ad, round(os.path.getsize(f'{cikti}/{ad}.glb') / 1e6, 2))
    if not adlar or 'yilki' in adlar:
        yilki(glb, cikti)

"""İşaretlenmiş kahramanları iskeletleyip hareketlendirir, tek GLB yazar.

  python3 uret.py SADE_KLASORU CIKTI_KLASORU bozkurt_1 tepegoz_2 ...

SADE_KLASORU/{ad}.blend: parcali.hazirla çıktısı. Hareketlerin süreleri ve vuruş anları {ad}.json olur.
"""
import json
import os
import sys
import time

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cekirdek as c  # noqa: E402
import dolgu  # noqa: E402
import kahramanlar as kh  # noqa: E402
import kapak  # noqa: E402
import yay  # noqa: E402
import zipkin  # noqa: E402

DUSUS = {"sirt": "olum_sirt", "yuz": "olum_diz", "yan": "olum_yan", "yilan": "olum_yilan", "karin": "olum_karin"}


def govde(m):
    if m.get("tur") == "dortayak":
        from dortayak import Dortayak as G
    elif m.get("tur") == "sentor":
        from sentor import Sentor as G
    elif m.get("tur") == "kus":
        from kus import Kus as G
    else:
        from insan import Insan as G
    return G(m)


def uret(ad, sade, cikti):
    t0 = time.time()
    m = kh.M[ad]
    kahraman = ad.rsplit("_", 1)[0]
    ince = os.path.abspath(f"{sade}/{ad}_ince.blend")
    if os.path.exists(ince):
        bpy.ops.wm.open_mainfile(filepath=ince)
        model = bpy.data.objects["sade"]
    else:
        bpy.ops.wm.open_mainfile(filepath=os.path.abspath(f"{sade}/{ad}.blend"))
        model = bpy.data.objects["sade"]
        if "dondur" in m:
            model.data.transform(Matrix.Rotation(np.radians(m["dondur"]), 4, "Z"))
        if "kaydir" in m:
            model.data.transform(Matrix.Translation(m["kaydir"]))
        c.gizli_yuzleri_sil(model, esik=m.get("gizli", 0.1), iki_yan=m.get("gizli_iki", False))
        bpy.ops.wm.save_as_mainfile(filepath=ince)
    k = govde(m)
    isk = k.isk
    onbellek = f"{sade}/{ad}.npz"
    imza = repr([m.get('surum', 0), m.get('kirinti')] + [m[x] for x in ('kanat_dis', 'levha', 'kutu', 'ada', 'kumas') if x in m] + [(a, np.round(np.r_[b, u], 4).tolist(), r) for a, (b, u, _, r) in isk.eklem.items()])
    bagli = f"{sade}/{ad}_bagli.blend"  # ağırlıklar işaretler değişmedikçe saklanır
    if os.path.exists(onbellek) and os.path.exists(bagli) and str(np.load(onbellek)["imza"]) == imza:
        z = np.load(onbellek)
        adlar, W = [str(x) for x in z["adlar"]], z["W"]
        bpy.ops.wm.open_mainfile(filepath=os.path.abspath(bagli))
        model = bpy.data.objects["sade"]
    else:
        adlar, W = c.agirlik(model, isk, dar=tuple(m.get("sabit", {})), kirinti=m.get("kirinti", 0.006), kanat_dis=m.get("kanat_dis"), levha=m.get("levha"), kutu=m.get("kutu", ()), ada=m.get("ada"), kumas=m.get("kumas", ()))
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(bagli))
        np.savez(onbellek, adlar=adlar, W=W, imza=imza)
    if "serilen" in m:
        adlar, W = c.yere_ser(model, adlar, W, *m["serilen"], m["kumas"])
    if "dolgu" in m:
        W = dolgu.ekle(model, adlar, W, m["dolgu"])
    if "yay" in m:
        adlar, W = yay.ekle(model, isk, adlar, W, m["yay"])
    if "zipkin" in m:
        adlar, W = zipkin.ekle(model, adlar, W, m["zipkin"])
    if "goz" in m:
        adlar, W = kapak.ekle(model, isk, adlar, W, m["goz"])
    if "birak" in m:
        W = c.silahi_ayir(model, adlar, W, m["birak"][0])
    P = c.noktalar(model)
    bilgi = {"sure": {}}
    olum = m.get("dusus", "yilan" if "yilan" in m else "yan" if m.get("tur") in ("dortayak", "kus", "sentor") else "sirt")
    hareket = {
        "bekleme": (k.bekleme, m.get("bekleme", {}).get("sure", 4.0), True),
        "kosu": ((lambda t, sure: m["kosu"](k, t, sure)) if "kosu" in m else k.kosu, m.get("kosu_sure", 0.64), True),
        "darbe": (m["darbe"](k) if "darbe" in m else k.darbe(), m.get("darbe_sure", 1.0), False),
    }
    for h, (f, sure) in m.get("ek", {}).items():  # kahramana özel ek döngüler
        hareket[h] = (lambda t, sure, f=f: f(k, t, sure), sure, True)
    if "yol" in m:  # rakibe gidiş ve dönüş biçimi: git/don süre, yaklas yolun payı, donus "geri" ya da "kac"
        bilgi["yol"] = m["yol"]
    if "kaya" in m:  # yerden kaldırıp fırlattığı kaya; oyun çizer
        bilgi["kaya"] = m["kaya"]
    if "su" in m:  # fırlattığı su; oyun çizer. Uçları kemiğin başından ucuna kaç birim olduğuyla birlikte verilir
        bilgi["su"] = {**m["su"], "kemik": [(a, round(float(np.linalg.norm(isk.uc(a) - isk.bas(a))), 3)) for a in m["su"]["kemik"]]}
    if "yay" in m:  # bırakılan ok; oyun çizer
        bilgi["ok"] = {"kemik": "kiris", "at": m["yay"]["an"]["birak"], "boy": m["yay"]["ok"]}
    if "kor" in m:  # gövdedeki korun parlaklığı: hareket -> [(an, güç)]; oyun çizer
        bilgi["kor"] = m["kor"]
    if "girdap" in m:  # rakibin ayağının altında açılan girdap; oyun çizer
        bilgi["girdap"] = m["girdap"]
    if "deniz" in m:  # kaldırdığı ya da üstünde kaydığı dalga; oyun çizer
        bilgi["deniz"] = m["deniz"]
    if "olcek" in m:  # oyunda bu kadar iri çizilir
        bilgi["olcek"] = m["olcek"]
    if "batak" in m:  # düşerken altında açılıp onu yarısına kadar içine alan karanlık su; oyun çizer
        bilgi["batak"] = m["batak"]
    if "buz" in m:  # sırtındaki buzun parlaklığı: hareket -> [(an, güç)]; oyun çizer
        bilgi["buz"] = m["buz"]
    if "tuy" in m:  # dökülen tüyler: hareket -> anlar; oyun çizer
        bilgi["tuy"] = m["tuy"]
    if "simsek" in m:  # yelesinde çakan şimşek: hareket -> [(baş, son)]; oyun çizer
        bilgi["simsek"] = m["simsek"]
    if "siper" in m:  # darbe hareketi vuruştan bu kadar önce başlar
        bilgi["siper"] = m["siper"]
    s, sure, vurus, atis = kh.SALDIRI.get(ad, kh.SALDIRI.get(kahraman))(k)
    hareket["saldiri"] = (s, sure, False)
    # merminin çıktığı yer: kemiğin ucuna doğru kaç birim
    boy = lambda a: float(np.linalg.norm(isk.uc(a) - isk.bas(a)))  # noqa: E731
    bilgi["vurus"] = vurus
    bilgi["atis"] = [(a, t, round(e[0] if e else boy(a) * (1.0 if a.startswith("kafa") else 0.6), 3)) for a, t, *e in atis]
    s, sure, yer = m["olum"](k) if "olum" in m else getattr(k, DUSUS.get(olum, olum))()
    hareket["olum"] = (s, sure, False)
    if "lokma" in m:  # yuttuğu ışık boğazından iner: kemikler ağızdan göğse (başından kaç birim), hareket -> [(an, yer, güç)]; oyun çizer
        bn = [a for a in isk.sira if a.startswith("boyun")]
        uz = lambda a: round(float(np.linalg.norm(isk.uc(a) - isk.bas(a))), 3)  # noqa: E731
        bilgi["lokma"] = {**m["lokma"], "kemik": [("kafa", uz("kafa") * 0.5), *((a, uz(a)) for a in bn[::-1]), (bn[0], 0), ("gogus", uz("gogus") * 0.7)]}
    if "tutulma" in m:  # saldırırken ortalık kararır: hareket -> [(an, karanlık)]; oyun çizer
        bilgi["tutulma"] = m["tutulma"]
    if "ay" in m:  # kalkanın ay ışığı, fırlatılan ışık hilali, gökten inen ışık sütunu; oyun çizer
        bilgi["ay"] = m["ay"]
    if "duman" in m:  # dumana karışan beden, çektiği nefes, üflediği ateş, yerden çıkan eller; oyun çizer
        bilgi["duman"] = {**m["duman"], "nefes": {**m["duman"]["nefes"], "kap": [(a, round(boy(a) * 0.7, 3)) for a in m["duman"]["nefes"]["kap"]]}}
    if "kap" in m:  # dişleri rakibe geçmişken rakip de silkelenir; oyun oynatır
        bilgi["kap"] = m["kap"]
    for ad_ in ("kement", "yilki", "yesil", "kuru"):  # ucundaki ilmek, yerden kopan toz yılkısı, rünlerin parlaklığı, kuruyup solan beden; oyun çizer
        if ad_ in m:
            bilgi[ad_] = m[ad_]
    if "kement" in m:  # ilmeğin bağlandığı yer, mızrak kemiğinin başından kaç birim
        bilgi["kement"]["yer"] = round(boy("mizrak") * m["kement_yer"], 3)
    if "golge" in m:  # uluyunca fırlayan gölge itler; oyun çizer
        bilgi["golge"] = m["golge"]
    if "tuyok" in m:  # savurup fırlattığı tüyler: [{at, n, kanat, alev}]; oyun çizer
        bilgi["tuyok"] = m["tuyok"]
    for ad_ in ("alev", "kivilcim"):  # ağzından çıkan alev ve duman [{kafa, at, sure, duman, bulus: alevlerin birleştiği yer, yolun payı}]; düşünce göğsünde kalan kıvılcım [yanar, tek kalır]; oyun çizer
        if ad_ in m:
            bilgi[ad_] = m[ad_]
    if "alev" in m:  # gaganın ucu, kemiğin başından kaç birim
        bilgi["alev"] = [{**x, "uc": round(boy(x["kafa"]), 3)} for x in m["alev"]]
    if "yol" in m:  # iz, saldırı kurulurken yazılmış olabilir
        bilgi["yol"] = m["yol"]
    kare = {}
    for h, (kaynak, sure, dongu) in hareket.items():
        if dongu:
            f = lambda t, kaynak=kaynak, sure=sure: kaynak(t, sure)  # noqa: E731
        else:
            f = k.surekli(kaynak, sure)
        if h == "olum" and "batak" in m:  # kuyruğu da suya batar
            isk.taban = None
        kareler = isk.oynat(sure, dongu, f)
        if h == "saldiri" and "yay" in m:
            yay.cek(isk, kareler, m["yay"])
        if "goz" in m and h in m["kapak"]:
            kapak.oynat(isk, kareler, m["kapak"][h])
        if h == "olum":
            if "birak" in m:  # silah elden kayıp yere düşer
                c.birak(isk, kareler, *m["birak"])
            if "batak" not in m:  # suya gömülen kahraman zeminin altına iner
                c.zemine_oturt(isk, P, adlar, W, kareler, round(yer * c.FPS))
            if "birak" in m:
                c.birak(isk, kareler, *m["birak"])
        kare[h] = kareler
        bilgi["sure"][h] = sure
    isk.boylu = any(abs(D["boy"] - 1) > 1e-4 for l in kare.values() for D, _ in l)
    c.gerilenleri_sil(model, isk, P, adlar, W, kare.values(), m.get("gerilme", 0.42 if m.get("tur") == "kus" else 0.14))
    arm = c.blender_iskeleti(isk)
    c.bagla(model, arm, adlar, W)
    bpy.context.scene.render.fps = c.FPS
    for h, kareler in kare.items():
        c.yaz(arm, isk, h, kareler)
    c.disari(model, arm, f"{cikti}/{ad}.glb")
    if "goz_yer" in m:  # gözlerin yeri, kafa kemiğinin kendi ekseninde
        ters = arm.data.bones["kafa"].matrix_local.inverted()
        bilgi["duman"]["goz_yer"] = [[round(x, 4) for x in ters @ c.Vector(p)] for p in m["goz_yer"]]
    json.dump(bilgi, open(f"{cikti}/{ad}.json", "w"))
    print("URETILDI", ad, f"{time.time() - t0:.0f} sn", flush=True)


if __name__ == "__main__":
    sade, cikti, *adlar = sys.argv[1:]
    for ad in adlar:
        uret(ad, sade, cikti)

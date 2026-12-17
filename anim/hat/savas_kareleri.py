"""Savaş alanı kareleri: hazır TRELLIS modellerinden iki yön (45 bizim, 225 rakip) çapraz kareleri üretir.

Yön 45: iki takımı birleştiren çizgi ekranda yatayla ~30° yapar (Murat 17 Ara).

Kullanım: python3 savas_kareleri.py ANIM_KLASORU CIKTI_KLASORU [kahraman ...]
Sonra: python3 paketle.py CIKTI_KLASORU assets/battle
"""
import subprocess, os, sys
from concurrent.futures import ThreadPoolExecutor
A=sys.argv[1]; OUT=sys.argv[2]
H={
 'bozkurt':('dortayak',['bozkurt/yeni/boru','bozkurt/yeni/bozkurt','bozkurt/yeni/kokboru']),
 'tepegoz':('insan',['tepegoz/perioglu','tepegoz/tepegoz','tepegoz/demirdev']),
 'dagHani':('insan',['daghani/dagiyesi','daghani/daghani','daghani/uludaghan']),
 'sahmeran':('insan',['sahmeran/yilankiz','sahmeran/sahmeran','sahmeran/ulusahmeran']),
 'arcura':('insan',['arcura/gencarcura','arcura/arcura','arcura/uluarcura']),
 'bayanay':('insan',['bayanay/gencbayanay','bayanay/bayanayhatun','bayanay/ulubayanay']),
 'merkut':('kanatli',['merkut/akmerkut','merkut/merkut','merkut/gokmerkut']),
 'tulpar':('dortayak',['tulpar/taytulpar','tulpar/tulpar','tulpar/goktulpar']),
 'huma':('kanatli',['huma/akhuma','huma/huma','huma/uluhuma']),
 'abra':('dortayak',['abra/golabrasi','abra/abra','abra/uluabra']),
 'talayHan':('insan',['talayhan/talayoglu','talayhan/talayhan','talayhan/ulutalayhan']),
 'yutpa':('dortayak',['yutpa/gencyutpa','yutpa/yutpa','yutpa/gunyutanyutpa']),
 'semruk':('kanatli',['semruk/semruk']),
 'alKarisi':('insan',['alkarisi/alkarisi']),
 'yelbegen':('insan',['yelbegen/gencyelbegen','yelbegen/yelbegen','yelbegen/yedibasliyelbegen']),
}
OVR={('bayanay',3):'dortayak'}  # Ulu Bayanay Ana at gövdeli
# oto yönün yanlış bulduğu modeller (derece)
BAS={('bozkurt',1):'113'}
EK={('alKarisi',1):['--parlak','1.7']}  # koyu renk
YONLER=(45,225)
only=sys.argv[3:]
jobs=[]
for hid,(tur,ms) in H.items():
  if only and hid not in only: continue
  for t,m in enumerate(ms,1):
    tr=OVR.get((hid,t),tur)
    for yon in YONLER:
      out=f'{OUT}/{hid}_{t}_{yon}'
      if os.path.exists(out+'/meta.json'): continue
      cmd=['python3',os.path.join(os.path.dirname(os.path.abspath(__file__)),'hat.py'),'--glb',f'{A}/{m}.glb' if os.path.exists(f'{A}/{m}.glb') else f'{A}/{m}_trellis2.glb','--tur',tr,'--bas',BAS.get((hid,t),'oto' if tr=='dortayak' else '90'),'--aci','capraz','--yon',str(yon),'--boyut','256','--out',out]+EK.get((hid,t),[])
      jobs.append((out,cmd))
def run(j):
  out,cmd=j
  r=subprocess.run(cmd,capture_output=True,text=True)
  ok=os.path.exists(out+'/meta.json')
  print(('OK ' if ok else 'FAIL ')+out, flush=True)
  if not ok: print(r.stdout[-1500:], r.stderr[-1500:], flush=True)
with ThreadPoolExecutor(int(os.environ.get("ISCI","2"))) as ex: list(ex.map(run,jobs))
print('DONE')

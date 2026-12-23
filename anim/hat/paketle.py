"""Çapraz kareleri oyun paketine çevirir: kahraman/kademe/taraf başına kırpılmış tek WebP sayfası + json.

Kullanım: python3 paketle.py KARE_KLASORU assets/battle
"""
import json, os, sys, glob
from PIL import Image
SRC=sys.argv[1]; DST=sys.argv[2]
os.makedirs(DST,exist_ok=True)
order=['bekleme','kosu','saldiri','darbe','olum']
for d in sorted(glob.glob(SRC+'/*/meta.json')):
    d=os.path.dirname(d); name=os.path.basename(d)
    hid,tier,yon=name.rsplit('_',2)
    side='a' if int(yon)<180 else 'b'  # 45/72 bizim, 225/252 rakip
    out=f'{DST}/{hid}_{tier}_{side}'
    if os.path.exists(out+'.webp') and os.path.getmtime(out+'.webp')>os.path.getmtime(d+'/meta.json'): continue
    m=json.load(open(d+'/meta.json'))
    # parcali.py kareleri (meta'da 'olcek') küçültülmeden paketlenir; 'render' oyundaki boyu sabit tutar
    yeni='olcek' in m; HB=m['boyut'] if yeni else 256
    k=HB/m['boyut']
    m['zemin_noktasi']=[v*k for v in m['zemin_noktasi']]
    for h in m['hareketler'].values():
        if 'agiz_noktasi' in h: h['agiz_noktasi']=[v*k for v in h['agiz_noktasi']]
    frames=[];mot={}
    for mo in order:
        if mo not in m['hareketler']: continue
        h=m['hareketler'][mo]; n=h['kare']
        fs=[Image.open(f'{d}/{mo}/{k:03d}.png').convert('RGBA') for k in range(1,n+1)]
        if fs[0].width!=HB: fs=[f.resize((HB,HB),Image.LANCZOS) for f in fs]
        e={'start':len(frames),'count':n,'loop':h['dongu']}
        if 'vurus_karesi' in h: e['hit']=h['vurus_karesi']-1
        if 'agiz_noktasi' in h: e['mouth']=h['agiz_noktasi']
        mot[mo]=e; frames+=fs
    bb=None
    for f in frames:
        b=f.getchannel('A').point(lambda v:255 if v>8 else 0).getbbox()
        if b: bb=b if bb is None else (min(bb[0],b[0]),min(bb[1],b[1]),max(bb[2],b[2]),max(bb[3],b[3]))
    x0,y0,x1,y1=max(0,bb[0]-2),max(0,bb[1]-2),min(HB,bb[2]+2),min(HB,bb[3]+2)
    fw,fh=x1-x0,y1-y0; cols=8; rows=(len(frames)+cols-1)//cols
    sheet=Image.new('RGBA',(fw*cols,fh*rows),(0,0,0,0))
    for i,f in enumerate(frames): sheet.paste(f.crop((x0,y0,x1,y1)),((i%cols)*fw,(i//cols)*fh))
    sheet.save(out+'.webp',quality=80,method=4)
    for e in mot.values():
        if 'mouth' in e: e['mouth']=[round(e['mouth'][0]-x0,1),round(e['mouth'][1]-y0,1)]
    meta={'fw':fw,'fh':fh,'cols':cols,'fps':m['fps'],'ground':[round(m['zemin_noktasi'][0]-x0,1),round(m['zemin_noktasi'][1]-y0,1)],'motions':mot}
    if yeni: meta['render']=round(m['boyut']*3.8/m['olcek'],1)
    json.dump(meta,open(out+'.json','w'))
    print(name,fw,fh,os.path.getsize(out+'.webp')//1024,'KB')

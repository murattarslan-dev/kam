# TRELLIS v1 (trellis-community/TRELLIS, MIT): HF_TOKEN=... python3 trellis_v1.py  (calisma klasorunde kesik_s.png bekler; ~30 sn, ucretsiz kotaya sigar)
import os, shutil, time
from gradio_client import Client, handle_file
c=Client('trellis-community/TRELLIS', token=os.environ['HF_TOKEN'])
try: c.predict(api_name='/start_session')
except Exception as e: print('ss',str(e)[:150])
p=c.predict(handle_file('kesik_s.png'),api_name='/preprocess_image'); print('pre',p)
shutil.copy(p if isinstance(p,str) else p['path'],'pre_v1.png')
t=time.time()
r=c.predict(handle_file('pre_v1.png'),[],0,7.5,12,3.0,12,'stochastic',0.9,1024,api_name='/generate_and_extract_glb')
print('res',r,time.time()-t)
for x in r:
    s=x if isinstance(x,str) else (x.get('video') if isinstance(x,dict) and 'video' in x else None)
    print(type(x),str(x)[:200])
import json; json.dump([str(x) for x in r],open('res.json','w'))

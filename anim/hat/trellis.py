import os, sys, shutil, time
"""Kullanim: HF_TOKEN=... python3 trellis.py bozkurt_kesik.png  (anonim ZeroGPU kotasi 0, ucretsiz HF hesabi anahtari gerekir)"""
from gradio_client import Client, handle_file
c=Client('microsoft/TRELLIS.2', token=os.environ.get('HF_TOKEN'))
t=time.time()
try: c.predict(api_name='/start_session')
except Exception as e: print('start_session',e)
pre=c.predict(handle_file(sys.argv[1]),api_name='/preprocess_image')
print('pre',pre); shutil.copy(pre if isinstance(pre,str) else pre['path'],'pre.png')
glb=c.predict(handle_file('pre.png'),0,'1024',api_name='/generate_glb',decimation_target=150000,texture_size=2048)
print('glb',glb,time.time()-t); shutil.copy(glb if isinstance(glb,str) else glb['path'],'bozkurt.glb')

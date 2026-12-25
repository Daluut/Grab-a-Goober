"""The spoken lines of the OG short, one wav each. A computer voice: Kokoro (Apache 2.0 licence, free to use in videos), run on this machine.
  in an empty folder: python3 -m venv v; v/bin/pip install kokoro-onnx soundfile; and from github.com/thewh1teagle/kokoro-onnx, release
  model-files-v1.0: kokoro-v1.0.int8.onnx, voices-v1.0.bin. Then there: v/bin/python voice.py am_fenrir 1.12 <repo>/videos/film/og_voice"""
import sys,os,soundfile as sf,numpy as np
from kokoro_onnx import Kokoro
L=["Only the first two hundred and fifty players will ever get this.","An OG title, right next to your name!","On your profile. On the versus screen. Even under your fighter.","You can't buy it. You can't earn it later.","And after player two hundred and fifty? It's gone for good.","Pixel Clash. January first, on Roblox. Be early!"]
v,s,o=sys.argv[1],float(sys.argv[2]),sys.argv[3]; os.makedirs(o,exist_ok=True); k=Kokoro('kokoro-v1.0.int8.onnx','voices-v1.0.bin'); T=0
for i,l in enumerate(L):
    a,sr=k.create(l,voice=v,speed=s,lang='en-us'); w=np.where(np.abs(a)>.01)[0]; a=a[max(0,w[0]-240):w[-1]+1200]; sf.write(f'{o}/{i}.wav',a,sr); T+=len(a)/sr; print(round(len(a)/sr,2),k.tokenizer.phonemize(l,'en-us'))
print(v,'total',round(T,2))

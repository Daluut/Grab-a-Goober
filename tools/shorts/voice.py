"""The spoken lines of the OG short, one wav each. A computer voice: Kokoro (Apache 2.0 licence, free to use in videos), run on this machine.
  in an empty folder: python3 -m venv v; v/bin/pip install kokoro-onnx soundfile; and from github.com/thewh1teagle/kokoro-onnx, release
  model-files-v1.0: kokoro-v1.0.int8.onnx, voices-v1.0.bin. Then there: v/bin/python voice.py am_onyx <repo>/videos/film/og_voice"""
import os,sys,numpy as np,soundfile as sf
from kokoro_onnx import Kokoro
L=[("Look at this name.",1.05),("Two letters.",1.0),("Only two hundred and fifty people will ever have them.",1.28),("You can't buy it.",1.1),("You can't grind it.",1.15),("OG.",.8),
   ("First two hundred and fifty players. That's it!",1.25),("Player two fifty one?",1.1),("Nothing.",.9),("January first. Don't be late.",1.12)]
v,o=sys.argv[1:3]; os.makedirs(o,exist_ok=True); k=Kokoro('kokoro-v1.0.int8.onnx','voices-v1.0.bin')
for i,(l,s) in enumerate(L):
    a,sr=k.create(l,voice=v,speed=s,lang='en-us'); w=np.where(np.abs(a)>.012)[0]; a=a[max(0,w[0]-120):w[-1]+700]; sf.write(f'{o}/{i}.wav',a,sr); print(i,round(len(a)/sr,2),l)

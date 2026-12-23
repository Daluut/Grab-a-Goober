"""draws filmed frames (film.jsonl) for a vertical picture: the world at any zoom, the HUD as its own layer"""
import sys, json, collections, math
import os; R=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..')); sys.path[:0]=[R+'/tests',R+'/tools']
import numpy as np, shots
from PIL import Image
A=shots.asset_map()
def grad(layer,g):
    w,h=layer.size; r=math.radians(g.get('rot',0)); dx,dy=math.cos(r),math.sin(r); ox,oy=g.get('off',[0,0])
    ext=abs(dx)*.5+abs(dy)*.5
    u=(np.arange(w)+.5)/w-.5-ox; v=(np.arange(h)+.5)/h-.5-oy
    i=np.clip(((u[None]*dx+v[:,None]*dy)/(2*ext)+.5)*63+.5,0,63).astype(int)
    T=np.array([shots.seq_at(g['t'],k/63)[0] if g.get('t') else 0 for k in range(64)]); C=np.array([shots.seq_at(g['c'],k/63) if g.get('c') else [255]*3 for k in range(64)],float)
    a=np.asarray(layer).astype(float); a[...,:3]*=C[i]/255; a[...,3]*=1-T[i]
    return Image.fromarray(a.astype('uint8'),'RGBA')
shots.apply_gradient=grad
cache=collections.OrderedDict(); size=0
SKIP={'x','y','clip','z','nr','name','cls'}
def layer(e):
    global size
    k=repr(sorted((a,round(b,1) if isinstance(b,float) else b) for a,b in e.items() if a not in SKIP))
    if k in cache: cache.move_to_end(k); return cache[k]
    im=shots.draw_el(e,A)
    if im is not None and abs(e.get('rot',0))>.01: im=im.rotate(-e['rot'],resample=Image.BICUBIC,expand=True)
    if im is not None and im.getchannel('A').getextrema()[1]==0: im=None
    cache[k]=im; size+=im.width*im.height*4 if im else 0
    while size>400e6: # (bytes: the stage pictures are big)
        o=cache.popitem(last=False)[1]; size-=o.width*o.height*4 if o else 0
    return im
def nothing(e): return e.get('bgT',1)>=1 and 'img' not in e and 'text' not in e and ('stroke' not in e or e.get('strokeT',0)>=1)
def draw(cv,els,z,tx,ty):
    """each element at z times its size, moved by (tx, ty)"""
    W,H=cv.size
    for e in els:
        if nothing(e) or e.get('imgT',0)>=1 and 'text' not in e and e.get('bgT',1)>=1: continue
        x,y,w,h=e['x']*z+tx,e['y']*z+ty,e['w']*z,e['h']*z
        if x>W or y>H or x+w<0 or y+h<0: 
            if abs(e.get('rot',0))<.01: continue
        clip=e.get('clip')
        if clip:
            c=(clip[0]*z+tx,clip[1]*z+ty,(clip[0]+clip[2])*z+tx,(clip[1]+clip[3])*z+ty)
            if c[2]<=0 or c[3]<=0 or c[0]>=W or c[1]>=H: continue
        else: c=(0,0,W,H)
        q=dict(e,w=w,h=h)
        for k in('ts','maxTs','strokeW'):
            if k in q: q[k]=q[k]*z
        im=layer(q)
        if im is None: continue
        X,Y=round(x+w/2-im.width/2),round(y+h/2-im.height/2)
        b=(max(X,round(c[0]),0),max(Y,round(c[1]),0),min(X+im.width,round(c[2]),W),min(Y+im.height,round(c[3]),H))
        if b[2]<=b[0] or b[3]<=b[1]: continue
        cv.alpha_composite(im,(b[0],b[1]),(b[0]-X,b[1]-Y,b[2]-X,b[3]-Y))
def sx(info,x):  # a stage x (studs) -> the filmed 1920 x 1080 picture
    k=1080/(2*info['camz']*math.tan(math.radians(info['fov'])/2)); return 960+(x-info['camx'])*k

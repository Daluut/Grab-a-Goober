"""ODO: strips 22 on came back from a new chat in paler colours (pale green top, orange staff). match(picture) gives them the
colours of strips 1 to 21; the pictures as sent stay untouched in assets/duels/source/user/odo. Used when his strips are packed."""
import numpy as np
from PIL import Image
def match(im):
    a=np.asarray(im.convert('RGB')).astype(float); h,s,v=np.moveaxis(np.asarray(im.convert('RGB').convert('HSV')).astype(float),2,0); h=h*360/255; s/=255; v/=255
    out=a.copy(); fg=~((v>.88)&(s<.12))
    def ramp(mask,xs,cs):
        for c in range(3): out[...,c]=np.where(mask,np.interp(v,xs,[q[c] for q in cs]),out[...,c])
    cloth=fg&(h>=40)&(h<=78)&(s>.1)&(s<.55)&(v>.36)
    leaf=fg&(h>78)&(s>.35)
    skin=fg&(h<36)&(s>.36)&(v>.66)
    dark=fg&~cloth&~leaf&~skin
    ramp(cloth,[.36,.45,.55,.62,.7,.8],[(66,50,30),(86,68,42),(112,92,62),(128,106,74),(142,120,86),(160,138,102)])
    ramp(skin,[.66,.72,.8,.86,.95],[(182,104,58),(200,116,66),(222,134,80),(230,144,86),(238,158,98)])
    # leather, staff, hair, outline: darker and a little richer
    g=a.mean(2,keepdims=True); d=(g+(a-g)*1.12); f=np.interp(v,[0,.15,.3,.5,.66,.9,1],[.55,.62,.74,.86,.95,1,1])[...,None]
    out=np.where(dark[...,None],np.clip(d*f,0,255),out)
    return Image.fromarray(out.clip(0,255).astype('uint8'))

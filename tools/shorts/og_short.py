"""PIXELCLASH_OG_02: the first 250 players get the OG title. The tag is hidden and the world grey until the drop, then it is shown and everything
swings. Spoken (voice.py), everything on the beat. Clips: jobs_3.txt, jobs_6.txt, jobs_8.txt.
  og_short.py --info | --still all|t,t out.png | --sound out.wav | out.mp4 2/6"""
from edits import *
try: import cv2 # (pip install opencv-python-headless: the sway is drawn 20 times faster)
except ImportError: cv2=None
V=F+'og_voice/'; b=BEAT; DROP=17
AT=[0,3,5,11.5,14,17,19,24.5,28,30]  # the beat each spoken line starts on
CAP=[[('LOOK AT',1),('*THIS* NAME',2)],[('*TWO*',1),('LETTERS',2)],[('ONLY',1),('*250*',4),('PEOPLE',1.6),('WILL EVER',1.6),('*HAVE THEM*',2)],[("YOU CAN'T",1.2),('*BUY IT*',1.3)],[("YOU CAN'T",1),('*GRIND IT*',1.5)],[],
    [('FIRST',1),('*250*',3.6),('PLAYERS',2),("*THAT'S IT*",2)],[('PLAYER',1),('*251*?',2.6)],[('*NOTHING*',1)],[('*JANUARY 1*',2.2),("DON'T",.7),('*BE LATE*',1.6)]]
Z5=((20,30),(18,27),(16,24),(14,21),(12,18),(10,15),(8,12))
@functools.lru_cache(None)
def voice(i):
    o=subprocess.run(['ffmpeg','-v','error','-i',f'{V}{i}.wav','-af','highpass=f=70,bass=g=4:f=130,treble=g=3:f=4500,acompressor=threshold=-24dB:ratio=5:attack=3:release=60:makeup=3','-f','f32le','-ac','1','-ar',str(SR),'-'],capture_output=True).stdout
    x=np.frombuffer(o,'<f4').astype(float); x=x/np.abs(x).max(); return np.tanh(x*1.9)/np.tanh(1.9)
def swing(t):
    """the camera's sway: (degrees, sideways, zoom). Slow and small in the grey part, from side to side every two beats after the drop"""
    p=t/b; u=p%1
    if p<DROP: k=np.sin(np.pi*p/4); return 1.3*k,16*k,1.13+.0025*p+.025*math.exp(-((p%2))*4)
    if 24.5<=p<28: return 0,0,1.13+.02*(p-24.5) # it holds its breath
    k=np.sin(np.pi*(p-DROP)/2+.5); k=np.tanh(2.2*k)/np.tanh(2.2); return 3.1*k,34*k,1.17+.085*math.exp(-u*6)
def sway(cv,t):
    a,x,z=swing(t); r=math.radians(a); co,si=math.cos(r)/z,math.sin(r)/z; X,Y=540+x,1100
    m=(co,si,540-co*X-si*Y,-si,co,1100+si*X-co*Y)
    if cv2: cv2.setNumThreads(1); return Image.fromarray(cv2.warpAffine(np.asarray(cv),np.array(m).reshape(2,3),(W,H),flags=cv2.INTER_LINEAR|cv2.WARP_INVERSE_MAP))
    return cv.transform((W,H),Image.AFFINE,m,Image.BILINEAR)
@functools.lru_cache(None)
def strip(x0):
    z=8/3; p=Image.new('RGBA',(round((404-x0)*z),round(50*z)),(13,11,22,255)); draw(p,shot('ogvs',130)['els'],z,-round(x0*z),-round(926*z)); return p
@functools.lru_cache(None)
def plate(kind,k=0):
    """the name on the versus screen, a UI pixel 8 wide: hidden = the tag covered, og = as the game shows it, none = the name of player 251"""
    p=strip(160 if kind=='none' else 62).copy(); w,h=p.size
    if kind=='hidden':
        d=c.ImageDraw.Draw(p); R=random.Random(k); d.rectangle((16,8,276,h-8),fill=(13,11,22))
        for i in range(8):
            for j in range(3): v=R.choice((40,90,150,210)); d.rectangle((30+i*29,26+j*28,30+i*29+28,26+j*28+27),fill=(v,int(v*.8),int(v*.28)))
    if kind=='none': p=p.convert('L').convert('RGBA')
    o=Image.new('RGBA',(w+32,h+32),(*((90,86,100) if kind=='none' else GOLD_),255)); o.paste(c.INK,(8,8,w+24,h+24)); o.paste(p,(16,16)); return o
def put(cv,im,x,y,a,z=1):
    im=im.resize((round(im.width*z),round(im.height*z)),Image.NEAREST) if z!=1 else im; im=im.rotate(a,Image.BICUBIC,expand=True) if abs(a)>.05 else im; cv.paste(im,(round(x-im.width/2),round(y-im.height/2)),im)
class Og(Beat):
    def frame(s,t):
        o,s.over,g,s.tagfrom=s.over,[],s.tagfrom,1e9; cv=super().frame(t); s.over,s.tagfrom=o,g; cv=sway(cv,t)
        p=t/b
        if 24.5<=p<28: cv=Image.blend(cv,Image.new('RGB',(W,H),(6,4,12)),.35)
        for fn in s.over: fn(cv,t)
        im=tagim(); cv.paste(im,(L_-6,232),im); return cv
def build():
    e=Og('shadow','KAGE'); e.col=(150,150,190); e.dropb=DROP; e.caps=[[0,1e9]]
    def to(beat,*cuts):
        n=(beat-e.b())/len(cuts)
        for q in cuts: e.slow(q[0],q[1],q[2],n,px=q[3])
    # grey: they wait, they load up, nobody says what it is
    e.hit('nh16',184,1.5,power=1.6,grey=True); to(3,('nw1',70,84,5)); to(5,('nnq14s',62,80,6)); to(8.25,('nnu16',2,34,6),('nnu10',2,26,6)); to(11.5,('nnu14',2,30,6),('nne10',8,30,6))
    e.hit('nng16',93,2.5,power=.9,grey=True,slow=.25,fast=.7); e.hit('nng14',94,2,power=.9,grey=True,slow=.25,fast=.7); e.slow('nh10x',A0[16]-6,A0[16]+14,1,px=6)
    e.drop_()
    e.hit('nh10x',219,2,power=1.7,title='OG',col=GOLD_)
    for n,f,p in(('nng16',93,1),('nnq9',32,1),('nng14',94,1.2),('nh9',192,1),('nnq10',49,1.3)): e.hit(n,f,1,power=p,title='OG',col=GOLD_)
    e.slow('nnu16',2,20,.5,px=6,colour=True)
    e.style[len(e.S)]=dict(grey=True); e.seg('nnu14',4,16,3.5,px=6); e.hit('nnq14',62,2,power=1.6,grey=True)
    for n,f,q,p in(('nh16',184,1,1.2),('nh14x',139,1,1),('nnq16',42,1,1),('nh14x',223,1,1.4),('nh16',151,.5,1),('nh9',147,.5,1),('nh10x',219,1.5,1.7)): e.hit(n,f,q,power=p,title='OG',col=GOLD_)
    def over(cv,t):
        p=t/b; a,x,_=swing(t); hop=math.exp(-(p%1)*7) if p>=DROP and not 24.5<=p<28 else 0
        kind,y,since=('hidden',1090,0) if p<11.5 else (None,0,0) if p<DROP else ('og',1270,DROP) if p<24.5 else ('none',1090,24.5) if p<30 else ('og',1270,30)
        if kind:
            k=int((p-since)*b*60); z=(1.5,1.22,.94)[k] if k<3 else 1+.05*hop; jx=random.Random(int(t*20)).choice((0,0,0,-9,7)) if kind=='hidden' else 0
            put(cv,plate(kind,int(t*12)%16 if kind=='hidden' else 0),500-x*.5+jx,y,-a*.8,z)
        for i,q in enumerate(CAP):
            n=len(voice(i))/SR/b; tot=sum(w for _,w in q); s0=AT[i]; last=16.35 if i==4 else AT[i+1] if i+1<len(AT) else 99
            for j,(l,w) in enumerate(q):
                s1=s0+n*w/tot if j+1<len(q) else last
                if s0<=p<s1:
                    zz=next((v for v in Z5 if len(l.replace('*',''))*8*v[0]<=850),Z5[-1]); words(cv,t,s0*b,s1*b,[l],640-4*zz[1],RED_ if i in(3,4,7,8) else GOLD_,z=zz,mid=490-round(x*.6))
                s0=s1
    e.over.append(over)
    for i,q in enumerate(CAP):
        n=len(voice(i))/SR; tot=sum(w for _,w in q); s0=AT[i]*b
        for j,(l,w) in enumerate(q):
            if i in(0,1,3,4) or '*' in l: e.ev.append(('slam',s0,.45 if s0<DROP*b else .3))
            s0+=n*w/tot
    e.ev+=[('slam',28*b,1.3),('rise',28*b,1.2),('slam',DROP*b,1.4)]; return e.done()
def sound(e,path):
    """edit.sound, then the voice in front: tune and blows step back while it speaks, and nearly stop for player 251"""
    edit.MUSIC,edit.EFFECTS=.46,1; edit.sound(e,path+'.bed.wav')
    with wave.open(path+'.bed.wav') as f: bed=np.frombuffer(f.readframes(f.getnframes()),'<i2').reshape(-1,2).T/32768
    os.remove(path+'.bed.wav'); n=bed.shape[1]; g=np.ones(n); v=np.zeros(n); s=np.zeros(n,bool)
    for i,a in enumerate(AT):
        x=voice(i); j=int(a*b*SR); k=min(len(x),n-j); v[j:j+k]+=x[:k]; g[max(0,j-500):j+k]=.55 if a<DROP else .8; s[j:j+k]=True
    g[int(DROP*b*SR)-200:int((DROP+.9)*b*SR)]=.8; g[int(24.5*b*SR):int(27.95*b*SR)]=.14
    g[:int((DROP-.05)*b*SR)]*=.75 # quieter before the drop
    w=int(.03*SR); g=np.convolve(np.pad(g,w,'edge'),np.ones(w)/w,'same')[w:-w]; v*=.23/np.sqrt((v[np.abs(v)>.02]**2).mean())
    d=int(.105*SR); far=np.zeros((2,n)); far[0,d:]=v[:-d]; far[1,d*2:]=v[:-2*d]  # a short echo, one side then the other
    x=bed*g+v+far*.16
    def out(k):
        y=np.tanh(x*k)*.89; y[:,-200:]*=np.linspace(1,0,200)
        with wave.open(path,'wb') as f: f.setparams((2,2,SR,0,'NONE','')); f.writeframes((y.T*32767).astype('<i2').tobytes())
        return float(subprocess.run(['ffmpeg','-hide_banner','-i',path,'-af','ebur128','-f','null','-'],capture_output=True,text=True).stderr.rsplit('I:',1)[1].split()[0])
    k=1
    for _ in range(5): k*=10**((-13.5-out(k))/20)
    print('%.1f LUFS, the voice is %.1f dB over the rest while it speaks'%(out(k),20*np.log10(np.sqrt((v[s]**2).mean())/np.sqrt(((bed*g)[:,s]**2).mean()))))
if __name__=='__main__':
    a=sys.argv[1:]; e=build()
    if a[0]=='--info': print('%.2f s, %.1f beats, %d shots, drop at %.1f'%(e.L,e.b(),len(e.S),e.dropb)); print('left over between lines, beats:',[round(AT[i+1]-AT[i]-len(voice(i))/SR/b,2) for i in range(9)])
    elif a[0]=='--sound': sound(e,a[1])
    elif a[0]=='--still':
        ts=[float(x) for x in a[1].split(',')] if a[1]!='all' else [x*b for x in np.arange(.3,e.b(),1)]
        o=Image.new('RGB',(12*152,-(-len(ts)//12)*270))
        for i,t in enumerate(ts): o.paste(e.frame(min(t,e.L-.01)).resize((150,267)),(i%12*152,i//12*270))
        o.save(a[2])
    else: p,q=map(int,a[1].split('/')); edit.render(e,a[0],part=(p,q))

import sys,json,os,subprocess,functools,random,math,wave
R=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..')); F=R+'/videos/film/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from draw import *
import cinematic_trailer as c, chip; from trailer_sound import SR; from chip import BEAT
c.W,c.H,c.TALL=1080,1920,True
W,H=1080,1920; FY=1400; FPS=60
NAMES=[n.lower() for n in c.NAMES]
@functools.lru_cache(None)
def offsets(name):
    o=[0]
    for l in open(F+name+'.jsonl','rb'): o.append(o[-1]+len(l))
    return o
_f={}
@functools.lru_cache(8)
def shot(name,i):
    o=offsets(name); i=max(0,min(i,len(o)-2))
    f=_f.setdefault(name,open(F+name+'.jsonl','rb')); f.seek(o[i]); return json.loads(f.read(o[i+1]-o[i]))
@functools.lru_cache(None)
def info(name):
    p=F+name+'.info'
    if not os.path.exists(p) or os.path.getmtime(p)<os.path.getmtime(F+name+'.jsonl'):
        json.dump([json.loads(l)['info'] for l in open(F+name+'.jsonl')],open(p+str(os.getpid()),'w')); os.replace(p+str(os.getpid()),p)
    return json.load(open(p))
def hits(name):
    """[(frame, damage, who was hit: 'foe' / 'me', attacker's fighter number, move)]"""
    o=[]; q=info(name)
    for i in range(1,len(q)):
        a,b=q[i-1],q[i]
        for s,t in(('foe','me'),('me','foe')):
            if a.get(s) and b.get(s) and b[s]['h']<a[s]['h']-.4 and b.get(t): o.append((i,a[s]['h']-b[s]['h'],s,b[t]['f'],b[t]['mv']))
    return o
@functools.lru_cache(None)
def camera(name,zmax=2.15,lead=0.5):
    q=info(name); out=[]; X=Z=None
    for d in q:
        a,b=d.get('me'),d.get('foe')
        if a and b:
            xa,xb=sx(d,a['x']),sx(d,b['x']); tx=xa*(1-lead)+xb*lead if abs(xa-xb)<620 else xa*.62+xb*.38
            tz=max(1.33,min(zmax,1000/(abs(xa-xb)+250)))
        else: tx,tz=X or 960,Z or 1.4
        if X is None: X,Z=tx,tz
        X+=(tx-X)*.13; Z+=(tz-Z)*.07
        h=540/Z; out.append((max(-316+h,min(2236-h,X)),Z))
    return out
BIG={'Dim','Tint','Flash'}
def game(name,f,hud=True,zmax=2.15,punch=0,jolt=(0,0)):
    d=shot(name,int(f)); nw=int(d['nw']); X,Z=camera(name,zmax)[min(int(f),len(info(name))-1)]; Z*=1+punch
    cv=Image.new('RGBA',(W,H),(10,8,16,255)); tx,ty=540-X*Z+jolt[0],FY-842*Z+jolt[1]
    draw(cv,d['els'][:nw],Z,tx,ty)
    full,pat,eyes,panel,bust,name,ban,hudt,combo=[[] for _ in range(9)]
    for e in d['els'][nw:]:
        g,n=e.get('gui'),e['name']
        if g=='DuelScenes':
            if n in BIG and e['w']>1900: full.append(e)
            elif n=='Px' or n.startswith('Motif'): pat.append(e)
            elif n=='EyesBack' or n.startswith('Line') or n=='BigEyes': eyes.append(e)
            elif n in('Panel','PanelEdge'): panel.append(e)
            elif n=='BigBust': bust.append(e)
            elif n in('NameBand','Box','Who','UltName'): name.append(e)
            elif n=='Banner': ban.append(e)
        elif g=='DuelHud' and hud:
            if n in('Hits','Damage'): combo.append(e)
            elif e['y']<235 and n!='Btn_PAUSE' and not(n=='Px' and 925<e['x']<1000 and 135<e['y']<205): hudt.append(e)
    cut=eyes or panel or bust
    for e in full:
        if e['name']!='Flash': draw(cv,[dict(e,x=0,y=0,w=W,h=H,clip=None)],1,0,0)
    if not cut:
        draw(cv,hudt,.5625,0,300); draw(cv,combo,1.05,-20,250)
    draw(cv,pat,1.78,540-960*1.78,0)
    draw(cv,[dict(e,clip=None) for e in panel],1.78,760-816*1.78,0)
    draw(cv,eyes,.8,540-930*.8,860-512*.8)
    draw(cv,bust,1.22,540-450*1.22,1240-1088*1.22)
    if cut: draw(cv,name,.66,540-960*.66,1330-784*.66)
    draw(cv,ban,.86,540-960*.86,700-450*.86)
    for e in full:
        if e['name']=='Flash': draw(cv,[dict(e,x=0,y=0,w=W,h=H,clip=None,bgT=max(e.get('bgT',1),.45))],1,0,0)
    return cv.convert('RGB')
def shade(cv):
    return Image.composite(cv,Image.new('RGB',(W,H),(8,5,16)),_shade())
@functools.lru_cache(None)
def _shade():
    y=np.arange(H,dtype=float); v=np.ones(H); v=np.where(y<330,.42+.58*np.clip((y-60)/270,0,1),v); v=np.where(y>1610,1-.96*np.clip((y-1610)/210,0,1),v)
    return Image.fromarray((np.repeat(v[:,None],W,1)*255).astype('uint8'))
def head(cv,t,at,s,y=190,size=None,col=c.WHITE,col2=c.GOLD,until=99,share=.92):
    c.slam(cv,t,at,s,540,y,size or c.fit(s,share,12),until,fill=col,fill2=col2)
def endcard(t,a,L,line='JANUARY 1',who=None):
    """a = seconds since it began"""
    cv=c.Cam(672,378,1.62,0,c.shake(t,30*c.kick(a,.03,.4))).back(c.stage('LanternShrine','deep')); fx=c.Fx(); c.weather(fx,'LanternShrine',t,70,1.3); c.rays(fx,540,800,t,c.GOLD,700,30,70,20); fx.lay(cv)
    c.logo_in(cv,a,0,540,620,.94); c.slam(cv,a,.35,line,540,960,c.fit(line,.92),fill=c.WHITE,fill2=c.GOLD); c.slam(cv,a,.7,'ON ROBLOX',540,1150,c.fit('ON ROBLOX',.66),fill=c.GOLD,fill2=(250,120,40))
    return c.flash(cv,1-a/.1 if a<.1 else 0)
MUSIC,EFFECTS,PEAK,FADE=.5,.8,.84,.12; CRF='18'
# ---- sound: an 8-bit tune (chip.song) that dips under every blow, and arcade sounds on top
def sound(e,path):
    n=int(e.L*SR); fx=np.zeros((2,n+SR*2)); duck=np.zeros(n)
    def put(t,x,v,pan=0,end=False,dip=0):
        i=int(t*SR)-(len(x) if end else 0)
        if i<0: x,i=x[-i:],0
        if i>=n or not len(x): return
        fx[0,i:i+len(x)]+=x*v*(1-max(0,pan)); fx[1,i:i+len(x)]+=x*v*(1+min(0,pan))
        if dip:
            m=min(n-i,int(.3*SR)); duck[i:i+m]=np.maximum(duck[i:i+m],dip*np.linspace(1,0,m)**1.5)
    combo=0; last=-9
    for q in sorted(e.ev,key=lambda q:q[1]):
        k,t=q[0],q[1]
        if not 0<=t<e.L: continue
        if k=='hit':
            combo=combo+1 if t-last<.7 else 0; last=t; big=q[2]>=9; put(t,chip.hit(combo,big),.62 if big else .42,random.Random(int(t*99)).uniform(-.25,.25),dip=.6 if big else .35)
        elif k=='swing': put(t,chip.swing(),.09)
        elif k=='slam': put(t,chip.slam(),.62*q[2],dip=.5*q[2])
        elif k=='whoosh': put(t,chip.zap(True,.2),.12,end=True)
        elif k=='ult': put(t,chip.power(),.4,dip=.5)
        elif k=='ko': put(t,chip.ko(),.75,dip=.8)
        elif k=='coin': put(t,chip.coin(),.4,dip=.3)
        elif k=='tick': put(t,chip.blip(q[2]),.4)
        elif k=='rise': put(t,chip.riser(q[2]),.3,end=True)
    m=chip.song(e.tune,int(round(e.L/BEAT))+1,e.drop,e.last)[:,:n]
    m=np.pad(m,((0,0),(0,n-m.shape[1])))
    x=MUSIC*m*(1-duck)+EFFECTS*fx[:,:n]; x=np.stack([chip.cutoff(q,35,'high') for q in x])
    def loud(g):
        y=np.tanh(x*g*1.1)/1.1*PEAK
        w=path+'.wav'
        with wave.open(w,'wb') as f: f.setparams((2,2,SR,0,'NONE','')); f.writeframes((y.T*32767).astype('<i2').tobytes())
        o=subprocess.run(['ffmpeg','-hide_banner','-i',w,'-af','ebur128','-f','null','-'],capture_output=True,text=True).stderr
        os.remove(w); return y,float(o.rsplit('I:',1)[1].split()[0])
    g=1.0
    for _ in range(4): # as loud as YouTube plays things (-14 LUFS), no louder
        y,l=loud(g); g*=10**((-14-l)/20)
    y=loud(g)[0]
    k=int(FADE*SR); y[:,-k:]*=np.linspace(1,0,k)
    with wave.open(path,'wb') as f: f.setparams((2,2,SR,0,'NONE','')); f.writeframes((y.T*32767).astype('<i2').tobytes())
    w=int(.1*SR); at=[int(q[1]*SR) for q in e.ev if q[0] in('hit','slam','ko') and 0<=q[1]<e.L-.1]; p=lambda x,i:np.sqrt((x[:,i:i+w]**2).mean())+1e-9
    print(path,'at the hits the effects are %.1f dB over the music (middle value)'%np.median([20*np.log10(p(EFFECTS*fx[:,:n],i)/p(MUSIC*m*(1-duck),i)) for i in at]))
class Edit:
    """shots one after another: add(name, f0, f1, speed) or card(fn, seconds)"""
    def __init__(s): s.S=[]; s.L=0; s.ev=[]; s.over=[]; s.join=set(); s.drop=4; s.last=0; s.tune='comeback'
    def add(s,name,f0,f1,speed=1,zmax=2.15,hud=True,tag=None):
        n=(f1-f0)/speed/FPS; t0=s.L
        s.S.append((t0,t0+n,'g',(name,f0,speed,zmax,hud,tag))); s.L+=n
        q=info(name); q1=min(f1,len(q)-1)
        T=lambda f:t0+(f-f0)/speed/FPS
        last=-1
        for f,dm,who,by,mv in hits(name):
            if f0<=f<q1: s.ev.append(('hit',T(f),dm,int(by),mv))
        for f in range(max(1,f0),q1):
            a,b=q[f-1],q[f]
            for k in('me','foe'):
                if a.get(k) and b.get(k) and b[k]['mv']!=a[k]['mv'] and b[k]['a'] in('attack','cine') and b[k]['mv']:
                    s.ev.append(('ult' if b[k]['mv'].startswith('Ult') else 'swing',T(f)))
            if a.get('phase')!='ko' and b.get('phase')=='ko': s.ev.append(('ko',T(f)))
        return t0
    def seg(s,name,f0,f1,beats,join=False,**k):
        """frames f0 to f1 over this many beats"""
        if join: s.join.add(len(s.S))
        return s.add(name,f0,f1,(f1-f0)/(beats*BEAT*FPS),**k)
    def on(s,name,hit,pre,beats,speed=1.0,join=False,**k):
        """the blow at frame `hit` lands `pre` beats in"""
        u=BEAT*FPS*speed; f0=int(round(hit-pre*u)); return s.seg(name,f0,f0+int(round(beats*u)),beats,join,**k)
    def b(s): return s.L/BEAT
    def card(s,fn,n,snd=()):
        t0=s.L; s.S.append((t0,t0+n,'c',fn)); s.L+=n; s.ev+=[(k[0],t0+k[1],*k[2:]) for k in snd]; return t0
    def frame(s,t):
        t0,t1,k,v=next((x for x in s.S if t<x[1]),s.S[-1])
        if k=='c': cv=v(t,t-t0)
        else:
            name,f0,sp,zm,hud,tag=v
            p=sum(c.kick(t,e[1],.22)*(1 if e[2]>=9 else .45) for e in s.ev if e[0]=='hit' and t-.3<e[1]<=t)
            cv=game(name,f0+(t-t0)*FPS*sp,hud,zm,.04*min(p,1.3)+.016*c.kick(t%BEAT,0,.2)*(t>=s.drop*BEAT),c.shake(t,13*min(p,1.4)))
            cv=c.split(shade(cv),7*min(p,1.2))
            if t0>0 and t-t0<.07 and next(i for i,x in enumerate(s.S) if x[0]==t0) not in s.join: cv=c.flash(cv,.3*(1-(t-t0)/.07))
        cv=c.bloom(cv,.32)
        for fn in s.over: fn(cv,t)
        return cv
def render(e,out,jobs=1,part=None):
    n=int(round(e.L*FPS)); a,b=(0,n) if part is None else (n*part[0]//part[1],n*(part[0]+1)//part[1])
    p=subprocess.Popen(['ffmpeg','-y','-v','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r','60','-i','-','-c:v','libx264','-threads','1','-preset','veryfast','-crf',CRF,'-pix_fmt','yuv420p',out],stdin=subprocess.PIPE)
    for f in range(a,b): p.stdin.write(e.frame((f+.5)/FPS).tobytes())
    p.stdin.close(); assert p.wait()==0

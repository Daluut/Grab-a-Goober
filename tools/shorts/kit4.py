"""The look of the PIXELCLASH_* Shorts (shorts4.py): words, camera, health and sound by the owner's brief.
No end card. Words in the upper middle, the fight right under them, nothing near the app's own buttons.
A fighter's pixel is always drawn 3, 4, 5 or 6 pixels wide (never in between), a zoom punch is one step up."""
from shorts import *
import edit
edit.CRF='15'; edit.MUSIC,edit.EFFECTS,edit.PEAK,edit.FADE=.26,.95,.97,.008
who.update({i+1:n for i,n in enumerate(c.NAMES)})
c.CAST.update(seiryu=('SILVER SAGE',(190,170,250),(24,20,50),'SunkenTemple'),marlo=('LANTERN RUNNER',(255,150,50),(60,24,10),'LanternShrine'),
    pip=('INKBOUND',(240,190,80),(50,34,12),'OldWood'),vesper=('DUSK DEALER',(214,100,230),(40,12,50),'NeonRooftops'),odo=('FOREST WARDEN',(150,220,90),(20,40,14),'OldWood'),
    brakka=('FUR AND IRON',(255,140,60),(60,24,8),'GreatForge'),aurel=('SUNWING KNIGHT',(255,214,90),(60,40,10),'SunwingKeep'),tesshin=('RED THREAD',(255,90,90),(60,10,16),'LanternShrine'))
A0={1:41,2:71,3:50,4:46,5:46,6:50,7:46,8:51,9:50,11:50,12:46,13:48,15:44,16:51,17:44}      # each ultimate's first blow in nnu/nh
Z0={1:219,2:240,3:229,4:219,5:218,6:222,7:218,8:226,9:228,11:225,12:218,13:220,15:226,16:217,17:217} # and its last
CREAM,GOLD_,RED_=(255,247,228),(255,206,74),(255,84,76)
L_,R_=60,920; MID=(L_+R_)//2; FLOOR4=1400
# ---- words: *between stars* = the one loud word. A letter's pixel is taller than wide, both whole numbers
SIZES=((8,12),(7,11),(6,9),(5,8),(4,7))
@functools.lru_cache(None)
def line(s,loud,sx_,sy_):
    parts=[p for p in s.split('*')]; ims=[]; n=sum(len(p) for p in parts)
    o=Image.new('RGBA',((n*8+6)*sx_,16*sy_),(0,0,0,0)); x=0
    for i,p in enumerate(parts):
        if p:
            k=loud if i%2 else CREAM; im=c.words(p,fill=k,fill2=k,deep=1); im=im.resize((im.width*sx_,im.height*sy_),Image.NEAREST); o.alpha_composite(im,(x*8*sx_,0)) if x*8*sx_+im.width<=o.width else o.paste(im.crop((0,0,o.width-x*8*sx_,im.height)),(x*8*sx_,0))
        x+=len(p)
    return o.crop(o.getbbox())
def size(lines,top=0):
    n=max(len(l.replace('*','')) for l in lines); return next((z for z in SIZES[top:] if n*8*z[0]+12<=R_-L_),SIZES[-1])
def words(cv,t,a,b,lines,y=556,loud=GOLD_,top=0,z=None,mid=MID):
    """lines (two at most) from second a to b: in with a three-frame bounce, then still. y = the top of the first"""
    if not a<=t<b: return
    z=z or size(lines,top); f=int((t-a)*60+.5); w=(z[0]+2,z[1]+3) if f<1 else (z[0]+1,z[1]+1) if f<2 else (z[0]-1,z[1]-1) if f<3 else z
    for i,l in enumerate(lines):
        im=line(l,loud,*w); cy=y+(8*z[1]+16)*i+4*z[1]; x=max(8,min(mid-im.width//2,W-im.width-8)); cv.paste(im,(x,cy-im.height//2),im)
@functools.lru_cache(None)
def tagim():
    im=line('PIXEL CLASH - Roblox',CREAM,3,6); im.putalpha(im.getchannel('A').point(lambda v:int(v*.7))); return im
# ---- the fight
def blows(name):
    """[(frame, damage)] of everyone in the clip"""
    q=info(name); o=[]
    for i in range(1,len(q)):
        a,b=q[i-1],q[i]
        if b.get('all'):
            for k in b['all']:
                if a.get('all') and a['all'].get(k) and b['all'][k]['h']<a['all'][k]['h']-.4: o.append((i,a['all'][k]['h']-b['all'][k]['h']))
        else:
            for k in('me','foe'):
                if a.get(k) and b.get(k) and b[k]['h']<a[k]['h']-.4: o.append((i,a[k]['h']-b[k]['h']))
    return o
def span4(name,f0,f1):
    m=0; q=info(name)
    for d in q[max(0,int(f0)):int(f1)+1]:
        if d.get('me') and d.get('foe'): m=max(m,abs(sx(d,d['me']['x'])-sx(d,d['foe']['x'])))
    return m
@functools.lru_cache(None)
def middle(name):
    out=[]; X=None
    for d in info(name):
        a,b=d.get('me'),d.get('foe'); x=(sx(d,a['x'])+sx(d,b['x']))/2 if a and b else X or 960
        X=x if X is None else X+(x-X)*.13; out.append(X)
    return out
def cut(e,Z,tx,ty,w,h):
    """a layer wider than the picture, cut to what can be seen of it (on whole painting pixels)"""
    if e['w']*Z<=5000 and e['h']*Z<=5000 or abs(e.get('rot',0))>.01: return e
    x0,y0,x1,y1=max(e['x'],-tx/Z),max(e['y'],-ty/Z),min(e['x']+e['w'],(w-tx)/Z),min(e['y']+e['h'],(h-ty)/Z)
    if x1<=x0 or y1<=y0: return None
    if e.get('img') and e['rs'][0]>0 and e['rs'][1]>0:
        ax,ay=e['w']/e['rs'][0],e['h']/e['rs'][1]; a,b=math.floor((x0-e['x'])/ax),math.floor((y0-e['y'])/ay); m,n=min(e['rs'][0],math.ceil((x1-e['x'])/ax)),min(e['rs'][1],math.ceil((y1-e['y'])/ay))
        return dict(e,x=e['x']+a*ax,y=e['y']+b*ay,w=(m-a)*ax,h=(n-b)*ay,ro=[e['ro'][0]+a,e['ro'][1]+b],rs=[m-a,n-b])
    return dict(e,x=x0,y=y0,w=x1-x0,h=y1-y0)
def quiet(els,Z,ty,y0,y1):
    """without the game's damage numbers that would sit behind our words (an fx box with the numbers' dark outline)"""
    out=[]; box=None
    for i,e in enumerate(els):
        if e['name']=='PixelFx':
            box=None; a,b=e['y']*Z+ty,(e['y']+e['h'])*Z+ty
            if a<y1 and b>y0 and any(q['name']=='Frame' and q.get('bg')==[20.0,13.0,28.0] for q in els[i+1:i+4]): box=e; continue
        elif box and e['name']=='Frame' and e['x']>=box['x']-1 and e['x']+e['w']<=box['x']+box['w']+1 and e['y']>=box['y']-1 and e['y']+e['h']<=box['y']+box['h']+1: continue
        elif e['name']!='Frame': box=None
        out.append(e)
    return out
def world(cv,name,f,px,floor=FLOOR4,jolt=(0,0),mid=500,dark=False,band=None):
    d=shot(name,int(f))
    if dark: # GUESS THE FIGHTER: the player's own sprite as a plain shadow
        k=min((e for e in d['els'][:int(d['nw'])] if e.get('img') and 100<e['w']<900 and 100<e['h']<900),key=lambda e:abs(e['x']+e['w']/2-sx(info(name)[int(f)],info(name)[int(f)]['me']['x'])),default=None); d=dict(d,els=[dict(e,imgC=[0,0,0]) if e is k else e for e in d['els']])
    m=middle(name); Z=px/2; X=max(-316+mid/Z,min(2236-(cv.width-mid)/Z,m[min(int(f),len(m)-1)]))
    tx,ty=round(mid-X*Z+jolt[0]),round(floor-842*Z+jolt[1])
    draw(cv,[q for q in (cut(e,Z,tx,ty,cv.width,cv.height) for e in (quiet(d['els'][:int(d['nw'])],Z,ty,*band) if band else d['els'][:int(d['nw'])])) if q],Z,tx,ty); return d
def fight(name,f,px,jolt=(0,0),dark=False,band=None):
    """one frame of the game's own picture for a phone: the world, and the ultimate's close-ups over it"""
    cv=Image.new('RGBA',(W,H),(10,8,16,255)); d=world(cv,name,f,px,jolt=jolt,dark=dark,band=band); full,pat,eyes,panel,bust,ban=[[] for _ in range(6)]
    for e in d['els'][int(d['nw']):]:
        n=e['name']
        if e.get('gui')!='DuelScenes': continue
        if n in BIG and e['w']>1900: full.append(e)
        elif n=='Px' or n.startswith('Motif'): pat.append(e)
        elif n=='EyesBack' or n.startswith('Line') or n=='BigEyes': eyes.append(e)
        elif n in('Panel','PanelEdge'): panel.append(e)
        elif n=='BigBust': bust.append(e)
        elif n=='Banner': ban.append(e)
    ko=(info(name)[min(int(f),len(info(name))-1)] or {}).get('phase')=='ko'
    for e in full:
        if e['name']!='Flash' and not ko: draw(cv,[dict(e,x=0,y=0,w=W,h=H,clip=None)],1,0,0)
    draw(cv,pat,1.78,540-960*1.78,0); draw(cv,[dict(e,clip=None) for e in panel],1.78,760-816*1.78,0)
    if eyes: z=1280/1962.7; draw(cv,eyes,z,540-988*z,1060-512*z)
    if bust: z=round(4*256/bust[0]['w']*8)/8 if False else 4*256/max(1,bust[0]['w']); e=bust[0]; draw(cv,bust,z,500-(e['x']+e['w']/2)*z,1720-(e['y']+e['h'])*z)
    draw(cv,ban,.8,500-960*.8,1000-450*.8)
    for e in full:
        if e['name']=='Flash': draw(cv,[dict(e,x=0,y=0,w=W,h=H,clip=None,bgT=max(e.get('bgT',1),.72))],1,0,0)
    return cv.convert('RGB')
def screen(name,f,z,cx,cy,at=(500,1000),text=True):
    """a menu of the game: the point (cx, cy) of its 1920 x 1080 picture at `at`"""
    cv=Image.new('RGBA',(W,H),(13,11,22,255)); d=shot(name,int(f)); draw(cv,[e for e in d['els'] if text or 'text' not in e],z,round(at[0]-cx*z),round(at[1]-cy*z)); return cv.convert('RGB')
def health4(cv,name,g,cpu=True):
    """both fighters' real health, inside the safe area; the one the computer plays says so"""
    q=info(name); g=max(0,min(int(g),len(q)-1)); d,old=q[g],q[max(0,g-26)]; w=c.ImageDraw.Draw(cv); y=300
    for k,x0 in(('me',L_),('foe',R_-400)):
        if not d.get(k): return
        h=max(0,d[k]['h']); was=max(h,old[k]['h'] if old.get(k) else 0); left=k=='me'
        w.rectangle((x0-6,y-6,x0+406,y+46),fill=c.INK); w.rectangle((x0,y,x0+400,y+40),fill=(44,38,62))
        for v,f in((was,(255,255,255)),(h,(90,220,120) if h>50 else(255,200,60) if h>25 else(255,70,70))):
            n=int(400*v/100)
            if n>0: w.rectangle((x0,y,x0+n,y+40) if left else(x0+400-n,y,x0+400,y+40),fill=f)
        s=who[int(d[k]['f'])]+(' CPU' if cpu and not left else ''); im=line(s,CREAM,3,5); n=line(str(math.ceil(h)),CREAM,5,8) if h>25 else line('*%d*'%math.ceil(h),RED_,5,8)
        cv.paste(im,(x0,y+64) if left else(x0+400-im.width,y+64),im); cv.paste(n,(x0+400-n.width,y+52) if left else(x0,y+52),n)
class Short(Edit):
    """seg / on as in Edit; hold(frames) freezes the last picture; say(lines, a, b) in beats; everything ends on the fight"""
    def __init__(s,tune): super().__init__(); s.tune=tune; s.drop=0; s.last=9999; s.big=0; s.bars=False; s.tagfrom=0; s.marks=[]; s.caps=[]
    def add(s,name,f0,f1,speed=1,px=None,most=5,dark=False,mute=False,**k):
        n=(f1-f0)/speed/FPS; t0=s.L
        if px is None: px=next((p for p in range(most,2,-1) if (span4(name,f0,f1)+190)*p/2<=1010),3)
        s.S.append((t0,t0+n,'g',(name,f0,speed,px,dark))); s.L+=n; q=info(name); T=lambda f:t0+(f-f0)/speed/FPS
        if mute: return t0
        for f,dm in blows(name):
            if f0<=f<f1: s.ev.append(('hit',T(f),dm,0,''))
        for f in range(max(1,int(f0)),int(min(f1,len(q)-1))):
            a,b=q[f-1],q[f]
            for k in('me','foe'):
                if a.get(k) and b.get(k) and b[k]['mv']!=a[k]['mv'] and b[k]['a'] in('attack','cine') and b[k]['mv']: s.ev.append(('ult' if b[k]['mv'].startswith('Ult') else 'swing',T(f)))
            if a.get('phase')!='ko' and b.get('phase')=='ko': s.ev.append(('ko',T(f)))
        return t0
    def seg(s,name,f0,f1,beats,join=False,**k):
        if join: s.join.add(len(s.S))
        return s.add(name,f0,f1,(f1-f0)/(beats*BEAT*FPS),**k)
    def hold(s,frames=4,flash=True):
        """the picture stands still for a few frames, with a white flash and the big hit"""
        t0,t1,k,v=s.S[-1]; name,f0,sp,px,_=v; f=f0+(t1-t0)*FPS*sp-.5; a=s.L; s.S.append((a,a+frames/FPS,'h',(name,f,min(6,px+1) if flash else px,flash))); s.L+=frames/FPS; s.join.add(len(s.S)-1)
        if flash: s.ev.append(('slam',a,1))
    def say(s,lines,a,b,loud=GOLD_,y=556,snd=True,**k):
        lines=[lines] if isinstance(lines,str) else lines; a,b=a*BEAT,b*BEAT; me=[a,b]
        if y==556: # one idea at a time: the next words take the place of these
            for q in s.caps: q[1]=min(q[1],a) if q[0]<a else q[1]
            s.caps.append(me)
        s.over.append(lambda cv,t:words(cv,t,a,me[1],lines,y,loud,**k)); s.marks.append((a,lines))
        if snd and a>0: s.ev.append(('slam',a,.35))
    def frame(s,t):
        i,x=next(((i,x) for i,x in enumerate(s.S) if t<x[1]),(len(s.S)-1,s.S[-1])); t0,t1,k,v=x; band=(300,790) if any(a<=t<b for a,b in s.caps) else None
        if k=='c': cv=v(t,t-t0)
        elif k=='h': name,f,px,fl=v; cv=fight(name,f,px,band=band); cv=c.flash(cv,.75*(1-(t-t0)*FPS/3) if fl and (t-t0)*FPS<3 else 0)
        else:
            name,f0,sp,px,dark=v; e=max([(q[2],q[1]) for q in s.ev if q[0]=='hit' and 0<=t-q[1]<.1] or [(0,0)]); g=t-e[1]
            up=1 if e[0]>=7 and g<.075 and px<6 else 0; cv=fight(name,f0+(t-t0)*FPS*sp,px+up,c.shake(t,14*min(1,e[0]/9)*(1-g/.1)) if e[0] else(0,0),dark,band)
            if e[0]>=9 and g<.034: cv=c.flash(cv,.35)
        cv=shade4(cv)
        if s.bars and k in'gh': health4(cv,v[0],v[1]+((t-t0)*FPS*v[2] if k=='g' else 0))
        for fn in s.over: fn(cv,t)
        if t>=s.tagfrom*BEAT: im=tagim(); cv.paste(im,(L_-6,232),im)
        return cv
    def done(s):
        if not any(q[0] in('hit','slam','ko') and q[1]<.12 for q in s.ev): s.ev.append(('slam',0,1))
        return s
def shade4(cv): return Image.composite(cv,Image.new('RGB',(W,H),(8,5,16)),_shade4())
@functools.lru_cache(None)
def _shade4():
    y=np.arange(H,dtype=float); v=np.interp(y,[0,200,430,560,790,860,1500,1760,1920],[.25,.45,.6,.62,.72,1,1,.35,.2]); return Image.fromarray((np.repeat(v[:,None],W,1)*255).astype('uint8'))

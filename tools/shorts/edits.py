"""The EDIT_* videos (SET=5 in make.sh): one fighter, every blow on the beat. Look: kit4.py; tunes: phonk.py; clips: jobs_3 to jobs_6.txt.
Grey and slow until the drop, then colour: each cut starts on the blow, slows down in it and runs into the next one. The fighter's name
stands behind them, on the stage. No end card: the last picture leads into the first blow.
  edits.py list | NAME out.mp4 2/6 | NAME --sound out.wav | NAME --still t,t,t|all out.png | NAME --info"""
import re
from kit4 import *
import kit4,phonk
import shorts
edit.MUSIC,edit.EFFECTS=.42,.8
for m in(chip,shorts,kit4,edit,sys.modules[__name__]): m.BEAT=60/144
COL={'KODI':(120,210,255),'VOLT':(70,220,250),'GANTO':(250,190,60),'ODO':(140,220,90),'BRAKKA':(255,130,50),'SEIRYU':(190,170,250),'MARLO':(255,160,60),'NYX':(180,110,255),
    'RIME':(130,226,250),'SUMI':(255,60,80),'TINK':(250,160,60),'AUREL':(255,214,90),'PIP':(240,190,80),'GRIMHOLD':(255,120,60),'TESSHIN':(255,80,80),'KAGE':(255,50,70),'VESPER':(220,110,240)}
A0.update({10:44,14:42}); Z0.update({10:219,14:223})
@functools.lru_cache(None)
def big(s,col):
    """a name as wide as the picture, three lines deep: letters 24 or more pixels to a font pixel"""
    f=c.ImageFont.truetype(c.FONT,8); m=Image.new('L',(8*len(s)+2,10),0); d=c.ImageDraw.Draw(m); d.fontmode='1'; d.text((0,1),s,font=f,fill=255); m=m.crop(m.getbbox()); z=min(60,(W-40)//m.width); h=int(z*1.7)
    g=np.zeros((m.height,m.width,4),np.uint8); a=np.asarray(m)>0; k=np.linspace(0,1,m.height)[:,None,None]; g[...,:3]=(np.array(col)*(1-k)+np.array(col)*.55*k+np.array((40,40,40))*(1-k)).clip(0,255); g[...,3]=a*255
    return Image.fromarray(g,'RGBA').resize((m.width*z,m.height*h),Image.NEAREST)
def me_last(q,d):
    """the one who strikes stands in front (in the game the other side is drawn last)"""
    k=[i for i,e in enumerate(q) if e and e.get('img') and e['name']=='Frame' and 180<e['w']<400]
    if len(k)==2:
        x=sx(d['info'],d['info']['me']['x']); a=min(k,key=lambda i:abs(q[i]['x']+q[i]['w']/2-x))
        if a==k[0]: q=q[:a]+q[a+1:k[1]+1]+[q[a]]+q[k[1]+1:]
    return q
def stage(cv,name,f,px,jolt,title,col,x=0):
    """kit4.world with a name between the stage and the fighters"""
    d=shot(name,int(f)); els=d['els'][:int(d['nw'])]; m=middle(name); Z=px/2; X=max(-316+500/Z,min(2236-(W-500)/Z,m[min(int(f),len(m)-1)])); tx,ty=round(500-X*Z+jolt[0]),round(FLOOR4-842*Z+jolt[1])
    k=next((i for i,e in enumerate(els) if e.get('img') and 180<e['w']<400 and 180<e['h']<400),len(els)); q=[cut(e,Z,tx,ty,W,H) for e in quiet(els,Z,ty,300,1240)]
    k=next((i for i,e in enumerate(q) if e and e.get('img') and 180<e['w']<400 and 180<e['h']<400),len(q))
    draw(cv,[e for e in q[:k] if e],Z,tx,ty)
    cv.alpha_composite(Image.new('RGBA',(W,H),(6,4,14,105)))
    im=big(title,col); y=FLOOR4-640-im.height//2; X0=(W-im.width)//2+x; cv.alpha_composite(im,(max(0,X0),y),(max(0,-X0),0))
    draw(cv,[e for e in me_last(q[k:],d) if e],Z,tx,ty)
@functools.lru_cache(None)
def lut(col): # dark -> the fighter's colour -> white
    g=np.arange(256)/255; a=np.array((8,5,16)); k=np.array(col)
    o=np.where(g[:,None]<.6,a+(k*.62-a)*(g[:,None]/.6)**1.15,k*.62+(255-k*.62)*((g[:,None]-.6)/.4)); return [int(v) for ch in o.clip(0,255).T for v in ch]
def tone(cv,col): return cv.convert('L').convert('RGB').point(lut(col))
def smear(cv,k,way):
    """a whip from one cut to the next: the picture dragged sideways"""
    n=int(10*k); 
    if n<1: return cv
    s=cv.resize((W//(4*n),H//4),Image.BOX).resize((W,H),Image.NEAREST); return Image.blend(c.ImageChops.offset(s,int(90*k*way),0),cv,max(0,.55-.5*k))
@functools.lru_cache(None)
def shade5():
    v=np.interp(np.arange(H,dtype=float),[0,200,420,1560,1780,1920],[.3,.55,.95,1,.45,.3]); return Image.fromarray((np.repeat(v[:,None],W,1)*255).astype('uint8'))
class Beat(Short):
    """hit(clip, frame, beats): the cut begins on the blow; slow(clip, from, to, beats): the grey part; grey until s.dropb"""
    def __init__(s,tune,who_): super().__init__(tune); s.who=who_; s.col=COL.get(who_,GOLD_); s.style={}; s.dropb=0; s.big=True
    def slow(s,name,f0,f1,beats,px=6,colour=False): s.style[len(s.S)]=dict(grey=not colour); s.seg(name,f0,f1,beats,px=px)
    def hit(s,name,f,beats=1,px=None,title=None,slow=.3,fast=2.4,grey=False,power=1,back=1,col=None):
        """frames: one before the blow, then slow through it, then faster and faster"""
        n=beats*BEAT*FPS; a=.62; u=np.arange(int(n)+2)/n; sp=np.where(u<2/n,1,np.where(u<a,slow,slow+(fast-slow)*((u-a)/(1-a))**2)); F_=np.concatenate([[0],np.cumsum(sp)])+f-back
        P=[]; now=6 if beats<2.5 else 5
        for g in F_:
            while now>3 and (span4(name,g,g)+150)*now/2>1000: now-=1
            P.append(px or now)
        px=P[0]
        s.style[len(s.S)]=dict(map=F_,px=P,title=title,grey=grey,power=power,col=col or s.col); t0=s.L; s.S.append((t0,t0+n/FPS,'g',(name,f,1,px,False))); s.L+=n/FPS
        s.ev.append(('hit' if power<1.5 else 'slam',t0+.012,9 if power>=1 else 6) if power>=1.5 else ('hit',t0+.012,9 if power>=1 else 6,0,''))
        for g,dm in blows(name): # other blows inside the same cut
            if f<g<F_[int(n)]: s.ev.append(('hit',t0+float(np.searchsorted(F_,g))/FPS,5,0,''))
    def frame(s,t):
        i,x=next(((i,x) for i,x in enumerate(s.S) if t<x[1]),(len(s.S)-1,s.S[-1])); t0,t1,k,v=x; st=s.style.get(i,{}); u=t-t0; left=t1-t
        if k=='c': cv=v(t,u)
        else:
            name,f0,sp,px,_=v; g=st['map'][int(u*FPS)] if 'map' in st else f0+u*FPS*sp; g=min(g,len(info(name))-1); pw=st.get('power',0); j=c.shake(t,26*pw*max(0,1-u/.16)) if 'map' in st else(0,0)
            d=shot(name,int(g)); cine=any(e.get('gui')=='DuelScenes' and e['name'] in('BigEyes','BigBust','EyesBack','Panel') for e in d['els'][int(d['nw']):])
            px=st['px'][int(u*FPS)] if 'map' in st else px; up=1 if 'map' in st and u<.05 and px<5 else 0
            if st.get('title') and not cine: cv=Image.new('RGBA',(W,H),(10,8,16,255)); stage(cv,name,g,px+up,j,st['title'],st['col'],int(-70*u)); cv=cv.convert('RGB')
            else: cv=fight(name,g,px+up,j,band=(300,790) if any(a<=t<b for a,b in s.caps) else None)
        if st.get('grey'): cv=tone(cv,s.col)
        if 'map' in st:
            if u<1/FPS and st['power']>=1: cv=c.ImageChops.invert(tone(cv,s.col)) # one negative frame, then the flash
            elif u<.07: cv=c.flash(cv,(.55 if st['power']>=1 else .25)*(1-u/.07))
            cv=c.split(cv,int(16*st['power']*max(0,1-u/.2)))
        if t>=s.dropb*BEAT and i+1<len(s.S) and i+1 not in s.join and left<.05: cv=smear(cv,1-left/.05,1 if i%2 else -1)
        cv=Image.composite(cv,Image.new('RGB',(W,H),(8,5,16)),shade5())
        for fn in s.over: fn(cv,t)
        if t>=s.tagfrom*BEAT: im=tagim(); cv.paste(im,(L_-6,232),im)
        return cv
    def drop_(s): s.dropb=round(s.b()); s.drop=s.dropb; s.ev+=[('rise',s.L-.5*BEAT,1.5),('slam',s.L,1)]
    def out(s,name,f,beats=3): s.hit(name,f,beats,slow=.22,fast=.5,power=1.6,title=s.who); return s
namez=lambda N:next(z for z in((20,30),(16,24),(12,18)) if len(N)*8*z[0]<=880)
FN={}
def vid(n):
    def f(fn): FN[n]=fn; return fn
    return f
def solo(n,tune,hook,build,story,cuts,mid,cuts2,lastclip,ultclip):
    """hook = two lines; build = [(clip, from, to, beats, px)] with story = [(beat, beats, lines)]; cuts = [(clip, frame, beats, power)]"""
    e=Beat(tune,who[n]); N=who[n]; e.say(hook,0,2.9); e.hit(ultclip,Z0[n],2,power=1.6); e.hit(cuts[3][0],cuts[3][1],1,power=1)
    a=e.b()
    for at,b,l in story: e.say(l,a+at,a+at+b,loud=e.col)
    for q in build: e.slow(*q)
    e.slow(ultclip,A0[n]+16,A0[n]+34,1,colour=True); e.drop_()
    e.say([f'*{N}*'],e.b(),e.b()+2,loud=e.col,snd=False,z=namez(N)); e.style[len(e.S)]={}; e.seg(ultclip,A0[n]+56,A0[n]+84,2)
    for nm,f,b,p in cuts: e.hit(nm,f,b,power=p,title=N)
    e.say(mid,e.b(),e.b()+3.8,loud=e.col)
    e.slow(ultclip,max(0,A0[n]-24),A0[n]+2,2,px=5,colour=True); e.style[len(e.S)]={}; e.seg(ultclip,A0[n]+14,A0[n]+34,1); e.style[len(e.S)]={}; e.seg(ultclip,A0[n]+56,A0[n]+76,1)
    for nm,f,b,p in cuts2: e.hit(nm,f,b,power=p,title=N)
    return e.out(lastclip,Z0[n],4)
@vid('EDIT_SUMI')
def sumi():
    return solo(10,'puppet',['DO NOT TOUCH','HER *DOLL*'],[('nng10',0,11,2,6),('nnq10',4,34,2,5),('nne10',8,34,2,6),('nnu10',2,30,1,6)],
        [(0,3.9,['JUST A GIRL','AND HER *DOLL*']),(4,3,['RIGHT?'])],
        [('nng10',24,1,.7),('nng10',43,1,1),('nng10',58,1,.7),('nng10',93,1,1.2),('nnq10',49,2,1.3),('nne10',37,2,1.2),('nng10',179,1,.7),('nng10',192,1,.7),('nt10',58,2,1.2)],
        ['NOW *ODETTE*','WAKES UP'],[('nh10x',141,1.5,1),('nh10x',165,1.5,1)],'nh10x','nnu10')
@vid('EDIT_GRIMHOLD')
def grim():
    return solo(14,'gate',['20 YEARS OF','*ANGER*'],[('nnq14s',62,90,2,6),('nng14',0,12,2,6),('nt14',22,60,2,5),('nnu14',2,30,1,6)],
        [(0,3.9,['HE BROKE','*ONE* GATE']),(4,3,['HE NEVER','FORGOT IT'])],
        [('nng14',25,1,.7),('nng14',44,1,1),('nng14',59,1,.7),('nng14',94,1,1.2),('nne14',36,1.5,1),('nne14',52,1.5,1.2),('nng14',184,1,.7),('nng14',171,1,.7),('nt14',65,3,1.2)],
        ['SO HE BREAKS','IT *AGAIN*'],[('nh14x',139,1.5,1),('nh14x',163,1.5,1)],'nh14x','nnu14')
@vid('EDIT_KAGE')
def kage():
    return solo(16,'shadow',['YOU WILL NOT','*SEE* HIM'],[('nng16',0,11,2,6),('nw1',70,95,2,5),('nne16',2,27,2,6),('nnu16',2,34,1,6)],
        [(0,3.9,['NO NAME','NO *FACE*']),(4,3,['ONLY *THIS*'])],
        [('nng16',24,1,.7),('nng16',43,1,1),('nng16',58,1,.7),('nng16',93,1,1.2),('nnq16',42,2,1.2),('nne16',28,1,1),('nne16',39,1,1.2),('nk4',308,2,1.2),('nk4',388,1,1),('nk4',531,1,1)],
        ['BLINK AND','IT IS *OVER*'],[('nh16',151,1.5,1),('nh16',184,1.5,1)],'nh16','nnu16')
@vid('EDIT_RIME')
def rime():
    return solo(9,'frost',['COLDEST ONE','IN THE *ROOM*'],[('nng9',0,11,2,6),('nnq9',2,30,2,6),('nne9',4,32,2,6),('nnu9',2,34,1,6)],
        [(0,3.9,['SAYS','*NOTHING*']),(4,3,['LETS THE','*SWORD* TALK'])],
        [('nng9',24,1,.7),('nng9',43,1,1),('nng9',58,1,.7),('nng9',93,1,1.2),('nnq9',32,2,1.2),('nne9',34,2,1.2),('nk2',88,1,1),('nk2',53,1,1),('nk2',347,2,1.2)],
        ['AND THEN','IT *SNOWS*'],[('nh9',147,1.5,1),('nh9',192,1.5,1)],'nh9','nnu9')
@vid('EDIT_ALL_17')
def everyone():
    e=Beat('roster','PICK ONE'); e.say(['17 FIGHTERS','*1* DROP'],0,2.9); e.hit('nh10x',219,2,power=1.6); e.hit('nh14x',223,1,power=1)
    a=e.b(); e.say(['EVERY EYE','ON *YOU*'],a,a+3.9); e.say(['WAIT *FOR IT*'],a+4,a+7.6)
    O=[1,2,3,4,5,6,7,8,9,11,12,13,15,16,17,10]
    for n in O: e.style[len(e.S)]={}; e.seg(f'nnu{n}',A0[n]+18,A0[n]+26,.5)
    e.drop_()
    for i,n in enumerate([14,8,2,1,13,4,7,3,17,6,11,9,15,12,5,16,10]):
        N=who[n]; p='nnu' if n in(10,14) else 'nh'; a=e.b(); e.style[len(e.S)]={}; e.seg(f'nnu{n}',A0[n]+58,A0[n]+70,.5); e.say([f'*{N}*'],a,a+.5,loud=COL[N],snd=False,z=namez(N)); e.hit(f'{p}{n}',Z0[n],1.5 if n!=10 else 3.5,power=1.2 if n!=10 else 1.6,title=N if n!=10 else None,col=COL[N],**({} if n!=10 else dict(slow=.22,fast=.5)))
    e.say(['WHICH ONE','IS *YOURS*?'],e.b()-3.3,e.b()); return e
if __name__=='__main__':
    a=sys.argv[1:]
    if a[0]=='list': print(' '.join(FN)); sys.exit()
    e=FN[a[0]]().done()
    if a[1]=='--info': print(f'{a[0]:16s} {e.L:5.1f} s {e.b():.1f} beats, drop at {e.drop*BEAT:.1f} s, {len(e.S)} shots')
    elif a[1]=='--sound': edit.MUSIC=.5 if a[0]=='EDIT_ALL_17' else .3; edit.sound(e,a[2])  # (the blows louder than the tune)
    elif a[1]=='--still':
        ts=[float(x) for x in a[2].split(',')] if a[2]!='all' else [(q[0]+min(.09,(q[1]-q[0])/2)) for q in e.S]
        o=Image.new('RGB',(10*204,-(-len(ts)//10)*360))
        for i,t in enumerate(ts): o.paste(e.frame(t).resize((200,356)),(i%10*204,i//10*360))
        o.save(a[3])
    else: p,q=map(int,a[2].split('/')); edit.render(e,a[1],part=(p,q))

"""The PIXELCLASH_* Shorts (SET=4 in make.sh). Look and rules: kit4.py. Clips: jobs_3, jobs_4 and jobs_5.txt.
  shorts4.py list            the names
  shorts4.py NAME out.mp4 2/6     one part of a video;  NAME --sound out.wav;  NAME --still t,t,t out.png (seconds)"""
import re
from kit4 import *
FN={}
def vid(name,*a):
    def f(fn): FN[name]=(fn,a); return fn
    return f
MOVES={}
for m in re.finditer(r'\n\t([A-Z]+) = \{(.*?)(?=\n\t[A-Z]+ = \{|\Z)',open('duels/shared/Abilities.lua').read(),re.S):
    q=[re.search(r'\n\t\t%s = \{\s*Name = "([^"]+)"'%k,m[2]) for k in'QE']
    if all(q): MOVES[m[1]]=(q[0][1],q[1][1])
def tempo(b):
    """how long a beat is, everywhere"""
    import chip,shorts,kit4
    for m in(chip,shorts,kit4,edit,sys.modules[__name__]): m.BEAT=b
ULT=dict(re.findall(r'\{ Name = "([A-Z]+)", Title.*?Ult = "([^"]+)"',open('duels/shared/DuelConfig.lua').read(),re.S))
DMG={5:40,12:38,17:36,16:36,11:33,4:33,7:33,1:33,15:32,13:32,8:31,2:30,3:30,6:27,9:25} # full damage of each ultimate, measured in the nh films
def cap(e,lines,n,back=0,**k): a=e.b()-back; e.say(lines,a,a+n,**k)
def boom(e,n,b=2.0,pre=.5,p='nh',**k): e.on(p+str(n),Z0[n],pre,b,**k)           # the last blow of an ultimate
def eyes(e,n,b=1.0,p='nnu'): e.seg(f'{p}{n}',A0[n]+16,A0[n]+16+int(18*b),b)
def face(e,n,b=1.0,p='nnu'): e.seg(f'{p}{n}',A0[n]+54,A0[n]+54+int(22*b),b)
def run(e,name,cuts,**k):
    """(from, to, beats) one after another out of one fight, each a step closer or further than the last"""
    for i,(a,b,n) in enumerate(cuts): e.seg(name,a,b,n,**k)
def end(e,frames=48): # the last blow: it stands still for a moment, then plays on in slow motion
    n=e.S[-1][3]; e.hold(4); f=int(e.S[-1][3][1])+1; e.join.add(len(e.S)); e.add(n[0],f,f+int(frames*.45),.45,px=n[3],mute=True)

# ---- 1 EVERY ULTIMATE
@vid('EVERY_ULTIMATE_01')
def every1():
    e=Short('ultimate'); cap(e,['15 ULTIMATES','*20* SECONDS'],2.4); boom(e,12,2.5)
    order=[9,6,2,8,13,15,3,1,7,4,11,17,16,12,5]
    for i,n in enumerate(order):
        cap(e,[f'{i+1} *{who[n]}*'],3); eyes(e,n,.7); face(e,n,.8); boom(e,n,1.5 if n!=5 else 2.2,.6)
        if i==6: e.over.append((lambda a,b:lambda cv,t:words(cv,t,a,b,['LAST ONE HITS *HARDEST*'],340,RED_,z=(5,8)))(e.L-1.2,e.L+1.2))
    end(e,30); return e
@vid('EVERY_ULTIMATE_02')
def every2():
    e=Short('hardest'); cap(e,['TOP 10 ULTIMATES','BY *DAMAGE*'],2.9); boom(e,5,1.5); boom(e,17,1.5)
    order=sorted(DMG,key=lambda n:DMG[n])[-10:]
    for i,n in enumerate(order):
        r=10-i; cap(e,[f'{r} *{who[n]}*',f'{DMG[n]} DAMAGE'],3.2 if r>1 else 4.6)
        if r in(5,1): eyes(e,n,1.1)
        else: face(e,n,1.1)
        e.on(f'nh{n}',Z0[n],1.4 if r>1 else 1.8,2.1 if r>1 else 3.0)
    end(e); return e
# ---- 2 FIGHTER SPOTLIGHT
def spotlight(n,line,tune):
    e=Short(tune); N=who[n]; q,x=MOVES[N]
    cap(e,['WOULD YOU MAIN',f'*{N}*?'],2.9); boom(e,n,3,.4,p='nnu')
    cap(e,line,3.8); e.seg(f'nng{n}',30,62,1.6); e.seg(f'nng{n}',62,112,2.2,join=True)
    for k,nm,f in(('q',q,34),('e',x,34)):
        b=blows(f'nn{k}{n}'); f=b[0][0] if b else f; cap(e,[f'{k.upper()}:',f'*{nm}*'],3.8); e.seg(f'nn{k}{n}',max(0,f-18),f+4,1.4); e.hold(3); e.seg(f'nn{k}{n}',f+4,f+58,2.4,join=True)
    cap(e,['BUT PRESS *R*...'],2); e.seg(f'nnu{n}',max(0,A0[n]-26),A0[n]+10,1.6); eyes(e,n,1.4)
    cap(e,[ULT[N]],2.6,loud=RED_); face(e,n,1.4); a=A0[n]+84; z=Z0[n]
    e.seg(f'nnu{n}',a,a+34,1.4); e.seg(f'nnu{n}',a+34,z-12,2.2,join=True)
    cap(e,['MAIN','OR *SKIP*?'],3.6); e.seg(f'nnu{n}',z-12,z+2,1.1,join=True); end(e,40); return e
vid('FIGHTER_SPOTLIGHT_01',16,['TWO BLADES','NO MERCY'],'untouched')(spotlight)
vid('FIGHTER_SPOTLIGHT_02',5,['ONE BIG','*CLEAVER*'],'maining')(spotlight)
vid('FIGHTER_SPOTLIGHT_03',12,['HE FIGHTS','WITH *WINGS*'],'tomorrow')(spotlight)
# ---- 3 COMEBACK
def comeback1(hook,first):
    """a real fight: BRAKKA (the computer) is left with 1 health against 100, and does not lose it again"""
    e=Short('twohp'); e.bars=True; C='nk6'
    cap(e,hook,2.6)
    if first=='low': e.on(C,571,.4,2); e.on(C,614,.6,1.6)
    if first=='end': e.on(C,953,.3,2.2); e.on(C,571,.5,1.4)
    if first=='hit': e.on(C,746,.3,1.6); e.on(C,571,.5,2)
    cap(e,['ONE TOUCH AND','BRAKKA *LOSES*'],2.6); e.seg(C,583,626,1.6); e.seg(C,626,662,1.4,join=True)
    e.seg(C,662,690,1); cap(e,['NOBODY','TOUCHES *HIM*'],2.4); e.seg(C,690,722,1.4); e.seg(C,722,740,.8,join=True)
    cap(e,['BUT THEN...'],2); e.seg(C,740,752,.8); e.hold(4); e.seg(C,752,790,1.7,join=True)
    cap(e,['STILL *1 HP*'],2.4); e.seg(C,815,842,1.3); e.seg(C,842,872,1.2,join=True)
    e.seg(C,872,906,1.2); e.seg(C,906,940,1.2)
    cap(e,['BOTH ON *1 HP*'],3.4,loud=RED_); e.seg(C,940,954,.9,join=True); e.hold(4); e.seg(C,954,990,2.4,join=True)
    cap(e,['NEXT HIT *WINS*'],2.1); e.seg(C,990,1011,2,join=True); end(e,48); return e
vid('COMEBACK_01',['100 HP VS','*1 HP*'],'low')(comeback1)
vid('COMEBACK_01_HOOK_B',['WAIT FOR THE','*LAST HIT*'],'end')(comeback1)
vid('COMEBACK_01_HOOK_C',['HE SHOULD HAVE','*LOST* THIS'],'hit')(comeback1)
@vid('COMEBACK_02')
def comeback2():
    e=Short('comeback'); e.bars=True; C='nk7'
    cap(e,['THE COMEBACK','AT *3 HP*'],2.8); e.on(C,803,.4,1.4); e.on(C,480,.5,1.2); e.on(C,500,.4,.9); e.on(C,515,.3,1); e.on(C,663,.6,1.6)
    cap(e,['VESPER 100','AUREL *3*'],2.4); e.seg(C,664,696,1.6); e.seg(C,696,724,1.3,join=True)
    cap(e,['WAIT...'],2.3); e.seg(C,724,746,1); e.seg(C,746,770,1.2,join=True)
    e.seg(C,770,784,.6,join=True); cap(e,['HE IS NOT','*STOPPING*'],2.5); e.seg(C,784,805,1.2); e.hold(4); e.seg(C,805,836,1.5,join=True)
    e.seg(C,836,850,.7,join=True); cap(e,['23 VS *3*'],2.4,loud=RED_); e.seg(C,850,872,1.1); e.seg(C,872,902,1.3,join=True); cap(e,['HE NEEDS','*3 MORE HITS*'],2.6); e.seg(C,902,913,.8); e.hold(4); e.seg(C,913,928,.9,join=True)
    cap(e,['ONE MORE'],1.8); e.seg(C,928,947,2,join=True); end(e,80); return e
# ---- 4 ONE AGAINST ONE, TWO AGAINST TWO
def halves(a,fa,b,fb,n):
    def f(t,x):
        cv=Image.new('RGB',(W,H),(10,8,16))
        for nm,f0,y0,h in((a,fa,0,1000),(b,fb,1012,H-1012)):
            s=Image.new('RGBA',(W,h),(10,8,16,255)); world(s,nm,f0+x*FPS,3,floor=905 if y0==0 else 500); cv.paste(s.convert('RGB'),(0,y0))
        c.ImageDraw.Draw(cv).rectangle((0,1000,W,1012),fill=GOLD_); return cv
    return f
@vid('1V1_VS_2V2_01')
def two1():
    e=Short('arenas'); T=[('nw9',88,'np2',470),('nw9',212,'np2',566),('nk8',176,'np2',636),('nk1',716,'np1',800),('nk3',328,'np1',1160),('nk4',300,'np1',1330),('nk5',1100,'np2',130),('nk8',878,'np1',846)]
    e.say(['1V1 OR *2V2*?'],0,4.5,y=330,z=(8,12))
    for i,(a,fa,b,fb) in enumerate(T):
        n=[2.5,3,3,3,3,3,3,3.5][i]; t0=e.L; e.card(halves(a,fa,b,fb,n),n*BEAT)
        for nm,f0 in((a,fa),(b,fb)):
            for f,d in blows(nm):
                if f0<=f<f0+n*BEAT*FPS: e.ev.append(('hit',t0+(f-f0)/FPS,d,0,''))
    L=e.b()
    e.over.append(lambda cv,t:(words(cv,t+9,0,99,['1V1'],800,z=(5,8),mid=130),words(cv,t+9,0,99,['2V2'],1330,z=(5,8),mid=130)) if t>=2.5*BEAT else None)
    e.say(['ONE RIVAL','OR *TOTAL CHAOS*'],5.5,9,y=300,z=(6,9)); e.say(['PICK A SIDE'],10,13.5,y=330,loud=RED_); e.say(['WHICH IS','*HARDER*?'],15,24,y=300,z=(6,9)); return e
@vid('1V1_VS_2V2_02')
def two2():
    e=Short('tease'); C='np1'
    cap(e,['4 FIGHTERS','*1 SCREEN*'],2.8); e.seg(C,804,834,1.3,px=4); e.seg(C,834,890,2.2,px=3)
    cap(e,['YOUR TEAM','VS *THEIRS*'],3); e.seg(C,16,66,2,px=3); e.seg(C,100,132,1.3,px=4)
    cap(e,['YOU ARE *DOWN*'],2.6,loud=RED_); e.seg(C,140,168,1.4,px=4); e.hold(4); e.seg(C,206,240,1.4,px=3)
    cap(e,['BUT THERE IS','A *ROUND 2*'],3); e.seg(C,976,1030,2,px=4); e.seg(C,1088,1114,1.1,px=4)
    cap(e,['EVERYONE','AT *ONCE*'],3); e.seg(C,1158,1186,1.2,px=4); e.seg(C,1262,1310,1.8,px=4)
    e.seg('np2',470,506,1.5,px=3); cap(e,['ONE LIFE LEFT'],3); e.seg('np2',564,612,2,px=3); e.seg('np2',616,650,1.4,px=4)
    cap(e,['WHO IS YOUR','*TEAMMATE*?'],3.6); e.seg(C,1328,1381,2.2,px=4,join=True); end(e,40); return e
# ---- 5 RANKED
TIERS=['PAPER','WOOD','BRONZE','SILVER','GOLD','JADE','LANTERN','LANTERN MASTER']; TC=[(226,216,190),(200,140,84),(226,150,90),(206,214,230),(246,196,72),(84,210,140),(255,120,70),(255,86,120)]
def emblem(e,i,f0,f1,b):
    """the game's own promotion screen: tier i-1 breaks up and becomes tier i"""
    t0=e.L; o=(i-1)*130; sp=(f1-f0)/(b*BEAT*FPS); e.card(lambda t,x:screen('nrk',o+f0+x*FPS*sp,2,960,456,(500,1100),text=False),b*BEAT)
    if f0<=57<f1: e.ev+=[('slam',t0+(57-f0)/sp/FPS,1),('coin',t0+(60-f0)/sp/FPS)]
    if f0<=27<f1: e.ev.append(('hit',t0+(27-f0)/sp/FPS,6,0,''))
def two(s): return [s]
@vid('RANKED_CLIMB_01')
def rank1():
    e=Short('tomorrow'); cap(e,['PAPER TO','*LANTERN MASTER*'],3.2); emblem(e,7,55,100,1.7); e.on('nk6',1010,.5,1.5)
    KO=[('nk2',492),('nk4',581),('nk8',959),('nw1',639),('nk5',1286),('nk1',1067),('nk7',946)]
    for i,(n,f) in enumerate(KO):
        i+=1; e.on(n,f,.7,1.4 if i<7 else 2)
        if i==4: cap(e,['HALFWAY...'],1,back=1)
        e.say(['*'+q+'*' for q in two(TIERS[i])],e.b()+1.1,e.b()+(2.4 if i<7 else 4),loud=TC[i]); emblem(e,i,24,84 if i<7 else 122,2.4 if i<7 else 4)
    return e
@vid('RANKED_CLIMB_02')
def rank2():
    e=Short('quiz'); cap(e,['WHICH RANK','ARE *YOU*?'],2.9); e.on('nk1',1067,.4,1.5); emblem(e,7,55,95,1.5)
    J=['WHAT IS BLOCK?','MASHES J','KNOWS ONE COMBO','BLOCKS LOW NOW','PUNISHES YOU','READS YOUR DASH','NEVER PANICS','DOES NOT MISS']
    t0=e.L; e.card(lambda t,x:screen('nrk',12+x*20,2,960,456,(500,1100),text=False),2.5*BEAT,[('slam',0,.7)]); e.say(['*PAPER*'],e.b()-2.5,e.b(),loud=TC[0],snd=False); jokes=[(e.b()-2.5,e.b(),J[0])]
    for i in range(1,8):
        a=e.b(); emblem(e,i,48,100 if i<7 else 125,2.5 if i<7 else 4); e.say(['*'+q+'*' for q in two(TIERS[i])],a+.35,e.b(),loud=TC[i],snd=False); jokes.append((a+.35,e.b(),J[i]))
    for a,b,s in jokes: e.say([s],a,b,y=662,z=(5,8),snd=False)
    return e
# ---- 6 DON'T DO THIS
@vid('DONT_DO_THIS_01')
def dont1():
    e=Short('hardest'); e.bars=True; cap(e,['HE PRESSED *R* AT','THE WORST TIME'],3.2); e.on('nr1',191,.4,1.6); e.seg('nr1',14,62,1.7)
    cap(e,['9 HP TO GO...'],2); e.seg('nr1',62,110,1.6)
    cap(e,['IT *MISSED*'],3.2,loud=RED_); e.seg('nr1',120,168,1.6); e.seg('nr1',168,192,1.3,join=True); e.hold(4)
    e.seg('nr1',192,230,1.4); cap(e,['OK. TRY AGAIN'],2.6); e.seg('nr2',12,62,1.7); e.seg('nr2',86,128,1.4)
    cap(e,['TOO *FAR* AWAY'],3); e.seg('nr2',148,178,1.4); e.seg('nr2',178,199,1.3,join=True); e.hold(4)
    e.seg('nr2',199,236,1.4); cap(e,['THIRD TIME','LUCKY?'],2.6); e.seg('nr3',12,62,1.7); e.seg('nr3',80,122,1.3)
    cap(e,['*NO.*'],4,loud=RED_); e.seg('nr3',150,172,1.2); e.seg('nr3',172,185,1.3,join=True); e.hold(4); e.seg('nr3',185,225,1.6,join=True); return e
@vid('DONT_DO_THIS_02')
def dont2():
    e=Short('predict'); e.bars=True; cap(e,['NEVER *EMOTE*','MID-FIGHT'],3); e.on('nm1',151,.4,1.5); e.seg('nm1',8,46,1.8)
    cap(e,['MARLO SAYS *GG*'],2.2); e.seg('nm1',46,64,.9,join=True); e.seg('nm1',88,120,1.4)
    cap(e,['WRONG MOMENT'],2.8); e.seg('nm1',120,154,1.5,join=True); e.seg('nm1',172,206,1.5)
    cap(e,['*GOODBYE*'],2.6,loud=RED_); e.seg('nm1',222,248,1); e.seg('nm1',268,314,2.4,join=True); e.hold(4); e.seg('nm1',314,350,1.4,join=True)
    cap(e,['BUT PIP DID','IT *TOO*'],3); e.seg('nm2',8,44,1.6); e.seg('nm2',90,121,1.4)
    cap(e,['NO TIME TO','*WAVE*'],2.8); e.seg('nm2',121,145,1.1,join=True); e.seg('nm2',160,192,1.6)
    e.seg('nm2',236,262,1.2); cap(e,['EMOTE *AFTER*','YOU WIN'],4); e.seg('nm2',262,289,1.8,join=True); end(e,60); return e
# ---- 7 WHICH FIGHTER ARE YOU?
def which(tune,four):
    e=Short(tune); cap(e,['WHICH FIGHTER','ARE *YOU*?'],3); boom(e,four[0][0],1.5,.4); boom(e,four[2][0],1.5,.6)
    for i,(n,w) in enumerate(four):
        cap(e,[f'{"ABCD"[i]}: *{who[n]}*',w],5.4); face(e,n,1.5); e.seg(f'nng{n}',56,108,2); boom(e,n,2,.9)
    cap(e,['A, B, C OR *D*?'],3.6); n=four[3][0]; e.on(f'nnu{n}',Z0[n],1.5,1.6); end(e,40); return e
vid('WHICH_FIGHTER_01','quiz',[(16,'THE SNEAKY ONE'),(3,'THE KIND ONE'),(17,'THE GREEDY ONE'),(5,'THE LOUD ONE')])(which)
vid('WHICH_FIGHTER_02','maining',[(8,'NEVER SLEEPS'),(7,'JUST LUCKY'),(12,'TOO HONEST'),(15,'SAYS NOTHING')])(which)
# ---- 8 DEV LOG
def fighter(f):
    """the fighter page without the lists on either side"""
    cv=Image.new('RGBA',(W,H),(13,11,22,255)); draw(cv,[e for e in shot('nsel',int(f))['els'] if e['w']>1300 or (e['w']>240 and 920<e['x']+e['w']/2<1240 and 'text' not in e)],2,500-2*1060,1010-2*640); return cv.convert('RGB')
def oldnew(e,n,b=1.8,words_=('BEFORE','AFTER')):
    cap(e,[words_[0]],b); e.seg(f'no{n}',54,106,b,px=4); cap(e,[f'*{words_[1]}*'],b+.6); e.seg(f'nng{n}',54,120,b+.6,px=4)
@vid('DEV_LOG_01')
def dev1():
    e=Short('tease'); cap(e,['I MADE A','*FIGHTING GAME*'],2.5); boom(e,5,2.5,.4)
    cap(e,['ON *ROBLOX*'],2); e.seg('nk1',716,764,2); cap(e,["I'M A CS",'STUDENT'],2.8); e.seg('nw9',88,150,2.8)
    cap(e,['IT LOOKED','LIKE *THIS*'],3); e.seg('no16',56,102,1.7); e.seg('no5',62,106,1.6)
    cap(e,['NOW IT LOOKS','LIKE *THIS*'],4); e.seg('nng16',56,112,2); e.seg('nng5',56,112,2)
    cap(e,['*17* FIGHTERS'],4); a=e.b()
    for k in range(5): t0=e.L; e.card((lambda k:lambda t,x:fighter(20+45*k+x*30))(k),.8*BEAT,[('tick',0,k)])
    cap(e,['ALL FREE','TO PLAY'],2.6); e.on('nw8',362,.8,2.6)
    cap(e,['EACH ONE HAS','AN *ULTIMATE*'],4.4); eyes(e,15,1.2); face(e,15,1.2); boom(e,15,2,.8)
    cap(e,['EVERY HIT','IS *PIXEL ART*'],2.6); e.on('nk5',1142,.8,2.6)
    cap(e,['YOU CAN','*THROW* PEOPLE'],2.6); e.seg('nt4',22,84,2.6); cap(e,['*2V2* FIGHTS'],4); e.seg('np2',470,520,2,px=3); e.seg('np2',564,612,2,px=3)
    cap(e,['AND A *RANKED*','LADDER'],4.2); emblem(e,4,24,84,2.2); emblem(e,7,24,84,2.2)
    cap(e,['WITH THE LAST','HIT IN *SLOW MO*'],3.4); e.seg('nw4',914,932,2.2); e.hold(4); e.seg('nw4',932,956,1.2,join=True)
    cap(e,['WHAT SHOULD I','ADD *NEXT*?'],4.2); eyes(e,5,1); face(e,5,1); e.on('nh5',Z0[5],1.8,1.9); end(e,40); return e
@vid('DEV_LOG_02')
def dev2():
    e=Short('maining'); cap(e,['RATE THE *PIXEL*','*ART* 1-10'],3); boom(e,16,1.5,.4); boom(e,12,1.5,.6)
    for i,n in enumerate((7,5,12,16)): oldnew(e,n,1.9)
    cap(e,['AND THEIR','*ULTIMATES*'],3.2); eyes(e,7,1); face(e,7,1); boom(e,7,1.6,.8)
    cap(e,['1 TO *10*?'],3.6); eyes(e,16,1); e.on('nnu16',Z0[16],1.4,1.5); end(e,40); return e
# ---- 9 COMBO OF THE WEEK: the five blows of the launcher route, fast, then slow with their names, then fast
def combo(n,tune):
    e=Short(tune); C=f'nng{n}'; h=[f for f,_ in blows(C)][:5]
    def count(a,sp):
        T=[a+(f-h[0]+5)/sp/FPS for f in h]
        def f(cv,t):
            k=sum(t>=x for x in T)
            if k and t<T[-1]+.5: words(cv,t,T[k-1],T[k-1]+9,[f'*{k} HIT{"S" if k>1 else ""}*'],330,z=(7,11))
        e.over.append(f)
    cap(e,['CAN YOU DO','THIS *COMBO*?'],3.6); count(e.L,1); e.add(C,h[0]-5,h[4]+1); e.hold(4); e.add(C,h[4]+1,h[4]+40)
    cap(e,['ONCE MORE,','*SLOWER*'],1.6) ; e.on(f'nk1' if n!=1 else 'nk2',731 if n!=1 else 347,.6,1.6)
    a=e.L; sp=.28; count(a,sp); names=['1 *LIGHT*','2 *LIGHT*','3 *LAUNCHER*','4 *AIR HIT*','5 *AIR HEAVY*']; cuts=[h[0]-5]+[(p+q)//2 for p,q in zip(h,h[1:])]+[h[4]+6]
    for i,s in enumerate(names):
        f0,f1=cuts[i],cuts[i+1]; b=(f1-f0)/sp/FPS/BEAT; cap(e,[s],b,snd=False); e.add(C,f0,f1,sp,px=5 if i%2 else 4)
    cap(e,['THE LAST HIT','DOES *%d*'%blows(C)[4][1]],2.6); e.seg(C,h[4]-3,h[4]+30,2.6)
    cap(e,['YOUR TURN'],4); count(e.L,1); e.add(C,h[0]-5,h[4]+1); end(e,54); return e
vid('COMBO_OF_THE_WEEK_01',15,'predict')(combo)
vid('COMBO_OF_THE_WEEK_02',9,'comeback')(combo)
# ---- 11 MATCHUP
def matchup(vs,C,a,b,lore,cuts,ko,win,tune):
    e=Short(tune); cap(e,[f'*{who[a]}*',f'OR *{who[b]}*?'],3.2); e.on(C,cuts[0],.4,1.6); e.on(C,cuts[1],.6,1.6)
    t0=e.L; e.card(lambda t,x:screen(vs,128+x*36,2,330,470,(500,1010),text=False),1.6*BEAT,[('slam',0,.8)]); e.card(lambda t,x:screen(vs,146+x*36,2,1430,470,(560,1010),text=False),1.6*BEAT,[('slam',0,.8)]); cap(e,lore[0],3.2,back=3.2,snd=False)
    e.bars=True; cap(e,lore[1],4); e.on(C,cuts[2],1,2); e.on(C,cuts[3],.8,2); e.on(C,cuts[5]-24,.4,1.5)
    cap(e,['WHO *WINS*?'],3.6); e.on(C,cuts[4],.8,1.8); e.on(C,cuts[5],.8,1.8)
    e.on(C,cuts[6],.7,1.8); cap(e,['LAST CHANCE'],2.4,loud=RED_); e.seg(C,ko-34,ko+1,2.4); e.hold(4); n=e.S[-1][3]; cap(e,[f'*{win}*'],4.4); e.S.append((e.L,e.L+4.4*BEAT,'g',(C,ko+1,.6,n[2],False))); e.L+=4.4*BEAT; return e
vid('MATCHUP_01','nvs1','nw1',16,15,(['TWO ENDS OF','ONE *RED THREAD*'],['HE KNOWS','WHO KAGE *IS*']),[97,320,142,240,335,438,517],639,'KAGE','untouched')(matchup)
vid('MATCHUP_02','nvs3','nw11',5,6,(['WHO WORE THE','*SILVER ROBE*?'],['HE THINKS IT','WAS *SEIRYU*']),[578,128,185,249,338,445,578],673,'SEIRYU','twohp')(matchup)
# ---- 12 GUESS THE FIGHTER
def guess(tune,names):
    e=Short(tune); cap(e,['GUESS THE','*FIGHTER*'],2); e.on(f'nng{names[2]}',93,.4,1.2,dark=True); e.on(f'nng{names[1]}',93,.4,1,dark=True)
    for i,n in enumerate(names):
        a=e.b()
        for k in(3,2,1): e.say([f'NUMBER {i+1}',f'*{k}*'],a+(3-k)*1.25,a+(4-k)*1.25,snd=False,loud=RED_ if k==1 else GOLD_); e.ev.append(('tick',(a+(3-k)*1.25)*BEAT,3-k))
        e.seg(f'nng{n}',50,124,3.75,dark=True,mute=True); e.ev.append(('rise',e.L,1.0))
        cap(e,[f'*{who[n]}*'],2.9 if i<len(names)-1 else 4.5,snd=False); e.ev.append(('slam',e.L,1)); face(e,n,1.1); boom(e,n,1.8 if i<len(names)-1 else 1.7,.8)
    end(e,30); e.say(['HOW MANY','DID *YOU* GET?'],e.b()-1.9,e.b()); return e
vid('GUESS_THE_FIGHTER_01','quiz',[5,8,11,12])(guess)
vid('GUESS_THE_FIGHTER_02','arenas',[9,7,17,4])(guess)
# ---- one more: every throw
@vid('GRABS_01')
def grabs():
    e=Short('comeback'); cap(e,['THIS GRAB SHOULD','BE *ILLEGAL*'],3); h=lambda n:blows(f'nt{n}')[0][0]
    e.on('nt5',h(5),1,3)
    for i,n in enumerate((3,15,12,1,7,6,4)):
        cap(e,[f'{i+1} *{who[n]}*'],2.7); e.seg(f'nt{n}',20,h(n)+1,1.6); e.hold(3); e.seg(f'nt{n}',h(n)+1,h(n)+24,1,join=True)
    cap(e,['8 *BRAKKA*'],2); e.seg('nt5',18,h(5)-10,2); cap(e,['YOU CANNOT','*BLOCK* A GRAB'],4); e.seg('nt5',h(5)-10,h(5)+1,1.6,join=True); end(e,36); return e

if __name__=='__main__':
    a=sys.argv[1:]
    if a[0]=='list': print(' '.join(FN)); sys.exit()
    fn,k=FN[a[0]]; tempo(.4 if a[0] in('EVERY_ULTIMATE_01','EVERY_ULTIMATE_02','RANKED_CLIMB_01') else .5); e=fn(*k).done()
    if a[1]=='--info': print(f'{a[0]:24s} {e.L:5.1f} s  {len(e.S)} shots, longest {max(x[1]-x[0] for x in e.S):.1f} s')
    elif a[1]=='--sound': edit.sound(e,a[2])
    elif a[1]=='--still':
        ts=[float(x) for x in a[2].split(',')] if a[2]!='all' else [(i+.5)*e.L/18 for i in range(18)]
        o=Image.new('RGB',(9*244,-(-len(ts)//9)*430))
        for i,t in enumerate(ts): o.paste(e.frame(t).resize((240,426)),(i%9*244,i//9*430))
        o.save(a[3])
    else: p,q=map(int,a[2].split('/')); edit.render(e,a[1],part=(p,q))

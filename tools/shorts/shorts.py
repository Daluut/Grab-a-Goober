"""the five Shorts: python3 tools/shorts/shorts.py N out.mp4 [i/n] | N --still auto|t,t,... out.png | N --sound out.wav  (make.sh runs it all)"""
from edit import *
who={1:'KODI',2:'VOLT',3:'GANTO',8:'NYX',9:'RIME',11:'TINK',16:'KAGE'}
def col(n): return tuple(c.CAST[(who[n] if isinstance(n,int) else n).lower()][1]) 
RED=(255,90,80)
def lab(e,s,a,b,y=190,share=.86,fill=c.WHITE,fill2=c.GOLD,maxs=16,snd=True):
    """words from beat a to beat b"""
    a,b=a*BEAT,b*BEAT
    z=min(maxs,c.fit(s,share)); e.over.append(lambda cv,t:c.slam(cv,t,a,s,540,y,z,b,fill=fill,fill2=fill2))
    if snd: e.ev.append(('slam',a,.5))
def end(e,line='JANUARY 1',beats=6,extra=None):
    e.last=round(e.b()); t0=e.card(lambda t,a:endcard(t,a,beats*BEAT,line),beats*BEAT,[('slam',0,1),('slam',BEAT,.8),('coin',2*BEAT)])
    if extra: lab(e,extra,e.last+3,999,1400,.84,c.WHITE,(190,210,255),11,False)
def rise(e): e.ev.append(('rise',e.drop*BEAT,(e.drop-1)*BEAT))
def one(): # a real match: VOLT down to 32 against 96, and wins it with 22 left
    e=Edit(); e.tune='comeback'
    e.seg('c2',155,265,4); rise(e); lab(e,"HE'S COOKED...",0,3.9,fill2=RED)
    e.seg('c2',265,301,2,True); lab(e,'32 HP LEFT',4,6,fill2=RED)
    e.on('c2',328,1,2); lab(e,'WAIT...',6,8)
    e.on('c2',438,1,2); e.on('c2',488,.5,1); lab(e,'22 HP!!',10,11,fill2=RED,snd=False)
    e.on('c2',565,1,2); lab(e,'NO WAY',11,13)
    e.on('c2',755,1,2); e.on('c2',841,1,1); e.seg('c2',841,1010,6,True); e.on('c2',1010,0,2,.8,True)
    e.on('c2',1118,1,2); lab(e,'ONE MORE HIT!',24,27)
    e.on('c2',1168,1,6,.59); lab(e,'WHAT A COMEBACK',28,32)
    end(e); return e
HIT={1:(41,219),2:(71,240),3:(50,229),8:(51,226),9:(50,228),11:(50,225),16:(51,217)}
def bust(e,n,b): a=HIT[n][0]; e.seg(f'u{n}',a+50,a+50+int(24*b),b); e.ev.append(('slam',e.L-b*BEAT,.7))
def two():
    e=Edit(); e.tune='ultimate'
    for n in (3,16,2,9): bust(e,n,1)
    rise(e); lab(e,'WHICH ULTIMATE',0,4,170); lab(e,'IS THE BEST?',1,4,310)
    for i,n in enumerate((16,1,9,2,8,11,3)):
        a,z=HIT[n]; b=e.b(); e.seg(f'u{n}',a+8,a+33,1); e.ev.append(('ult',b*BEAT)); bust(e,n,2); e.on(f'u{n}',z,2,3,1.3)
        lab(e,f'#{i+1} {who[n]}',b,b+6,1490,.6,c.WHITE,col(who[n]),12,False)
    e.card(lambda t,a:ask(t,a),4*BEAT,[('slam',.05,1),('slam',BEAT,.8)]); end(e,beats=5); return e
def ask(t,a):
    cv=c.Cam(672,378,1.62,0,c.shake(t,30*c.kick(a,.05,.4))).back(c.stage('BloodmoonThrone','deep')); fx=c.Fx(); c.rays(fx,540,900,t,c.GOLD,560,60,110,24); fx.lay(cv)
    c.slam(cv,a,.05,'COMMENT',540,720,c.fit('COMMENT',.86),fill=c.WHITE,fill2=c.GOLD); c.slam(cv,a,BEAT,'YOUR NUMBER',540,930,c.fit('YOUR NUMBER',.86),fill=c.GOLD,fill2=(250,120,40)); return cv
def portrait(n):
    nm=who[n]; k=col(nm); st=c.CAST[nm.lower()][3]
    def f(t,a):
        cv=c.Cam(672,378,1.7,0,c.shake(t,34*c.kick(a,0,.3))).back(c.stage(st,'deep')); fx=c.Fx(); c.rays(fx,540,800,t,k,420,60,120,26); fx.lay(cv)
        im=c.picture(nm,'Bust'); z=4.1*(1+.35*(1-c.span(a,0,.12))+.04*a); c.put(cv,im,540,1330,128,256,z)
        dr=c.Image.new('RGBA',(W,300),(12,8,20,235)); cv.paste(dr.convert('RGB'),(0,1180),None); 
        cv.paste(Image.new('RGB',(W,8),k),(0,1180)); cv.paste(Image.new('RGB',(W,8),k),(0,1472))
        c.slam(cv,a,.0,nm,540,1290,min(190,c.fit(nm,.8)),fill=c.WHITE,fill2=k); c.slam(cv,a,.12,STYLE[n],540,1418,min(6,c.fit(STYLE[n],.8)),fill=k,fill2=k); return c.flash(cv,.8*(1-a/.08) if a<.08 else 0)
    return f
STYLE={1:'FROST CLAWS',2:'LIGHTNING SPEED',3:'HUNDRED PALMS',8:'GLITCH MAGIC',9:'ICE SWORD',11:'ROCKET GAUNTLETS',16:'SHADOW NINJA'}
def three():
    e=Edit(); e.tune='maining'
    for n in (16,2,3,9): e.on(f'm{n}',93 if n!=3 else 94,.5,1,hud=False)
    rise(e); lab(e,'WHO ARE YOU',0,4,170); lab(e,'MAINING?',1,4,320)
    W3={9:(184,255),2:(183,259),11:(189,270),1:(203,272),8:(182,253),16:(192,270),3:(208,271)}
    for n in (9,2,11,1,8,16,3):
        e.card(portrait(n),2*BEAT,[('slam',0,1),('whoosh',2*BEAT-.02)]); b=e.b()
        for h in W3[n]: e.on(f'm{n}',h,1,2)
        lab(e,who[n],b,b+4,190,.7,c.WHITE,col(who[n]),16,False)
    end(e,extra='+ 10 MORE FIGHTERS'); return e
AR=[('MOONLIT SHRINE',250),('NEON DOWNPOUR',318),('VERDANT RUINS',136),('HEARTFIRE FOUNDRY',202),('SUNWING SANCTUM',335),('BLOODMOON THRONE',348),('SUNKEN TEMPLE',354),('SHATTERED REALM',324)]
def four():
    e=Edit(); e.tune='arenas'
    for i in (6,5,1,7): e.on(f's{i+1}',AR[i][1],.5,1,hud=False)
    rise(e); lab(e,'8 ARENAS',0,4,170,maxs=20); lab(e,'PICK YOUR FAVOURITE',1,4,330)
    for i,(nm,h) in enumerate(AR):
        b=e.b(); e.on(f's{i+1}',h,2,4,zmax=1.8); lab(e,f'{i+1}/8',b,b+4,150,.3,c.GOLD,c.GOLD,9,False); lab(e,nm,b+.05,b+4,240,.86,c.WHITE,c.GOLD,12,False)
        e.ev+=[('whoosh',b*BEAT),('tick',b*BEAT,72+i)]
    end(e,extra='FREE TO PLAY'); return e
def five():
    e=Edit(); e.tune='tomorrow'
    def word(s1,s2=None,k=c.GOLD):
        def f(t,x):
            cv=Image.new('RGB',(W,H),(8,5,16)); fx=c.Fx(); c.rays(fx,540,860,t,k,430,70,150,26); fx.lay(cv); z=1+.05*c.kick(t%BEAT,0,.2)
            c.slam(cv,x,0,s1,540,860 if not s2 else 740,min(34,c.fit(s1,.86))*z,fill=c.WHITE,fill2=k)
            if s2: c.slam(cv,x,.1,s2,540,1000,min(18,c.fit(s2,.86))*z,fill=k,fill2=c.WHITE)
            return c.flash(cv,.3*(1-x/.08) if x<.08 else 0)
        return f
    e.card(word('1 DAY','LEFT',(255,80,80)),4*BEAT,[('slam',0,1.1)]+[('tick',i*BEAT,69) for i in range(4)]); rise(e)
    def cardw(*q): e.card(word(*q),2*BEAT,[('slam',0,1)])
    cardw('17','FIGHTERS')
    for n,h in((16,93),(9,184),(11,189),(3,94)): e.on(f'm{n}',h,.5,1)
    cardw('8','ARENAS',(120,200,255))
    for i,h in((1,250),(2,318),(7,354),(6,348)): e.on(f's{i}',h,.5,1)
    cardw('17','ULTIMATES',(255,120,60))
    for n in (2,3,1,9): bust(e,n,1)
    cardw('100%','FREE',(120,230,140)); e.on('c2',1168,1,4,.75)
    end(e,'TOMORROW',8,extra='JANUARY 1'); return e
E=[None,one,two,three,four,five]
def cli(E):
    e=E[int(sys.argv[1])]()
    if sys.argv[2]=='--still':
        T=[float(v) for v in sys.argv[3].split(',')] if sys.argv[3]!='auto' else [(k+.5)*e.L/21 for k in range(21)]
        o=Image.new('RGB',(270*7,480*((len(T)+6)//7)))
        for k,t in enumerate(T): o.paste(e.frame(t).resize((270,480)),(k%7*270,k//7*480))
        o.save(sys.argv[4]); print(sys.argv[1],'length',round(e.L,2),'beats',round(e.b(),2))
    elif sys.argv[2]=='--sound': sound(e,sys.argv[3])
    else: render(e,sys.argv[2],part=tuple(map(int,sys.argv[3].split('/'))) if len(sys.argv)>3 else None)
if __name__=='__main__': cli(E)

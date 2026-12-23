"""the five Shorts: python3 tools/shorts/shorts.py N out.mp4 [i/n] | N --still auto|t,t,... out.png | N --sound out.wav  (make.sh runs it all)"""
from edit import *
who={1:'KODI',2:'VOLT',3:'GANTO',8:'NYX',9:'RIME',11:'TINK',16:'KAGE'}
def col(n): return tuple(c.CAST[(who[n] if isinstance(n,int) else n).lower()][1]) 
def lab(e,s,a,b,y=190,share=.86,fill=c.WHITE,fill2=c.GOLD,maxs=150,snd=True):
    z=min(maxs,c.fit(s,share)); e.over.append(lambda cv,t:c.slam(cv,t,a,s,540,y,z,b,fill=fill,fill2=fill2))
    if snd: e.ev.append(('slam',a,.55))
def end(e,line='JANUARY 1',n=3.4,extra=None):
    t0=e.card(lambda t,a:endcard(t,a,n,line),n,[('boom',0),('slam',.35,.9),('slam',.7,1.0),('steel',.35)])
    if extra: lab(e,extra,t0+1.3,99,1400,.84,c.WHITE,(190,210,255),80)
def one():
    e=Edit(); e.add('f1',462,574,1.2); lab(e,'SNEAK PEEK',0.05,1.5,190)
    t=e.add('f2',24,908,1.12); e.join.add(len(e.S)); e.add('f2',908,958,.5); e.join.add(len(e.S)); e.add('f2',958,959,.02)
    lab(e,'REAL GAMEPLAY',t+.6,t+3.2); lab(e,'WHO WINS?',t+4.0,t+6.6); lab(e,'WAIT FOR IT...',t+7.6,t+10.2,fill2=(255,90,80)); 
    end(e); return e
def two():
    e=Edit(); hit={1:(41,219),2:(71,240),3:(50,229),8:(51,226),9:(50,228),11:(50,225),16:(51,217)}
    e.add('u3',224,262,.8,hud=False); lab(e,'WHICH ULTIMATE',0.02,.79,170,maxs=130); lab(e,'IS THE BEST?',0.2,.79,310,maxs=130,snd=False)
    for i,n in enumerate((16,1,9,2,8,11,3)):
        a,z=hit[n]; t=e.add(f'u{n}',a-14,z+30,1.32); lab(e,f'#{i+1} {who[n]}',t+.04,e.L,1490,.6,c.WHITE,col(who[n]),96,False)
    t=e.card(lambda t,a:ask(t,a),2.0,[('boom',0),('slam',.05,.9),('slam',.35,.9)])
    end(e,n=2.8); return e
def ask(t,a):
    cv=c.Cam(672,378,1.62,0,c.shake(t,30*c.kick(a,.05,.4))).back(c.stage('BloodmoonThrone','deep')); fx=c.Fx(); c.rays(fx,540,900,t,c.GOLD,560,60,110,24); fx.lay(cv)
    c.slam(cv,a,.05,'COMMENT',540,720,c.fit('COMMENT',.86),fill=c.WHITE,fill2=c.GOLD); c.slam(cv,a,.35,'YOUR NUMBER',540,930,c.fit('YOUR NUMBER',.86),fill=c.GOLD,fill2=(250,120,40)); return cv
def portrait(n):
    nm=who[n]; k=col(nm); st=c.CAST[nm.lower()][3]
    def f(t,a):
        cv=c.Cam(672,378,1.7,0,c.shake(t,34*c.kick(a,0,.3))).back(c.stage(st,'deep')); fx=c.Fx(); c.rays(fx,540,800,t,k,420,60,120,26); fx.lay(cv)
        im=c.picture(nm,'Bust'); z=4.1*(1+.35*(1-c.span(a,0,.12))+.04*a); c.put(cv,im,540,1330,128,256,z)
        dr=c.Image.new('RGBA',(W,300),(12,8,20,235)); cv.paste(dr.convert('RGB'),(0,1180),None); 
        cv.paste(Image.new('RGB',(W,8),k),(0,1180)); cv.paste(Image.new('RGB',(W,8),k),(0,1472))
        c.slam(cv,a,.06,nm,540,1290,min(190,c.fit(nm,.8)),fill=c.WHITE,fill2=k); c.slam(cv,a,.12,STYLE[n],540,1418,min(6,c.fit(STYLE[n],.8)),fill=k,fill2=k); return c.flash(cv,.8*(1-a/.08) if a<.08 else 0)
    return f
STYLE={1:'FROST CLAWS',2:'LIGHTNING SPEED',3:'HUNDRED PALMS',8:'GLITCH MAGIC',9:'ICE SWORD',11:'ROCKET GAUNTLETS',16:'SHADOW NINJA'}
def three():
    e=Edit(); e.add('m16',84,112,.7,hud=False); lab(e,'WHO ARE YOU',0.02,.66,170,maxs=140); lab(e,'MAINING?',.15,.66,320,maxs=150,snd=False)
    W3={9:((170,196),(230,262)),2:((170,198),(236,268)),11:((172,200),(243,276)),1:((170,212),(250,280)),8:((168,194),(232,262)),16:((168,200),(248,280)),3:((180,214),(258,280))}
    for n in (9,2,11,1,8,16,3):
        e.card(portrait(n),.75,[('slam',0,1),('whoosh',.72)])
        t=e.L
        for a,b in((32,64),)+W3[n]: e.add(f'm{n}',a,b,1.0)
        lab(e,who[n],t,e.L,190,.7,c.WHITE,col(who[n]),120,False)
    end(e,n=3.0,extra='+ 10 MORE FIGHTERS'); return e
AR=[('MOONLIT SHRINE',74,176),('NEON DOWNPOUR',226-30,326),('VERDANT RUINS',75,175),('HEARTFIRE FOUNDRY',165,262),('SUNWING SANCTUM',318,425),('BLOODMOON THRONE',240,340),('SUNKEN TEMPLE',330,420),('SHATTERED REALM',74,160)]
def four():
    e=Edit(); e.add('s7',384,420,.8,hud=False); lab(e,'8 ARENAS',0.02,.74,170,maxs=170); lab(e,'WHICH IS THE BEST?',.15,.74,330,maxs=110,snd=False)
    for i,(nm,a,b) in enumerate(AR):
        t=e.add(f's{i+1}',a,b,.94,zmax=1.5); lab(e,f'{i+1}/8',t,e.L,150,.3,c.GOLD,c.GOLD,70,False); lab(e,nm,t+.03,e.L,235,.86,c.WHITE,c.GOLD,110,False)
        e.ev.append(('whoosh',t))
    end(e,n=3.2,extra='FREE TO PLAY'); return e
def five():
    e=Edit()
    def word(a,b,s1,s2=None,k=c.GOLD):
        def f(t,x):
            cv=Image.new('RGB',(W,H),(8,5,16)); fx=c.Fx(); c.rays(fx,540,860,t,k,430,70,150,26); fx.lay(cv)
            c.slam(cv,x,0,s1,540,860 if not s2 else 740,min(330,c.fit(s1,.86)),fill=c.WHITE,fill2=k)
            if s2: c.slam(cv,x,.1,s2,540,1000,min(170,c.fit(s2,.86)),fill=k,fill2=c.WHITE)
            return c.flash(cv,.8*(1-x/.08) if x<.08 else 0)
        return f
    def cardw(n,*q): e.card(word(0,0,*q),n,[('slam',0,1.2)])
    e.card(word(0,0,'1 DAY','LEFT',(255,80,80)),1.0,[('boom',0),('slam',0,1.3),('tick',.5,440)])
    e.add('s4',44,95,1); e.add('s7',256,290,.9); 
    cardw(.7,'17','FIGHTERS'); e.add('u16',140,224,1.1); e.add('m8',228,262,1); e.add('m11',246,280,1)
    cardw(.7,'8','ARENAS',(120,200,255)); e.add('s1',74,108,1); e.add('s2',310,336,1); e.add('s5',393,420,1); e.add('s6',340,366,1)
    cardw(.7,'ULTIMATES',None,(255,120,60)); e.add('u9',88,134,1.2); e.add('u3',100,134,1.2); e.add('u1',85,125,1.2); e.add('u2',225,262,.9)
    cardw(.7,'100%','FREE',(120,230,140)); e.add('f1',505,580,.8)
    end(e,'TOMORROW',4.0,extra='JANUARY 1'); return e
E=[None,one,two,three,four,five]
if __name__=='__main__':
    e=E[int(sys.argv[1])]()
    if sys.argv[2]=='--still':
        T=[float(v) for v in sys.argv[3].split(',')] if sys.argv[3]!='auto' else [(k+.5)*e.L/21 for k in range(21)]
        o=Image.new('RGB',(270*7,480*((len(T)+6)//7)))
        for k,t in enumerate(T): o.paste(e.frame(t).resize((270,480)),(k%7*270,k//7*480))
        o.save(sys.argv[4]); print(sys.argv[1],'length',round(e.L,2))
    elif sys.argv[2]=='--sound': sound(e.ev,e.L,sys.argv[3])
    else: render(e,sys.argv[2],part=tuple(map(int,sys.argv[3].split('/'))) if len(sys.argv)>3 else None)

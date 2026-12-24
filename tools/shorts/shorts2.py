"""five more, one a day from Dec 26 to 30: python3 tools/shorts/shorts2.py N ... (the same words as shorts.py; SET=2 bash make.sh runs it all)"""
from shorts import *
who.update({6:'SEIRYU',7:'MARLO',13:'PIP',17:'VESPER'})
c.CAST.update(seiryu=('SILVER SAGE',(190,170,250),(24,20,50),'SunkenTemple'),marlo=('LANTERN RUNNER',(255,150,50),(60,24,10),'LanternShrine'),
    pip=('INKBOUND',(240,190,80),(50,34,12),'OldWood'),vesper=('DUSK DEALER',(214,100,230),(40,12,50),'NeonRooftops'))
STYLE.update({6:'SCROLL ARTS',7:'LANTERN BRAWLER',13:'LIVING INK',17:'THROWN KNIVES'})
def days(n): return f'{n} DAYS LEFT'
def room(t,k,st='BloodmoonThrone'):
    cv=c.Cam(672,378,1.7,0).back(c.stage(st,'deep')); fx=c.Fx(); c.rays(fx,540,700,t,k,430,40,90,26); fx.lay(cv); return cv
# ---- Dec 26: whose eyes are these? A picture that opens slowly, three fighters to pick from
QUIZ=[('EASY',11,(16,11,3),(120,230,140)),('MEDIUM',8,(8,9,13),(255,210,70)),('HARD',7,(3,1,7),(255,150,50)),('IMPOSSIBLE',17,(6,17,16),(255,80,80))]
def eyes(n,w):
    """a strip of the eye picture: w = how much of it shows (1 = all), round the eye on the right"""
    im=c.picture(who[n],'Eyes'); W0=max(24,min(138,int(im.width*w))); H0=round(W0*.42); cx,cy={11:(178,36),8:(170,42),7:(188,38),17:(193,40)}[n]
    x=min(max(0,cx-W0//2),im.width-W0); y=min(max(0,cy-H0//2),im.height-H0); return im.crop((x,y,x+W0,y+H0)).convert('RGB').resize((1040,round(1040*H0/W0)),0)
def standing(n,i):
    if n!=16: return c.pose(who[n].lower(),'idle',1+i)
    return _sheet(n).crop((i%6*128,0,i%6*128+128,128)) # (KAGE's idle was never a strip of its own: the first cells of his first sheet)
@functools.lru_cache(None)
def _sheet(n): return Image.open(R+f'/assets/duels/v2/fighter_{n:02d}_1.png').convert('RGBA')
def six():
    e=Edit(); e.tune='quiz'; e.drop=6
    def ask1(lv,n,opts,k,beats,w0,w1,first):
        right=opts.index(n)
        def f(t,a):
            u=min(1,a/(beats*BEAT)); cv=room(t,k)
            im=eyes(n,w0+(w1-w0)*u); y0=430; d=c.ImageDraw.Draw(cv) if hasattr(c,'ImageDraw') else None
            cv.paste(Image.new('RGB',(1064,im.height+24),k),(8,y0-12)); cv.paste(im,(20,y0))
            cv.paste(Image.new('RGB',(1040,26),(30,20,40)),(20,y0+im.height+24)); cv.paste(Image.new('RGB',(max(1,int(1040*(1-u))),26),k),(20,y0+im.height+24))
            for i,m in enumerate(opts):
                x=200+i*340; g=8*c.kick((a+i*.05)%BEAT,0,.2)
                c.put(cv,standing(m,int(a*8)),x,1330+g*0,64,122,3.1+g*.01); c.slam(cv,a,.04*i,'ABC'[i],x,1430,14,fill=c.WHITE,fill2=k)
            c.slam(cv,a,0,'WHOSE EYES?' if first else lv,540,250,c.fit('WHOSE EYES?' if first else lv,.86,15),fill=c.WHITE,fill2=k)
            if first: c.slam(cv,a,BEAT,lv,540,365,7,fill=k,fill2=k)
            return c.flash(cv,.5*(1-a/.07) if a<.07 else 0)
        e.card(f,beats*BEAT,[('slam',0,.8)]+[('tick',i*BEAT,66+2*i) for i in range(1,beats)])
        return right
    for i,(lv,n,opts,k) in enumerate(QUIZ[:3]):
        r=ask1(lv,n,opts,k,6 if i==0 else 5,.2-.03*i,.62-.1*i,i==0)
        b=e.b(); e.card(answer(n,'ABC'[r]),BEAT*1.5,[('coin',0),('slam',0,1)]); e.on({11:'e11',8:'q8',7:'q7'}[n],{11:55,8:35,7:37}[n],.75,1.5,.8,hud=False)
    rise(e); lv,n,opts,k=QUIZ[3]; ask1(lv,n,opts,k,8,.13,.26,False)
    lab(e,'COMMENT A, B OR C',e.b()-6,e.b(),1560,.8,c.WHITE,(255,120,120),11)
    end(e,extra=days(6)); return e
def answer(n,letter):
    k=col(who[n])
    def f(t,a):
        cv=c.Cam(672,378,1.7,0,c.shake(t,34*c.kick(a,0,.3))).back(c.stage(c.CAST[who[n].lower()][3],'deep')); fx=c.Fx(); c.rays(fx,540,800,t,k,420,60,120,26); fx.lay(cv)
        c.put(cv,c.picture(who[n],'Bust'),540,1330,128,256,4.1*(1+.3*(1-c.span(a,0,.12))+.04*a))
        cv.paste(Image.new('RGB',(W,300),(12,8,20)),(0,1180)); cv.paste(Image.new('RGB',(W,8),k),(0,1180)); cv.paste(Image.new('RGB',(W,8),k),(0,1472))
        s=f'{letter}: {who[n]}'; c.slam(cv,a,0,s,540,1325,c.fit(s,.86,19),fill=c.WHITE,fill2=k); return c.flash(cv,.8*(1-a/.08) if a<.08 else 0)
    return f
# ---- Dec 27: the same moves, the old art above and the new art below
def seven():
    e=Edit(); e.tune='glowup'; PH=640
    def pair(n,sp):
        o,g=f'o{n}',f'g{n}'; f0=10
        ks=[q for q in hits(g) if q[0]<f0+4*24*sp]
        def f(t,a):
            i=f0+a*FPS*sp; p=sum(c.kick(a,(h[0]-f0)/sp/FPS,.2)*(1 if h[1]>=9 else .5) for h in ks if 0<=a-(h[0]-f0)/sp/FPS<.3); j=c.shake(t,12*min(p,1.3))
            cv=Image.new('RGB',(W,H),(8,5,16)); k=col(who[n])
            for y,nm,s,fl in((310,o,'BEFORE',(150,150,165)),(976,g,'AFTER',k)):
                im=game(nm,i,False,1.72,.03*min(p,1.2),j).crop((0,800,W,800+PH))
                cv.paste(im,(0,y)); cv.paste(Image.new('RGB',(W,8),fl),(0,y-8)); cv.paste(Image.new('RGB',(W,8),fl),(0,y+PH))
                c.text(cv,s,215 if s=='BEFORE' else 190,y+62,8,fill=c.WHITE,fill2=fl)
            c.slam(cv,a,0,who[n],540,190,c.fit(who[n],.7,17),fill=c.WHITE,fill2=k)
            return c.flash(cv,.35*(1-a/.07) if a<.07 else 0)
        t0=e.card(f,4*BEAT); e.ev+=[('hit',t0+(h[0]-f0)/sp/FPS,h[1],h[3],h[4]) for h in ks if h[0]>=f0]
    pair(16,1.15); rise(e)
    for n in (9,17,7,1): pair(n,1.15)
    e.drop=4
    lab(e,'NEW ART. NEW MOVES.',e.b(),e.b()+6,190,.9)
    for n in (6,17,13,7,9,3): bust(e,n,1)
    e.on('u7',218,1,3,1.1); lab(e,'11 FIGHTERS REDRAWN',e.b()-3,e.b(),190,.9)
    end(e,extra=days(5)); return e
HIT.update({6:(50,222),17:(44,217),13:(48,220),7:(46,218),9:(50,228)})
# ---- Dec 28: a real match against the computer: PIP is 17 HP from winning, VESPER wins it with 1 HP left
def eight():
    e=Edit(); e.tune='onehp'; V=(230,120,250)
    e.on('d7',924,1,3,.75); lab(e,'WATCH THE HP BAR',0,3,170,fill2=RED)
    e.on('d7',150,1,2); lab(e,'PIP WAS WINNING...',3,7,170,.9)
    e.on('d7',487,1,2)
    e.on('d7',583,1,2); lab(e,'17 HP LEFT',7,9,170,fill2=RED)
    e.drop=9; rise(e); e.seg('d7',600,672,3); lab(e,'WAIT...',9,12,170,fill2=V)
    e.seg('d7',678,742,3); lab(e,'COMEBACK?!',12,15,170,fill2=V)
    e.on('d7',924,1.5,2.5,.9); lab(e,'1 HP. ONE.',16.5,18.5,170,fill2=RED)
    e.on('d7',974,2,8,.5); lab(e,'WON WITH 1 HP',20.5,26,170,fill2=V)
    end(e,extra=days(4)); return e
# ---- Dec 29: MARLO, the lantern runner
def nine():
    e=Edit(); e.tune='lantern'; k=col('marlo')
    e.on('q7',37,1,2,.8,hud=False); e.on('u7',218,1,2,1.1,hud=False); rise(e); lab(e,'HE SETS THE FLOOR',0,4,170,.92); lab(e,'ON FIRE',1,4,300,.7,fill2=k)
    e.card(portrait(7),2*BEAT,[('slam',0,1)])
    b=e.b(); e.on('q7',37,1,2); e.on('m7f',72,1,3); lab(e,'FIRESTARTER',b,b+5,190,.9,fill2=k)
    b=e.b(); e.on('e7',43,1.5,2.5,.85); e.on('m7f',150,1.5,2.5,.85); lab(e,'CURB SLIDE',b,b+5,190,.9,fill2=k)
    b=e.b(); e.seg('g7',5,113,4.5); lab(e,'COMBO TIME',b,b+4.5,190,.8,fill2=k); e.card(lambda t,a:Image.new('RGB',(W,H),(8,5,16)),.5*BEAT,[])
    b=e.b(); a=HIT[7][0]; e.seg('u7',a+8,a+33,1); e.ev.append(('ult',b*BEAT)); bust(e,7,2); lab(e,'BURN THE BLOCK',b,b+3,1490,.86,c.WHITE,k,12,False)
    e.seg('u7',138,206,3); e.on('u7',218,.5,4,.55); lab(e,'WOULD YOU MAIN HIM?',e.b()-3,e.b(),190,.92,fill2=k)
    end(e,extra=days(3)); return e
# ---- Dec 30: five match-ups to argue about, then one of them settled
def versus(a1,b1):
    def f(t,a):
        cv=Image.new('RGB',(W,H),(8,5,16)); s=c.span(a,0,.14); s=1-(1-s)**3; cv0=[]
        for n,left in((a1,True),(b1,False)):
            k=col(who[n]); st=c.CAST[who[n].lower()][3]; q=c.Cam(672,378,1.7,0,c.shake(t,24*c.kick(a,.1,.3))).back(c.stage(st,'deep')); fx=c.Fx(); y=560 if left else 1330; c.rays(fx,540,y,t,k,300,40,120,24); fx.lay(q)
            im=c.picture(who[n],'Bust'); im=im if left else im.transpose(Image.FLIP_LEFT_RIGHT); dx=(1-s)*900*(-1 if left else 1)
            c.put(q,im,(390 if left else 690)+dx,950 if left else 1640,128,256,2.75+.05*a); cv0.append(q)
        m=_half(); cv=Image.composite(cv0[0],cv0[1],m); c.ImageDraw.Draw(cv).line([(0,1040),(W,840)],fill=(255,255,255),width=12)
        c.slam(cv,a,.05,who[a1],730,330,min(12,c.fit(who[a1],.5)),fill=c.WHITE,fill2=col(who[a1])); c.slam(cv,a,.05,who[b1],330,1470,min(12,c.fit(who[b1],.5)),fill=c.WHITE,fill2=col(who[b1]))
        c.slam(cv,a,.14,'VS',540,940,24,fill=c.GOLD,fill2=(250,120,40)); return c.flash(cv,.8*(1-(a-.12)/.08) if .12<=a<.2 else 0)
    return f
@functools.lru_cache(None)
def _half():
    m=Image.new('L',(W,H),0); c.ImageDraw.Draw(m).polygon([(0,0),(W,0),(W,840),(0,1040)],fill=255); return m
def ten():
    e=Edit(); e.tune='versus'; e.drop=3
    M={9:('q9',32),6:('q6',52),2:('q2',29),8:('q8',35),3:('q3',50),11:('e11',55),7:('e7',43),1:('q1',49),16:('q16',42),17:('q17',37)}
    for i,(a1,b1) in enumerate(((16,17),(9,6),(2,8),(3,11),(7,1))):
        b=e.b(); e.card(versus(a1,b1),3*BEAT,[('slam',0,1),('slam',.14,.7)])
        lab(e,'WHO WINS?' if i==0 else f'ROUND {i+1}',b,b+3,170,.8 if i==0 else .5,maxs=16 if i==0 else 9,snd=False)
        if i==0: rise(e)
        for n in (a1,b1): b=e.b(); e.on(M[n][0],M[n][1],.75,1.5,hud=False); lab(e,who[n],b,b+1.5,190,.7,c.WHITE,col(who[n]),16,False)
    b=e.b(); e.card(versus(16,17),2*BEAT,[('slam',0,1)]); lab(e,'WE TESTED THIS ONE',b,b+2,170,.92,snd=False)
    e.on('d8',197,1,2); e.on('d8',529,1,2); e.on('d8',608,1.5,5.5,.55); lab(e,'VESPER WINS',e.b()-3.5,e.b(),170,.86,fill2=col('vesper'))
    end(e,extra=days(2)); return e
E=[None,six,seven,eight,nine,ten]
if __name__=='__main__': cli(E)

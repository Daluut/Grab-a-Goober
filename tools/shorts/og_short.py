"""PIXELCLASH_OG_01: the first 250 players get the OG title. Spoken (voice.py), the cuts follow the voice, the game's own screens in a frame
over the fight. Clips: jobs_3.txt, jobs_6.txt, jobs_8.txt.   og_short.py --info | --still all out.png | --sound out.wav | out.mp4 2/6"""
from edits import *
V=F+'og_voice/'; GAP=.13
def wav(p,sr=SR):
    o=subprocess.run(['ffmpeg','-v','error','-i',p,'-af','highpass=f=80,acompressor=threshold=-20dB:ratio=3:attack=5:release=80:makeup=2','-f','f32le','-ac','1','-ar',str(sr),'-'],capture_output=True).stdout; return np.frombuffer(o,'<f4').astype(float)
@functools.lru_cache(None)
def lines():
    o=[]; t=.16
    for i in range(6): x=wav(f'{V}{i}.wav'); o.append((t,t+len(x)/SR,x)); t+=len(x)/SR+(GAP if i!=3 else .2)
    return o
@functools.lru_cache(40)
def pane(name,f,box,z):
    """a piece of the game's screen, every UI pixel z*3 wide, in a gold frame"""
    x0,y0,x1,y1=box; w,h=round((x1-x0)*z),round((y1-y0)*z); cv=Image.new('RGBA',(w,h),(13,11,22,255)); draw(cv,shot(name,f)['els'],z,-round(x0*z),-round(y0*z))
    o=Image.new('RGB',(w+24,h+24),GOLD_); o.paste(c.INK,(6,6,w+18,h+18)); o.paste(cv.convert('RGB'),(12,12)); return o
def show(e,name,f0,f1,box,z,a,b,y=1000):
    """on screen from second a to b: it drops in over three frames"""
    def fn(cv,t):
        if a<=t<b:
            k=int((t-a)*60); im=pane(name,min(f1,f0+k),box,z); cv.paste(im,(min(500,540)-im.width//2,y-im.height//2-(60,24,-8)[k] if k<3 else y-im.height//2))
    e.over.append(fn); e.ev.append(('slam',a,.5))
def build():
    e=Beat('shadow','KAGE'); Q=lines(); B=lambda t:t/BEAT
    def upto(t,*cuts):
        """these cuts (clip, frame, power) share the time to second t"""
        n=(t-e.L)/len(cuts)
        for k in cuts:
            if len(k)==3: e.hit(k[0],k[1],B(n),power=k[2],slow=.45)
            else: e.style[len(e.S)]={}; e.seg(k[0],k[1],k[1]+n*60*k[2],B(n),px=k[3])
    say=lambda l,a,b,**k: e.say(l,B(a),B(b),snd=False,**k)
    a,b,_=Q[0]; say(['FIRST *250*','PLAYERS'],0,a+1.95); say(['GET *THIS*'],a+1.95,Q[1][0])
    upto(Q[1][0],('nh10x',219,1.6),('nng16',93,1.2),('nnq9',32,1.2),('nh14x',223,1.6))
    a,b,_=Q[1]; say(['AN *OG* TITLE'],a,a+.85); say(['NEXT TO','*YOUR NAME*'],a+.85,Q[2][0])
    show(e,'ogvs',112,148,(44,836,476,990),2,a,Q[2][0]); upto(Q[2][0],('nng10',93,1),('nng14',94,1))
    a,b,_=Q[2]; n=(Q[3][0]-a)/3; say(['ON YOUR','*PROFILE*'],a,a+n*.92); say(['ON THE *VS*','SCREEN'],a+n*.92,a+2*n); say(['UNDER YOUR','*FIGHTER*'],a+2*n,Q[3][0])
    show(e,'ogp',50,89,(35,140,705,405),4/3,a,a+n*.92); upto(a+n*.92,('nnq16',42,1))
    show(e,'ogvs',112,148,(0,0,1920,1080),1/2,a+n*.92,a+2*n,1100); upto(a+2*n,('nne14',52,1)); upto(Q[3][0],('ogf',148,.46,5))
    a,b,_=Q[3]; m=(a+b)/2-.05; say(["CAN'T *BUY* IT"],a,m); say(["CAN'T *EARN*",'IT LATER'],m,Q[4][0],loud=RED_); upto(m,('nh16',184,1.3)); upto(Q[4][0],('nh9',192,1.3))
    a,b,_=Q[4]; m=a+1.75; say(['PLAYER *251*?','TOO LATE'],a,m,loud=RED_); say(['GONE FOR','*GOOD*'],m,Q[5][0],loud=RED_); upto(m,('nnq10',49,1.2),('nh9',147,1.2)); upto(Q[5][0],('nnq14',62,1.2),('nng10',179,1))
    a,b,_=Q[5]; say(['*JANUARY 1*','ON ROBLOX'],a+.75,b-.65); say(['BE *EARLY*'],b-.65,b+1.2); upto(b-.65,('nh14x',139,1),('nh16',151,1),('nh10x',165,1.2)); upto(b+.55,('nh10x',217,1.6))
    e.drop=round(B(Q[1][0])); return e.done()
def sound(e,path):
    """edit.sound, then the voice in front: tune and blows step back while it speaks"""
    edit.MUSIC=.24; edit.sound(e,path+'.bed.wav')
    with wave.open(path+'.bed.wav') as f: bed=np.frombuffer(f.readframes(f.getnframes()),'<i2').reshape(-1,2).T/32768
    os.remove(path+'.bed.wav'); n=bed.shape[1]; g=np.ones(n); v=np.zeros(n)
    for a,b,x in lines(): i=int(a*SR); k=min(len(x),n-i); v[i:i+k]+=x[:k]; g[max(0,i-900):i+k]=.3
    w=int(.05*SR); g=np.convolve(np.pad(g,w,'edge'),np.ones(w)/w,'same')[w:-w]; on=np.abs(v)>.02; v*=.2/np.sqrt((v[on]**2).mean())
    x=bed*g+v
    def put(k):
        y=np.tanh(x*k)*.89; y[:,-300:]*=np.linspace(1,0,300)
        with wave.open(path,'wb') as f: f.setparams((2,2,SR,0,'NONE','')); f.writeframes((y.T*32767).astype('<i2').tobytes())
        return float(subprocess.run(['ffmpeg','-hide_banner','-i',path,'-af','ebur128','-f','null','-'],capture_output=True,text=True).stderr.rsplit('I:',1)[1].split()[0])
    k=1
    for _ in range(4): k*=10**((-14-put(k))/20)
    l=put(k); s=np.zeros(n,bool)
    for a,b,_ in lines(): s[int(a*SR):int(b*SR)]=True
    print('%.1f LUFS, the voice is %.1f dB over the rest while it speaks'%(l,20*np.log10(np.sqrt((v[s]**2).mean())/np.sqrt(((bed*g)[:,s]**2).mean()))))
if __name__=='__main__':
    a=sys.argv[1:]; e=build()
    if a[0]=='--info': print('%.2f s, %d shots'%(e.L,len(e.S)),[(round(x,2),round(y,2)) for x,y,_ in lines()])
    elif a[0]=='--sound': sound(e,a[1])
    elif a[0]=='--still':
        ts=[float(x) for x in a[1].split(',')] if a[1]!='all' else sorted({round(t,2) for t in [q[0]+.1 for q in e.S]+[q[0]*1.0+.12 for q in e.marks]})
        o=Image.new('RGB',(9*204,-(-len(ts)//9)*360))
        for i,t in enumerate(ts): o.paste(e.frame(min(t,e.L-.01)).resize((200,356)),(i%9*204,i//9*360))
        o.save(a[2]); print(ts)
    else: p,q=map(int,a[1].split('/')); edit.render(e,a[0],part=(p,q))

# Front bumper, headlamps, radiator grille.
from curves import *
from body import loop
from glass import ext, biggest
from shapely.geometry import Polygon, LineString, box
class Plan:                       # symmetric plan curve, arc length from the centre line
    def __init__(s,pts,rear=False):
        p=smoothline(np.vstack([np.array(pts)[1:4][::-1]*[1,-1],pts]),.004); i=np.argmin(np.abs(p[:,1])+10*(p[:,1]<-1e-3)); p=p[p[:,1]>=-1e-9]; p=np.vstack([[p[0,0],0],p]) if p[0,1]>1e-6 else p
        d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]; k=np.r_[True,np.diff(d)>1e-6]; from scipy.interpolate import CubicSpline
        s.cx=CubicSpline(d[k],p[k,0],bc_type=((1,0.),'not-a-knot')); s.cy=CubicSpline(d[k],p[k,1]); s.L=d[-1]; s.sg=1 if rear else -1; s.d=d[k]; s.p=p[k]
    def __call__(s,t): a=np.abs(t); return s.cx(a),np.sign(t)*s.cy(a)+0*a
    def n(s,t): a=np.abs(t); dx,dy=s.cx(a,1),s.cy(a,1); L=np.hypot(dx,dy); return s.sg*dy/L,np.where(t>=0,1,-1)*(-s.sg)*dx/L*(1)
    def at_x(s,x): i=s.p[:,1]>.6; q=s.p[i]; o=np.argsort(q[:,0]); return np.interp(x,q[o,0],s.d[i][o])
    def at_y(s,y): return np.interp(np.abs(y),s.p[:,1][:np.argmax(s.p[:,1])+1],s.d[:np.argmax(s.p[:,1])+1])*np.sign(y)
FP=Plan([(-.9120,0),(-.9095,.13),(-.9025,.26),(-.8900,.38),(-.8730,.48),(-.8450,.58),(-.8030,.67),(-.7430,.7420),(-.6650,.7920),(-.5600,.8245),(-.4400,.8420),(-.3400,.8495),(-.2300,.8525)])
def sideness(t): return S.smooth(.45,1.0,np.abs(t))
def lerp(a,b,k): return a+(b-a)*k
from scipy.interpolate import PchipInterpolator as PI
_c=PI([.205,.235,.265,.33,.40,.4365,.4500],[-.105,-.066,-.045,-.0200,-.0060,-.0010,0.]); _s=PI([.205,.235,.265,.33,.40,.4365,.4500],[-.150,-.112,-.083,-.0400,-.0110,-.0015,0.])
def fb_low(t,z): x,y=FP(t); nx,ny=FP.n(t); o=lerp(_c(np.clip(z,.205,.45)),_s(np.clip(z,.205,.45)),sideness(t)); return np.stack([x+nx*o,y+ny*o,z+0*t],-1)
# strip height varies along the car
zt=lambda t: lerp(.5365,.5275,sideness(t)); zb=lambda t: lerp(.4365,.4400,sideness(t)); z0=lambda t: .5592+.0040*S.smooth(.36,.44,np.abs(t))+(.0085 if C4 else -.0097)*S.smooth(.75,1.15,np.abs(t))
def fb_strip(t,v):   # v 0..1 mapped in metres: v = distance from the strip bottom
    h=zt(t)-zb(t); k=np.clip(v/.10,0,1); x,y=FP(t); nx,ny=FP.n(t); o=.0035+.0025*(1-(2*k-1)**2); return np.stack([x+nx*o,y+ny*o,zb(t)+h*v/.10],-1)
def inner_edge(t):       # where the top ledge meets the body
    x,y=FP(t); nx,ny=FP.n(t); z=z0(t); a=np.zeros_like(t); b=np.full_like(t,.075); f=lambda o: lo(np.stack([x-nx*o,y-ny*o,z],-1))
    for _ in range(24): m=.5*(a+b); out=f(m)>0; a=np.where(out,m,a); b=np.where(out,b,m)
    return .5*(a+b)+.016
_t=np.linspace(-1.12,1.12,561); _ie=None
def ie(t):
    global _ie
    if _ie is None: _ie=inner_edge(_t); _ie=np.convolve(np.pad(_ie,3,'edge'),np.ones(7)/7,'valid')
    return np.interp(t,_t,_ie)
def fb_top(t,v):       # v: 0 at the strip, grows towards the body
    d=ie(t); w=np.clip(v/.060,0,1); K=np.array([[0,0],[.0004,.42],[.0060,.80],[.35,.93],[1,1.]]); 
    o=PI([0,.24,.40,.68,1],[0,-.0008,-.0065,-.42,-1.])(w); o=np.where(w<=.40,o,-(.0065+(np.maximum(d,.012)-.0065)*PI([.40,.68,1],[0,.40,1.])(np.maximum(w,.40))))
    z=zt(t)+(z0(t)-zt(t))*PI([0,.24,.40,.68,1],[0,.52,.84,.955,1.])(w); x,y=FP(t); nx,ny=FP.n(t); return np.stack([x+nx*o,y+ny*o,z],-1)
def rr(t0,t1,z0_,z1_,r): q=rrect(t1-t0,z1_-z0_,r,6); return resample(q+[(t0+t1)/2,(z0_+z1_)/2],.004,True)
def lowerF(o,tz):      # Audi 100: paint with one wide slot, a black lip below
    C=PChart(fb_low,flip=-1); T=FP.at_y(.640); zp=lambda t:.3330+.0130*S.smooth(.80,1.15,np.abs(t))
    def part(mat,hi,low,holes,**kw):
        z=np.linspace(0,1,40); a=[tz(.40)]*40
        for _ in range(8): a=np.array([tz(low(t)+(hi(t)-low(t))*(1-q)) for t,q in zip(a,z)])
        r=np.c_[a,[hi(t)+(low(t)-hi(t))*q for t,q in zip(a,z)]]; u=np.linspace(r[-1,0],-r[-1,0],420); v=np.linspace(-r[0,0],r[0,0],420); l=np.r_[r,np.c_[u,low(u)+0*u][1:-1],(r*[-1,1])[::-1],np.c_[v,hi(v)+0*v][1:-1]]; panel(o,mat,C,[l]+holes,gap=0,R=.0022,rnd=.004,h=.024,hmax=.06,uvloops=True,lip=0,steps=3,tol=2.2e-4,**kw)
    part('paint',lambda t:.4365+0*t,zp,[rr(-T,T,.3520,.4140,.0200)],depth=.030); part('black',lambda t:zp(t)-.0035,lambda t:.2250+0*t,[],depth=.012)
    for zz in np.linspace(.3600,.4060,5): t=np.linspace(-T,T,60); p=fb_low(t,np.full(60,zz)); nx,ny=FP.n(t); n3=np.c_[nx,ny,0*nx]; V,N,F=sweep(p-n3*.018,rrect(.0050,.012,.002,1),up=n3); o.add('black',V,N,F)
    t=np.linspace(-T-.02,T+.02,80); G=np.stack([fb_low(t,np.full(80,q))-np.c_[FP.n(t)[0],FP.n(t)[1],0*t]*.032 for q in(.335,.383,.430)],1); V,N,F=grid(G); s=np.sign((N*np.c_[FP.n(t)[0],FP.n(t)[1],0*t].repeat(3,0)).sum()); o.add('gap',V,N*s,F if s>0 else F[:,::-1])
def bumperF():
    o=M(); e=smoothline([(FP.at_x(-.2460),.5550),(FP.at_x(-.3150),.4800),(FP.at_x(-.3650),.4000),(FP.at_x(-.3950),.3100),(FP.at_x(-.4080),.2350),(FP.at_x(-.4120),.2050)],.004); tz=lambda z:np.interp(-z,-e[:,1],e[:,0])
    if C4: lowerF(o,tz)
    # lower painted part, param (t,z)
    C=PChart(fb_low,flip=-1); z=np.linspace(.4365,.205,60); r=np.c_[tz(z),z]; tt=np.linspace(tz(.205),-tz(.205),400); l=np.r_[r,np.c_[tt,np.full(400,.205)][1:-1],(r*[-1,1])[::-1]]; t2=np.linspace(-tz(.4365),tz(.4365),400); l=np.r_[l,np.c_[t2,np.full(400,.4365)][1:-1]]
    cs=rr(-.3275,.3275,.2920,.3790,.0165); ss=lambda s: resample(np.array([(s*(a),b) for a,b in rrect(.272,.068,.0165,6)+[FP.at_y(.5230),.3520]]),.004,True)
    if not C4: panel(o,'paint',C,[l,cs,ss(1),ss(-1)],gap=0,R=.0022,rnd=.004,h=.024,hmax=.06,uvloops=True,depth=.030,lip=0,steps=3,tol=2.2e-4)
    for a,b,z_ in [(-.33,.33,np.linspace(.3075,.3640,4))]+[(s*FP.at_y(.5230)-.14,s*FP.at_y(.5230)+.14,np.linspace(.334,.370,3)) for s in(1,-1)]*(not C4):
        for zz in z_:
            t=np.linspace(a,b,16); p=fb_low(t,np.full(16,zz)); nx,ny=FP.n(t); n3=np.c_[nx,ny,0*nx]; V,N,F=sweep(p-n3*.018,rrect(.0065,.012,.002,1),up=n3); o.add('black',V,N,F)
        t=np.linspace(a,b,30); zz=np.linspace(z_[0]-.025,z_[-1]+.025,3); G=np.stack([fb_low(t,np.full(30,q))-np.c_[FP.n(t)[0],FP.n(t)[1],0*t]*.032 for q in zz],1); V,N,F=grid(G); s=np.sign((N*np.c_[FP.n(t)[0],FP.n(t)[1],0*t].repeat(3,0)).sum()); o.add('gap',V,N*s,F if s>0 else F[:,::-1])
    # top ledge
    te=lambda v:np.interp(v,[0,.02,.06],[tz(.5275),tz(.545)+.002,tz(.545)+.010]); ledge(o,'paint',fb_top,FP,te,.06*np.array([0,.10,.20,.26,.31,.36,.40,.47,.56,.68,.84,1.]),-1)
    band(o,'gap',FP,tz(.4365)-.004,lambda t:[zb(t)-.02,zb(t)+.02,zt(t)-.02,zt(t)+.02],.0095)
    # rubbing strip
    a,b=FP.at_x(-.3310),FP.at_x(-.3830); C=PChart(fb_strip,flip=-1); l=np.r_[np.c_[np.linspace(-b,b,500),np.full(500,.0012)],np.c_[np.linspace(b,a,30),np.linspace(.0012,.0988,30)][1:-1],np.c_[np.linspace(a,-a,500),np.full(500,.0988)],np.c_[np.linspace(-a,-b,30),np.linspace(.0988,.0012,30)][1:-1]]
    panel(o,'black',C,[l],gap=.001,R=.0032,rnd=.010,h=.022,hmax=.05,uvloops=True,depth=.012,lip=0,steps=3,tol=3.5e-4)
    # painted ends behind the strip
    C=PChart(lambda t,v:fb_strip(t,v)-np.stack([FP.n(t)[0]*.0045,FP.n(t)[1]*.0045,0*t],-1),flip=-1)
    for s in(1,-1): v=np.linspace(-.002,.102,30); zz=lambda t,v:zb(t)+(zt(t)-zb(t))*v/.10; t1=np.array([tz(zz(1.05,q)) for q in v]); l=np.r_[np.c_[np.full(30,a-.07),v],np.c_[t1,v][::-1]]*[s,1]; panel(o,'paint',C,[l],gap=0,R=.0012,rnd=0,h=.012,hmax=.04,uvloops=True,depth=.02,lip=0)
    return o
# ---------------------------------------------------------------- lamps
def bowl(edge,c,back,depth,rmin=.10,n=9):
    k=np.linspace(1,rmin,n)[:,None,None]; b=np.array(back); d=edge-c; d=d-np.outer(d@b,b); L=np.linalg.norm(d,axis=1,keepdims=True); r0=np.sort(L.ravel())[len(L)//12]*.98; w=S.smooth(1.0,.72,k); D=d[None]*(1-w)+(d/L)[None]*r0*w
    P=c+D*k+b*(depth*(1-np.clip(np.linalg.norm(D*k,axis=2,keepdims=True)/L.max(),0,1)**2))+(edge-c-d)[None]*k*0; P[0]=edge; V,N,F=grid(P,closed_v=True); s=np.sign((N*-np.array(back)).sum(1).mean()); return V,N*s,F if s>0 else F[:,::-1]
def lampF():
    o=M(); C=Chart(lo,(-.30,.35,.55),(-.8,.45,.1),off=-.0010); mid_=front(lo,smoothline([(.6570,.7265),(.6545,.6900),(.6530,.6300),(.6535,.5845)])); g=lambda a:a
    main=loop(HLI[::-1],HLT[HLT[:,1]<.6565],mid_,HLB[HLB[:,1]<.6530]); ind=loop(mid_[::-1],HLT[HLT[:,1]>.6580],HLO,HLB[(HLB[:,1]>.6545)])
    panel(o,'lens',C,[main],gap=.0055,R=.0030,rnd=.0045,h=.008,hmax=.022,depth=.010,lip=0,steps=4); panel(o,'lensamber' if C4 else 'lens',C,[ind],gap=.0040,R=.0030,rnd=.0045,h=.008,hmax=.022,depth=.010,lip=0,steps=4)
    back=unit(np.array([1.,-.10,0])); Cb=Chart(lo,(-.30,.35,.55),(-.8,.45,.1),off=-.0135)
    for l,mat,c,dep in((main,'reflector',(-.795,.5250,.6620),.085),(ind,'reflector',(-.705,.715,.655),.055))[:1 if C4 else 2]:
        U=resample(l,.006,True); q,_=Cb.ev(Cb.uv(U)); q=q+unit(np.array(c)-q)*.0050; c=np.array(c); c0=c-back*(((c-q.mean(0))*back).sum()); V,N,F=bowl(q,c0,back,dep); o.add(mat,V,N,F)
        # black bezel between lens edge and reflector
        e,_=Cb.ev(Cb.uv(U)); a=e-unit(np.array(c)-e)*.004+[-.004,0,0]; V,N,F=grid(np.stack([a,q+[.002,0,0]],0),closed_v=True); s=-1 if N[:,0].mean()>0 else 1; o.add('black',V,N*s,F if s>0 else F[:,::-1])
    # bulbs
    c=np.array([-.795+.0,.5250,.6620]); b=lathe([(0,-.036),(.0075,-.0345),(.0105,-.030),(.0110,-.010),(.0110,.052)],back,24); o.add('chrome',b[0]+c+back*.040,b[1],b[2]); V,F=rbox((.02,.02,.02),.0099,4); 
    b=lathe([(0,-.022),(.0060,-.0205),(.0090,-.0160),(.0098,-.008),(.0085,.004),(.0070,.012),(.0070,.040)],back,24); C4 or o.add('amberbulb',b[0]+[-.705,.715,.655]+back*.020,b[1],b[2])
    # painted strip between lamp and bumper
    bt=front(lo,smoothline([(.3955,.5660),(.50,.5660),(.60,.5660),(.70,.5660),(.7560,.5660)])); x1=bt[-1][0]; xe=-.545 if C4 else -.6640; en=side(lo,smoothline([(xe,.5830),(xe+.006,.5665)]))
    up_=np.vstack([front(lo,smoothline([(.4015,.5950),(.500,.5905),(.600,.5870),(.690,.5850),(.7600,.5845)]))]); b2=side(lo,smoothline([(x1+.004,.5660),(xe+.006,.5660)])); u2=side(lo,smoothline([(up_[-1][0]+.004,.5842),(xe,.5830)]))
    panel(o,'paint',Chart(lo,(-.30,.35,.55),(-.8,.45,.1)),[loop(up_,u2,en,b2[::-1],bt[::-1])],gap=.003,R=.0012,rnd=.002,h=.010,hmax=.03,depth=.012); return o
# ---------------------------------------------------------------- grille
def gopen(): 
    g=front(lo,smoothline([(0,.5885),(.200,.5885),(.3180,.5890),(.3400,.5940),(.3500,.6080),(.3620,.6600),(.3735,.7130),(.3720,.7270),(.3560,.7355),(.200,.7375),(0,.7385)],.002)); g=g[g[:,1]>1e-6]; return np.vstack([g,(g*[1,-1,1])[::-1]])
RINGS=np.array([S.Xf(0,.6635),0,.6635])          # middle of the four rings
def grille():
    o=M(); C=Chart(lo,(-.10,0,.60),(-1,0,.05),off=.0010); g=gopen(); U=C.uv(g); p,_=C.ev(U); m=np.median(np.linalg.norm(np.diff(p,axis=0),axis=1)/np.linalg.norm(np.diff(U,axis=0),axis=1)); pg=Polygon(U*m).buffer(0); a=pg.buffer(-.0028); b=a.buffer(-.0100)
    panel(o,'chrome',C,[ext(a,m),ext(b,m)],gap=0,R=.0036,rnd=.003,h=.010,hmax=.02,uvloops=True,depth=.016,lip=0,steps=4)
    X=lambda y,z:S.Xf(y,z); w=lambda z:np.interp(z,[.5885,.608,.660,.713,.7385],[.330,.348,.360,.3715,.362])
    for z in np.linspace(.6010,.7270,10):
        y=np.linspace(-w(z),w(z),26); P=np.c_[X(y,z)+.0170,y,np.full(26,z)]; prof=np.array([(-.0022,-.012),(.0022,-.012),(.0024,.004),(.0016,.0068),(0,.0075),(-.0016,.0068),(-.0024,.004)]); V,N,F=sweep(P,prof,up=(-1,0,0)); o.add('black',V,N,F)
    q=p[p[:,2]>.7000]; q=q[np.argsort(np.abs(q[:,1]))]; top_=lambda y:min(.7380,float(np.interp(abs(y),np.abs(q[:,1]),q[:,2]))-.0105)   # fins end behind the frame
    for y in np.linspace(-.352,.352,33)[:0 if C4 else 33]:
        z=np.linspace(.590,top_(y),3); P=np.c_[X(np.full(3,y),z)+.0275,np.full(3,y),z]; V,N,F=sweep(P,rrect(.0025,.016,.0008,1),up=(-1,0,0)); o.add('black',V,N,F)
    y=np.linspace(-.375,.375,40); G=np.stack([np.c_[X(y,z)+.045,y,np.full(40,z)] for z in(.575,.66,.750)],1); V,N,F=grid(G); s=-np.sign(N[:,0].mean()); o.add('gap',V,N*s,F if s>0 else F[:,::-1])
    for k in(-1.5,-.5,.5,1.5):
        a=np.linspace(0,2*np.pi,56,endpoint=False); y=k*.0600+.0372*np.cos(a); z=.6635+.0372*np.sin(a); P=np.c_[X(y,z)+.0045,y,z]; h=np.linspace(0,np.pi,7); prof=np.r_[np.c_[.0040*np.cos(h),.0010+.0034*np.sin(h)],[(-.0040,-.004),(.0040,-.004)]]; V,N,F=sweep(P,prof,up=(-1,0,-.2),closed=True); r_=M(); r_.add('chrome',V,N,F); o.merge(keep(r_,RINGS,True))
    return o
JOBS={'bumperF':bumperF,'lampF_s':lampF,'grille':grille}

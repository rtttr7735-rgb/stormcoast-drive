# Rear bumper, tail lamps, number plate panel.
from curves import *
from body import loop
from glass import ext, biggest
from front import Plan, lerp, PI
def rbox_n(size,r=None):
    P,F=rbox(size,r or min(size)*.3,3); P,N,F=soft(P,F); return P,N,F
from shapely.geometry import Polygon, LineString, box
RP=Plan([(3.5670,0),(3.5655,.13),(3.5600,.27),(3.5510,.40),(3.5380,.50),(3.5150,.59),(3.4750,.668),(3.4100,.7330),(3.3200,.7760),(3.2000,.8010),(3.0600,.8200),(2.9500,.8330),(2.8350,.8420)],rear=True)
sd=lambda t: S.smooth(.50,1.10,np.abs(t))
_zb=PI([0,.55,.80,1.05,1.30],[.386,.385,.382,.374,.366] if C4 else [.352,.350,.340,.318,.270]); zbot=lambda t:_zb(np.clip(np.abs(t),0,1.30))
zt=lambda t: lerp(.5800,.5730,sd(t)); zb=lambda t: lerp(.4890,.4765,sd(t)); z0=lambda t: lerp(.6135,.5880,S.smooth(.45,1.05,np.abs(t)))
_c=PI([0,.25,.55,.80,1.],np.array([-.052,-.030,-.0120,-.0035,0.])*(.34 if C4 else 1)); _s=PI([0,.25,.55,.80,1.],np.array([-.050,-.033,-.0130,-.0035,0.])*(.34 if C4 else 1))
def rb_low(t,v): # v 0 bottom .. .14 at the strip
    k=np.clip(v/.14,0,1); z=zbot(t)+(zb(t)-zbot(t))*k; x,y=RP(t); nx,ny=RP.n(t); o=lerp(_c(k),_s(k),sd(t)); return np.stack([x+nx*o,y+ny*o,z],-1)
def rb_strip(t,v):
    h=zt(t)-zb(t); k=np.clip(v/.09,0,1); x,y=RP(t); nx,ny=RP.n(t); o=.0035+.0025*(1-(2*k-1)**2); return np.stack([x+nx*o,y+ny*o,zb(t)+h*v/.09],-1)
_t=np.linspace(-1.42,1.42,601); _ie=None
def ie(t):
    global _ie
    if _ie is None:
        x,y=RP(_t); nx,ny=RP.n(_t); z=z0(_t); a=np.zeros_like(_t); b=np.full_like(_t,.11); f=lambda o: lo(np.stack([x-nx*o,y-ny*o,z],-1))
        for _ in range(24): m=.5*(a+b); out=f(m)>0; a=np.where(out,m,a); b=np.where(out,b,m)
        _ie=.5*(a+b)+.020; _ie=np.convolve(np.pad(_ie,3,'edge'),np.ones(7)/7,'valid')
    return np.interp(t,_t,_ie)
def rb_top(t,v):
    d=np.maximum(ie(t),.012); w=np.clip(v/.060,0,1); A=[0,.24,.40,.68,1]
    o=np.where(w<=.40,PI(A,[0,-.0008,-.0065,-.42,-1.])(w),-(.0065+(d-.0065)*PI([.40,.68,1],[0,.40,1.])(np.maximum(w,.40)))); z=zt(t)+(z0(t)-zt(t))*PI(A,[0,.50,.82,.945,1.])(w); x,y=RP(t); nx,ny=RP.n(t); return np.stack([x+nx*o,y+ny*o,z],-1)
tx=lambda x: RP.at_x(x)
def bumperR():
    o=M(); ez=np.array([.597,.585,.5730,.515,.4765,.42,.32,.27,.24]); ex=np.array([2.838,2.848,2.858,2.912,2.940,2.972,3.008,3.020,3.024]); et=lambda z: tx(np.interp(z,ez[::-1],ex[::-1]))
    # lower painted part; the edge towards the wheel follows the arch
    C=PChart(rb_low,flip=1); v=np.linspace(.14,0,50); r=[]
    for q in v:
        t=et(.40)
        for _ in range(12): t=et(float(zbot(t)+(zb(t)-zbot(t))*q/.14))
        r.append((t,q))
    r=np.array(r); n=n_=460; b=np.c_[np.linspace(r[-1,0],-r[-1,0],n),np.zeros(n)]; 
    # exhaust cut-out on the left side (negative y): raises the bottom edge
    ta,tb=RP.at_y(-.350),RP.at_y(-.536); w=np.clip((b[:,0]-tb)/(ta-tb),0,1); cut=S.smooth(0,.16,w)*(1-S.smooth(.84,1,w)); b[:,1]=0 if C4 else .040*cut
    if C4:               # black valance below the paint, arched over the exhaust
        t=np.linspace(-r[-1,0],r[-1,0],240); w=np.clip((t-tb)/(ta-tb),0,1); up_=.045*S.smooth(0,.2,w)*(1-S.smooth(.8,1,w)); x,y=RP(t); nx,ny=RP.n(t); G=np.stack([np.stack([x-nx*d,y-ny*d,np.maximum(zbot(t)-h,0)+up_*u],-1) for d,h,u in((.030,-.004,0),(.0185,.0015,0),(.020,.030,.3),(.030,.070,.8),(.045,.092,1),(.075,.096,1))],1); V,N,F=grid(G); o.add('black',*((V,N,F) if (N[:,0].mean()>0) else (V,-N,F[:,::-1])))
    l=np.r_[r,b[1:-1],(r*[-1,1])[::-1],np.c_[np.linspace(-r[0,0],r[0,0],n),np.full(n,.14)][1:-1]]
    panel(o,'paint',C,[l],gap=0,R=.0022,rnd=.003,h=.024,hmax=.06,uvloops=True,depth=.022,lip=0,steps=3,tol=2.2e-4)
    # top ledge
    te0,te1=et(.5730),et(.588); te=lambda v:np.interp(v,[0,.02,.06],[te0,te0+.004,te1]); ledge(o,'paint',rb_top,RP,te,.06*np.array([0,.10,.20,.26,.31,.36,.40,.47,.56,.68,.84,1.]),1)
    band(o,'gap',RP,et(.4765)-.004,lambda t:[zb(t)-.02,zb(t)+.02,zt(t)-.02,zt(t)+.02],.0095)
    # rubbing strip in three pieces: centre and two corners
    C=PChart(rb_strip,flip=1); a,b=tx(2.923),tx(2.987); tj=RP.at_y(.566); kw=dict(gap=.0014,R=.0030,rnd=.004,h=.022,hmax=.05,uvloops=True,depth=.012,lip=0,steps=3,tol=3.5e-4)
    if C4: l=np.r_[np.c_[np.linspace(tj,b,n),np.full(n,.0012)],np.c_[np.linspace(b,a,24),np.linspace(.0012,.0888,24)][1:-1],np.c_[np.linspace(a,tj,n),np.full(n,.0888)]]; panel(o,'black',C,[np.r_[l,(l*[-1,1])[::-1]]],**{**kw,'rnd':.012})
    else: panel(o,'black',C,[np.r_[np.c_[np.linspace(-tj,tj,n),np.full(n,.0012)],np.c_[np.linspace(tj,-tj,n),np.full(n,.0888)]]],**kw)
    for s in(1,-1)[:0 if C4 else 2]:
        l=np.r_[np.c_[np.linspace(tj,b,n),np.full(n,.0012)],np.c_[np.linspace(b,a,24),np.linspace(.0012,.0888,24)][1:-1],np.c_[np.linspace(a,tj,n),np.full(n,.0888)]]*[s,1]; panel(o,'black',C,[l],**kw)
    C=PChart(lambda t,v:rb_strip(t,v)-np.stack([RP.n(t)[0]*.0045,RP.n(t)[1]*.0045,0*t],-1),flip=1)
    for s in(1,-1):
        v=np.linspace(-.002,.092,30); t1=np.array([et(float(zb(1.25)+(zt(1.25)-zb(1.25))*q/.09)) for q in v]); l=np.r_[np.c_[np.full(30,b-.08),v],np.c_[t1,v][::-1]]*[s,1]; panel(o,'paint',C,[l],gap=0,R=.0012,rnd=0,h=.012,hmax=.04,uvloops=True,depth=.02,lip=0)
    return o
# ---------------------------------------------------------------- lamps, plate panel
def lampR():
    o=M(); C=Chart(lo,(3.05,.25,.78),(.80,.55,0),off=-.0006); n=lambda a,b,k:rear(lo,np.c_[np.linspace(a,b,k),np.full(k,0.)])
    lk=LL[(LL[:,2]<.8790)&(LL[:,2]>.7030)]
    out=loop(TLO,TLs,TLB,lk[::-1]); kw=dict(R=.0032,rnd=.004,h=.009,hmax=.026,depth=.012,lip=.010,steps=4)
    panel(o,'lensred',C,[out],gap=.0045,**kw)
    if C4: return o      # the lid carries one red band, see platepanel
    # lamp on the boot lid: red part and clear part
    zt_=lambda y:np.full_like(y,.8790); zb_=lambda y:np.interp(y,[0,.5875],[.7000,.7030]); Cl=Chart(lo,(2.95,.25,.78),(1,.12,0),off=-.0006)
    def quad(y0,y1): a=np.linspace(y1,y0,60); b=np.linspace(.8790,float(zb_(y0)),40); c=np.linspace(y0,y1,60); d=np.linspace(float(zb_(y1)),.8790,40); return rear(lo,np.r_[np.c_[a,zt_(a)],np.c_[np.full(40,y0),b][1:-1],np.c_[c,zb_(c)],np.c_[np.full(40,y1),d][1:-1]])
    panel(o,'lensred',Cl,[quad(.3930,.5875)],gap=.0045,**kw); panel(o,'smoke',Cl,[quad(.3060,.3930)],gap=.0030,**kw); return o
def platepanel():
    o=M(); C=Chart(lo,(2.6,0,.78),(1,0,0),off=.0002); w=.3060; k=90
    rect=lambda y,za,zb_,r:rear(lo,resample(rrect(2*y,zb_-za,r,6)+[0,(za+zb_)/2],.004,True))
    a=rect(w,.7010,.8780,.004); b=rect(.2860,.7190,.8560,.012)
    if C4:               # red band from gap to gap around the recess for the plate
        y=np.linspace(-.5875,.5875,200); q=lambda y,z:rear(lo,np.c_[y,np.full(len(y),z)]); z=np.linspace(.703,.879,30)[1:-1]; b=rect(.2840,.7150,.8580,.010)
        l=np.r_[q(y,.703),rear(lo,np.c_[np.full(28,.5875),z]),q(y[::-1],.879),rear(lo,np.c_[np.full(28,-.5875),z[::-1]])]; panel(o,'lensred',C,[l,b],gap=.0045,R=.0032,rnd=.004,h=.010,hmax=.026,depth=.022,lip=0,steps=4)
    else: panel(o,'black',C,[a,b],gap=.004,R=.0030,rnd=.003,h=.010,hmax=.03,depth=.022,lip=0,steps=3,tol=2e-4)
    Cb=Chart(lo,(2.6,0,.78),(1,0,0),off=-.0205); panel(o,'black',Cb,[rect(.2920,.7130,.8620,.010)],gap=0,R=0,rnd=0,h=.02,hmax=.05,rings=False)
    # plate-lamp hood along the upper edge of the recess
    y=np.linspace(-.150,.150,24); P=rear(lo,np.c_[y,np.full(24,.8530)])-[.0085,0,0]; V,N,F=sweep(P,rrect(.012,.010,.003,2),up=(1,0,0)); o.add('black',V,N,F)
    # lock cylinder right of the plate
    p=rear(lo,np.array([[.3620,.8370] if C4 else [.3430,.8590]]))[0]; V,N,F=lathe([(0,.0022),(.0070,.0024),(.0080,.0060),(.0118,.0062),(.0130,.0046),(.0134,-.004)],(1,0,0),36); o.add('hubcap' if C4 else 'chrome',V+p,N,F); V,N,F=rbox_n((.002,.0016,.0085)); o.add('gap',V+p+[.0022,0,0],N,F); return o
def exhaust():
    o=M()
    for y in(-.402,-.482):
        p=smoothline([(2.95,y+.03,.270),(3.16,y+.012,.288),(3.33,y,.318),(3.428,y-.002,.336),(3.490-.010*C4,y-.004,.329),(3.536-.020*C4,y-.006,.306)],.018); V,N,F=sweep(p,circ(.0245,20),caps=False); o.add('exhaust',V,N,F)
        t=unit(p[-1]-p[-2]); V,N,F=sweep(p[-7:],circ(.0225,20),caps=False); o.add('gap',V,-N,F[:,::-1]); 
        # rolled lip and dark plug
        V,N,F=lathe([(.0225,-.003),(.0226,.0004),(.0236,.0010),(.0245,.0002),(.0245,-.004)],t,20); o.add('exhaust',V+p[-1],N,F); V,N,F=lathe([(0,0),(.0226,0)],t,20); s=1 if (N@t).mean()>0 else -1; o.add('gap',V+p[-1]-t*.075,N*s,F if s>0 else F[:,::-1])
    # silencer across the tail
    V,N,F=sweep(np.array([(3.08,-.56,.292),(3.08,-.18,.292)]),rrect(.17,.105,.045,5)[:, ::1],up=(0,0,1)); o.add('steel',V,N,F); return o
JOBS={'bumperR':bumperR,'lampR_s':lampR,'platepanel':platepanel,'exhaust':exhaust}

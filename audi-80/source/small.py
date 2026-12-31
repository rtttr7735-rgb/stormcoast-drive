# Badges, number plates, wipers, exhaust and other small parts.
from curves import *
from body import loop
from front import PI, FP
from trim import rcap, yf
from rear import rbox_n
from shapely.geometry import Polygon, LineString, MultiPolygon
from shapely.ops import unary_union
# ---- lettering: strokes -> polygons -> little solid letters ----
def arc(cx,cy,rx,ry,a0,a1,n=18): a=np.radians(np.linspace(a0,a1,n)); return [(cx+rx*np.cos(t),cy+ry*np.sin(t)) for t in a]
def rrl(x0,y0,x1,y1,r,k=6): q=rrect(x1-x0,y1-y0,r,k)+[(x0+x1)/2,(y0+y1)/2]; return [tuple(p) for p in np.vstack([q,q[:1]])]
def strokes(L,w,cap='flat',join='round'): return unary_union([LineString(l).buffer(w/2,cap_style=cap,join_style=join,quad_segs=6) for l in L]).buffer(w*.06).buffer(-w*.06)
G={ # DIN-like glyphs, height 1, stroke .15, advance width
'0':(.56,[rrl(.075,.075,.485,.925,.20)]),
'1':(.40,[[(.03,.72),(.25,.925),(.25,.0)]]),
'2':(.56,[arc(.28,.665,.205,.26,170,-28)+[(.10,.075),(.52,.075)]]),
'3':(.56,[arc(.265,.70,.19,.225,155,-80)+[(.24,.485)],[(.24,.485)]+arc(.265,.28,.215,.205,88,-160)]),
'4':(.60,[[(.36,1.0),(.085,.27),(.58,.27)],[(.43,.52),(.43,0)]]),
'8':(.56,[rrl(.10,.50,.46,.925,.17),rrl(.075,.075,.485,.50,.19)]),
'9':(.56,[arc(.28,.655,.205,.27,0,360,40),[(.485,.655)]+arc(.21,.60,.275,.52,-2,-74)]),
'B':(.60,[[(.075,.0),(.075,1.0)],[(.075,.925),(.30,.925)]+arc(.30,.715,.19,.21,90,-90)+[(.075,.505)],[(.075,.505),(.32,.505)]+arc(.32,.29,.21,.215,90,-90)+[(.075,.075)]]),
'A':(.66,[[(.06,0),(.30,.96),(.36,.96),(.60,0)],[(.14,.28),(.52,.28)]]),'E':(.52,[[(.49,.925),(.075,.925),(.075,.075),(.49,.075)],[(.075,.51),(.43,.51)]]),
'U':(.60,[[(.075,1.0),(.075,.30)]+arc(.30,.30,.225,.225,180,360)+[(.525,1.0)]]),'D':(.60,[[(.075,.0),(.075,1.0)],[(.075,.925),(.26,.925)]+arc(.26,.61,.265,.315,90,0)+arc(.26,.39,.265,.315,0,-90)+[(.075,.075)]]),'I':(.15,[[(.075,0),(.075,1.0)]]),
'5':(.56,[[(.48,.925),(.14,.925),(.10,.52)]+arc(.265,.32,.215,.245,130,-155)]),
'6':(.56,[arc(.28,.315,.205,.24,0,360,40),[(.075,.315)]+arc(.42,.36,.345,.56,176,100)]),
'7':(.54,[[(.04,.925),(.47,.925),(.20,0)]]),
'T':(.52,[[(.02,.925),(.50,.925)],[(.26,.925),(.26,0)]]),'O':(.62,[rrl(.075,.075,.545,.925,.23)]),'V':(.60,[[(.04,1.0),(.27,.05),(.33,.05),(.56,1.0)]]),'b':(.52,[[(.075,0),(.075,1.0)],rrl(.075,.075,.445,.625,.17)]),'a':(.50,[rrl(.06,.075,.425,.625,.17),[(.425,0),(.425,.70)]]),'r':(.36,[[(.075,0),(.075,.70)],[(.075,.42)]+arc(.25,.42,.175,.205,180,70)]),
'R':(.60,[[(.075,.0),(.075,1.0)],[(.075,.925),(.30,.925)]+arc(.30,.71,.20,.215,90,-90)+[(.075,.495)],[(.30,.495),(.53,0)]]),
'C':(.58,[arc(.30,.50,.225,.425,50,310)]),'F':(.50,[[(.075,0),(.075,.925),(.47,.925)],[(.075,.50),(.41,.50)]]),
'H':(.60,[[(.075,0),(.075,1.0)],[(.525,0),(.525,1.0)],[(.075,.51),(.525,.51)]]),'/':(.40,[[(.03,-.08),(.37,1.0)]]),
'k':(.50,[[(.075,0),(.075,1.0)],[(.44,.70),(.09,.32)],[(.20,.44),(.47,0)]]),
'm':(.80,[[(.075,0),(.075,.70)],[(.075,.45)]+arc(.2375,.45,.1625,.19,180,0)+[(.40,0)],[(.40,.45)]+arc(.5625,.45,.1625,.19,180,0)+[(.725,0)]]),
'h':(.52,[[(.075,0),(.075,1.0)],[(.075,.43)]+arc(.26,.43,.185,.20,180,0)+[(.445,0)]]),
'n':(.52,[[(.075,0),(.075,.70)],[(.075,.43)]+arc(.26,.43,.185,.20,180,0)+[(.445,0)]]),
'i':(.15,[[(.075,0),(.075,.68)],[(.075,.82),(.075,.97)]]),'x':(.50,[[(.04,0),(.44,.68)],[(.04,.68),(.44,0)]]),':':(.16,[[(.08,.10),(.08,.26)],[(.08,.48),(.08,.64)]]),
'.':(.16,[[(.08,.0),(.08,.16)]]),' ':(.34,[])}
def text(t,h,w=.15,gap=.13,wx=1.):
    x=0; P=[]
    for ch in t:
        a,L=G[ch]; a=a*wx; L=[[(q[0]*wx,q[1]) for q in l] for l in L]
        if L: from shapely import affinity as af; P.append(af.scale(af.translate(strokes(L,w),x,0),h,h,origin=(0,0)))
        x+=a+gap
    g=unary_union(P); b=g.bounds; from shapely import affinity as af; return af.translate(g,-(b[0]+b[2])/2,0)
def solid(o,mat,poly,place,h,bevel=0.,step=.004,node='body'):
    """place(uv[n,2], height)->3D; chamfered prism."""
    for g in (poly.geoms if hasattr(poly,'geoms') else [poly]):
        g=g.simplify(3.5e-5); top=g.buffer(-bevel,join_style='mitre') if bevel else g
        for q in (top.geoms if hasattr(top,'geoms') else [top]):
            V,T=flat_poly(q); P=place(V,h); d=1e-4; N=unit(np.cross(place(V+[d,0],h)-P,place(V+[0,d],h)-P)); up_=place(V,h+.001)-P; N=N*np.sign((N*up_).sum(1,keepdims=True)); o.add(mat,*orient(P,N,T),node)
        for r in [g.exterior,*g.interiors]:
            c=np.array(r.coords)[:-1]; ccw=r.is_ccw; e=np.roll(c,-1,0)-c; k=np.linalg.norm(e,axis=1)>1e-7; c=c[k]; e=np.roll(c,-1,0)-c; nn=np.c_[e[:,1],-e[:,0]]; nn=unit(nn if ccw else -nn); nn=nn if r is g.exterior else -nn   # edge normals out of the solid
            n=len(c); a=c; b=np.roll(c,-1,0); vn=unit(nn+np.roll(nn,1,0)); cosm=np.clip((vn*nn).sum(1),.35,1)[:,None]; ia=a-vn*bevel/cosm; ib=np.roll(ia,-1,0)
            for lo_,hi_,p0,p1,q0,q1,tilt in ([(0,h-bevel,a,b,a,b,0)]+([(h-bevel,h,a,b,ia,ib,1)] if bevel else [])):
                A,B,Cc,D=place(p0,lo_),place(p1,lo_),place(q1,hi_),place(q0,hi_); base=place(a,0); on=unit(place(a+nn*1e-3,0)-base); up_=unit(place(a,.001)-base); nr=unit(on+up_*tilt); V=np.vstack([A,B,Cc,D]); N=np.vstack([nr]*4); i=np.arange(n); o.add(mat,*orient(V,N,np.vstack([np.c_[i,i+n,i+2*n],np.c_[i,i+2*n,i+3*n]])),node)
# ---- badge lettering traced from a photo of the tail ----
# the camera of that photo: focal length and centre (thousands of pixels), rotation vector, shift in metres
CAMERA=np.array([1.68224887,.51038862,.38335317,1.84865739,1.08153121,-.66803105,-1.12851622,-.84245072,4.89091291])
def rays(c,u,v):
    from scipy.spatial.transform import Rotation; R=Rotation.from_rotvec(c[3:6]).as_matrix(); q=np.stack([(u-c[1]*1000)/(c[0]*1000),(v-c[2]*1000)/(c[0]*1000),np.ones_like(u)],-1)@R; return -R.T@c[6:9],unit(q)
def lid_place(y0=0,z0=0):
    def f(uv,h):
        uv=np.asarray(uv,float); P=rear(lo,np.c_[uv[:,0]+y0,uv[:,1]+z0]); n=S.grad(lo,P); return P+n*np.reshape(h,(-1,1)) if np.ndim(h) else P+n*h
    return f
def badges():
    if C4: return badges100()
    o=M(); c=CAMERA; o0=np.array([500.,245.])
    def L(px): p=o0+np.asarray(px,float)/7.; C_,D_=rays(c,p[:,0],p[:,1]); P=S.cast(lo,np.broadcast_to(C_,D_.shape)+D_*.6,D_,0,3.2,200); return P[:,1:]
    A=[[(292,306),(208,412),(118,497)],[(243,316),(303,303),(388,378),(482,434)],[(196,447),(320,428),(445,404)]]
    U=[[(494,326),(506,372),(545,404),(610,406),(672,384),(706,344),(720,296)],[(474,331),(524,323)],[(690,299),(748,290)]]
    a=np.radians(np.linspace(0,360,49)); ex=np.c_[np.cos(a)*103,np.sin(a)*45]; r=np.radians(-7); D=[(ex@np.array([[np.cos(r),np.sin(r)],[-np.sin(r),np.cos(r)]])+[893,322]).tolist(),[(994,300),(975,262),(935,232),(885,220),(806,225)]]
    I=[[(1060,236),(1074,350)],[(1030,240),(1090,232)],[(1050,354),(1102,346)]]
    def rl(q,k=5): # rounded quad from 4 corner points
        q=np.array(q,float); out=[]
        for i in range(4): p,n0,n1=q[i],q[i-1],q[(i+1)%4]; d0=(n0-p); d1=(n1-p); r_=.32*min(np.linalg.norm(d0),np.linalg.norm(d1)); a0=p+d0/np.linalg.norm(d0)*r_; a1=p+d1/np.linalg.norm(d1)*r_; t=np.linspace(0,1,k)[:,None]; out.append((1-t)**2*a0+2*t*(1-t)*p+t*t*a1)
        out=np.vstack(out); return np.vstack([out,out[:1]]).tolist()
    E8=[rl([(1262,160),(1438,136),(1448,196),(1268,224)]),rl([(1268,224),(1456,196),(1466,268),(1276,298)])]; Z=[rl([(1497,112),(1678,86),(1692,232),(1510,258)])]
    ls=[[L(s) for s in g] for g in (A,U,D,I,E8,Z)]; w=.0046
    polys=[unary_union([LineString(resample(s,.0012)).buffer(w/2,cap_style='flat',join_style='round',quad_segs=5) for s in g]).buffer(.0004).buffer(-.0004) for g in ls]; pg=unary_union(polys)
    solid(o,'chrome',pg,lid_place(),.0036,.0012)
    # displacement badge on the right
    t=text('2.0 E',.0215,w=.17,gap=.12,wx=1.75); solid(o,'chrome',t,lid_place(.4500,.9020),.0032,.0009)
    # rings
    f=lid_place()
    for k in(-1.5,-.5,.5,1.5):
        a=np.linspace(0,2*np.pi,48,endpoint=False); P=f(np.c_[k*.0412+.0268*np.cos(a),.9205+.0268*np.sin(a)],0.); N=S.grad(lo,P); h=np.linspace(0,np.pi,6); prof=np.r_[np.c_[.0033*np.cos(h),.0008+.0034*np.sin(h)],[(-.0033,-.002),(.0033,-.002)]]; V,Nn,F=sweep(P,prof,up=N,closed=True); o.add('chrome',V,Nn,F)
    return o
def badges100():
    o=M(); f=lid_place()
    for t,y,h,wx in(('100',-.5050,.0290,1.35),('2.8 E',.4900,.0235,1.55)): solid(o,'chrome',text(t,h,w=.17,gap=.13,wx=wx),lid_place(y,.9080),.0034,.0010)
    for k in(-1.5,-.5,.5,1.5):      # the change of shape is nearly even here, so the rings stay round
        a=np.linspace(0,2*np.pi,48,endpoint=False); P=f(np.c_[k*.0412+.0268*np.cos(a),.9205+.0268*np.sin(a)],0.); N=S.grad(lo,P); h=np.linspace(0,np.pi,6); prof=np.r_[np.c_[.0033*np.cos(h),.0008+.0034*np.sin(h)],[(-.0033,-.002),(.0033,-.002)]]; V,Nn,F=sweep(P,prof,up=N,closed=True); o.add('chrome',V,Nn,F)
    return o
# ---- number plates ----
NUMBER='C4 1991' if C4 else 'B4 1993'
def plates():
    whole=M(); 
    def plate(c,ex,ey,ez,t):
        o=M(); at=c
        c,ex,ey,ez=[np.array(v,float) for v in(c,ex,ey,ez)]; f=lambda u,v,h:c+np.outer(u,ex)+np.outer(v,ey)+ez*h
        rcap(o,'black',(0,0),.5260,.1160,.0110,[(0,-.012),(0,-.0015),(.0010,-.0004),(.0040,-.0004)],f); rcap(o,'plate',(0,0),.5200,.1100,.0095,[(0,-.001),(.0001,.0009),(.0008,.0014),(.0030,.0014)],f)
        pl=lambda uv,h:c+np.outer(uv[:,0],ex)+np.outer(uv[:,1],ey)+ez*(.0014+h)
        r=Polygon(rrect(.5080,.0980,.0070,5)); solid(o,'ink',r.difference(Polygon(rrect(.5030,.0930,.0050,5))),pl,.0004)
        g=text(t,.0720,w=.150,gap=.16); from shapely import affinity as af; b=g.bounds; solid(o,'ink',af.translate(g,0,-(b[1]+b[3])/2),pl,.0006)
        whole.merge(keep(o,at))
    s=unit(np.array([.075,0,1.])) ; plate((3.5030,0,.7860),(0,1,0),(-.045,0,.999),(.999,0,.045),NUMBER); plate((-.9235,0,.4580 if C4 else .4640),(0,-1,0),(0.02,0,.9998),(-.9998,0,.02),NUMBER); return whole
# ---- wipers, washer jets, antenna ----
def wipers():
    o=M(); f=lambda x,y,h: (lambda P:P+S.grad(up,P)*np.reshape(np.broadcast_to(h,(len(P),)),(-1,1)))(top(up,np.c_[np.atleast_1d(x),np.atleast_1d(y)]))
    base=lambda y:np.interp(abs(y),[0,.23,.39,.52,.64,.70],[.3270,.3420,.3660,.4010,.4530,.4970])
    for yp,yj,L in((.105,.375,.50),(-.475,-.110,.50)):
        P0=np.array([base(yp)-.022,yp,.9400]); n=14; w=np.linspace(0,1,n); y=np.linspace(yp,yj,n); x=np.array([base(v) for v in y])+np.interp(w,[0,.12,.5,1],[-.014,.012,.032,.036]); Q=f(x,y,np.interp(w,[0,.15,.6,1],[.010,.020,.024,.0190])); Q[0]=P0+[.002,0,.011]
        q=smoothline(Q,.012); V,N,F=sweep(q,rrect(.0135,.0085,.003,2),up=(-.3,0,1),scale=np.interp(np.linspace(0,1,len(q)),[0,.25,1],[1.25,1.0,.62])); o.add('black',V,N,F)
        V,N,F=lathe([(0,.0155),(.0110,.0145),(.0145,.0100),(.0150,-.020)],unit(np.array([-.25,0,1.])),24); o.add('black',V+P0,N,F)
        y=np.linspace(yj-L/2,yj+L/2,24); x=np.array([base(v) for v in y])+.036-.006*np.abs(np.linspace(-1,1,24))**2; nb=S.grad(up,top(up,np.c_[x,y])); B=f(x,y,.0085); V,N,F=sweep(B,rrect(.0085,.0060,.0018,2),up=nb); o.add('black',V,N,F); V,N,F=sweep(f(x,y,.0032),rrect(.0024,.0062,.0008,1),up=nb); o.add('gap',V,N,F)
        # yokes: one long bridge and two short ones
        for a,b,hh,wd in((5,18,.0165,.0090),(2,8,.0115,.0078),(15,21,.0115,.0078)):
            s_=np.linspace(0,1,9); yy=np.interp(s_,[0,1],[y[a],y[b]]); xx=np.interp(yy,y,x); V,N,F=sweep(f(xx,yy,.0095+(hh-.0095)*np.sin(np.pi*s_)**.5),rrect(wd,.0045,.0015,1),up=S.grad(up,top(up,np.c_[xx,yy]))); o.add('black',V,N,F)
    for y in((-.150,.150) if C4 else (-.262,.262)):
        p=top(lo,np.array([[.1150 if C4 else .2060,y]]))[0]; P,F=rbox((.026,.017,.013),.0055,4); P,N,F=soft(P,F); o.add('black',P+p+[0,0,.0035],N,F)
    p=top(bd,np.array([[3.0350,-.6850]]))[0]; V,N,F=lathe([(0,.0220),(.0030,.0215),(.0042,.0190),(.0050,.0120),(.0105,.0060),(.0135,.0020),(.0140,-.006)],unit(np.array([.10,-.25,1.])),24); o.add('black',V+p,N,F); V,N,F=lathe([(0,.0330),(.0022,.0325),(.0026,.0300),(.0026,.0200)],unit(np.array([.10,-.25,1.])),16); o.add('chrome',V+p,N,F)
    return o
JOBS={'badges':badges,'plates':plates,'wipers':wipers}

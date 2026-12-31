# Cabin: seats, dashboard, steering wheel, door panels, roof lining.
# The order of dials and controls follows the owner's manual; shapes are made without photos, so they are approximate.
from curves import *
from trim import orient, rcap
from small import text, solid
from shape import C4, keep
from shapely.geometry import Polygon, LineString
from shapely import affinity as af
from shapely.ops import unary_union
A3=np.array
def rbx(o,mat,c,size,r=.012,n=4,R=None,bulge=0.):
    P,F=rbox(size,min(r,min(size)*.49),n,bulge); P,N,F=soft(P,F)
    if R is not None: P=P@R.T; N=N@R.T
    o.add(mat,P+A3(c),N,F)
def rot(ax,deg): from scipy.spatial.transform import Rotation as Q; return Q.from_rotvec(np.radians(deg)*unit(A3(ax,float))).as_matrix()
def se(n,e): a=np.linspace(0,2*np.pi,n,endpoint=False); c,s=np.cos(a),np.sin(a); return np.sign(c)*np.abs(c)**(2/e),np.sign(s)*np.abs(s)**(2/e)
def loft(o,mat,path,w,t,side=(0,1,0),n=32,e=4.,shift=None,cap=True):
    """closed superelliptic sections: width w along side, thickness t across; ends closed softly"""
    P=np.asarray(path,float); m=len(P); w=np.broadcast_to(w,(m,)); t=np.broadcast_to(t,(m,)); T=unit(np.gradient(P,axis=0)); sd=unit(A3(side,float)); nn=unit(np.cross(T,sd)); c,s=se(n,e)
    G=P[:,None]+sd*(c[None,:,None]*w[:,None,None]/2)+nn[:,None]*(s[None,:,None]*t[:,None,None]/2)
    if cap:
        def end(i,sg): return [ (G[i]-P[i])*k+P[i]+T[i]*sg*d for k,d in((.965,.004*8*t[i]),(.86,.0085*8*t[i]),(.60,.0118*8*t[i]),(.0,.0125*8*t[i]))]
        G=np.concatenate([np.stack(end(0,-1)[::-1]),G,np.stack(end(-1,1))],0)
    V,N,F=grid(G,closed_v=True); c0=G.mean(1,keepdims=True); 
    if ((G-c0).reshape(-1,3)*N).sum(1).mean()<0: N=-N; F=F[:,::-1]
    z=np.linalg.norm(N,axis=1)<.5
    if z.any(): N[z]=unit(V[z]-P.mean(0))
    o.add(mat,*orient(V,N,F))
def two(o,mat,G,toward):      # single sheet facing a point
    V,N,F=grid(G); s=np.sign(((A3(toward,float)-V)*N).sum(1).mean()); o.add(mat,*orient(V,N*s,F))
C0=(1.6,0,.85)
sm=lambda a,b,t: (lambda q:q*q*(3-2*q))(np.clip((np.asarray(t,float)-a)/(b-a),0,1))
box=lambda t,a,b,s: sm(a-s,a+s,t)*(1-sm(b-s,b+s,t))
YD=-.365                                              # the driver sits on the left
RR=lambda u,v,w,h,r,k=4: Polygon(rrect(w,h,r,k)+[u,v])
DISC=lambda u,v,r,n=32: Polygon(circ(r,n)+[u,v])
def plane(c,up_,ex=(0,1.,0)):
    """a working plane facing the passengers: u to the right as they see it, v up, h towards them"""
    ex=unit(A3(ex,float)); ez=unit(A3(up_,float)); en=np.cross(ez,ex); en=en if en[0]>0 else -en; c=A3(c,float)
    return lambda uv,h:c+np.outer(np.asarray(uv)[:,0],ex)+np.outer(np.asarray(uv)[:,1],ez)+en*np.reshape(h,(-1,1))
def flat(o,mat,poly,pl,h):                            # print: one thin layer without sides
    for g in (poly.geoms if hasattr(poly,'geoms') else [poly]):
        if g.is_empty: continue
        V,T=flat_poly(g.simplify(3e-5)); P=pl(V,h); n=unit(pl(V[:1],h+.01)-pl(V[:1],h)); o.add(mat,*orient(P,np.repeat(n,len(P),0),T))
def say(o,pl,t,u,v,hh,h,mat='mark',w=.15): flat(o,mat,af.translate(text(t,hh,w),u,v-hh/2),pl,h)
def spin(o,mat,prof,pl,u,v,h=0,seg=32,crease=32):      # turned part standing on a plane
    c=pl([[u,v]],h)[0]; ax=unit(pl([[u,v]],h+.01)[0]-c); V,N,F=lathe(prof,ax,seg,crease); o.add(mat,V+c,N,F)
# ---------- upholstery ----------
def shell(o,y0,path,front_,w,tf,tb,add,cloth,rows,r=.035,vs=None,flute=(),depth=.0045,gap=.020,seams=(),node='body'):
    """a cushion along a path: add(v,u) shapes its front, cloth(v) tells which strip gets the patterned cloth; flute = seams across it"""
    u=np.unique(np.round(np.r_[rows,[f+d for f in flute for d in(-gap,-.007,-.0025,0,.0025,.007,gap)]],6)); u=u[(u>=0)&(u<=1)]
    a=smoothline(np.asarray(path,float),.004); P=np.stack([np.interp(u,np.linspace(0,1,len(a)),a[:,k]) for k in(0,1)],1)
    T=unit(np.gradient(P,u,axis=0)); n=np.c_[-T[:,1],T[:,0]]; n*=np.sign((n*np.asarray(front_)).sum(1,keepdims=True))
    v=np.sin(np.linspace(-1,1,25)*np.pi/2) if vs is None else vs; v=np.unique(np.round(np.r_[v,[s*q+d for q in seams for s in(-1,1) for d in(-.022,-.008,0,.008,.022)]],6)); v=v[np.abs(v)<=1]; b=v[::-1][1:-1]
    rim=lambda q:np.clip(1-np.abs(q)**5,0,1)**.40
    W=np.interp(u,np.linspace(0,1,len(w)),w); Tf=np.interp(u,np.linspace(0,1,len(tf)),tf); Tb=np.interp(u,np.linspace(0,1,len(tb)),tb); G=[]
    def row(i,k,s,sh):
        hf=Tf[i]*rim(v)+add(v,u[i])*rim(v)**.5
        for q in seams: hf=hf-.0055*np.exp(-((np.abs(v)-q)*W[i]/2/.0035)**2)
        for f in flute: hf=hf-depth*np.exp(-((u[i]-f)/.0035)**2)*cloth(v)
        half=W[i]/2-s; Y=np.r_[v*half,b*half]+y0; D=np.r_[hf*k,-Tb[i]*rim(b)*k]; c=P[i]+T[i]*sh; return np.c_[c[0]+n[i,0]*D,Y,c[1]+n[i,1]*D]
    A=np.radians([90,72,54,36,18]); G=[row(0,max(np.cos(q),0.),r*(1-np.cos(q)),-r*np.sin(q)) for q in A]; m0=len(G); G+=[row(i,1,0,0) for i in range(len(u))]; m1=len(G); G+=[row(-1,max(np.cos(q),0.),r*(1-np.cos(q)),r*np.sin(q)) for q in A[::-1]]
    G=np.stack(G); V,N,F=grid(G,closed_v=True); c=G.mean(1,keepdims=True)
    if ((G-c).reshape(-1,3)*N).sum(1).mean()<0: N=-N
    z=np.linalg.norm(N,axis=1)<.5; N[z]=[0,0,1.]; nv=G.shape[1]; q=np.r_[v,np.full(len(b),9.)][F%nv]; q=np.where((q>8).any(1),9.,q.mean(1)); k=F//nv
    m=(cloth(np.clip(q,-1,1))>.5)&(q<8)&(k.min(1)>=m0-1)&(k.max(1)<=m1); o.add('cloth',*orient(V,N,F[m]),node); o.add('seat',*orient(V,N,F[~m]),node)
    return P,n
def seat(o,y):
    bol=lambda hh,a,b:lambda v,u:hh(u)*box(np.abs(v),a,b,.13); mid=lambda c:lambda v:(np.abs(v)<c)*1.
    # cushion and backrest: padded sides, cloth in the middle with seams across
    shell(o,y,[(1.055,.436),(1.12,.448),(1.24,.441),(1.38,.424),(1.505,.408)],(0,1),[.470,.505,.515,.505,.470],[.050,.062,.062,.058],[.060,.075,.075,.070],bol(lambda u:.030+.010*np.sin(np.pi*u),.80,.96),mid(.64),np.linspace(0,1,13),r=.040,flute=[.24,.42,.60,.78],seams=[.64],gap=.035)
    t=np.linspace(0,1,9); bx=1.500+np.interp(t,[0,.25,.6,1],[0,.060,.158,.262]); bz=.455+.600*t
    shell(o,y,np.c_[bx,bz],(-1,.35),[.455,.480,.505,.505,.480,.430,.375],[.050,.060,.058,.050,.040],[.055,.055,.050,.040,.032],bol(lambda u:.044*np.interp(u,[0,.2,.6,.85,1],[.5,.9,1,.45,.15]),.80,.97),mid(.62),np.linspace(0,1,17),r=.034,flute=[.16,.29,.42,.55,.68,.81],seams=[.62],gap=.030)
    # map pocket on the back
    d=unit(A3([.93,0,-.36])); c=A3([1.500+.150+.052,y,.455+.27]); pk=lambda uv,h:c+np.outer(np.asarray(uv)[:,0],[0,1.,0])+np.outer(np.asarray(uv)[:,1],unit(A3([.36,0,.93])))+d*np.reshape(h,(-1,1)); rcap(o,'seat',(0,0),.330,.240,.035,[(0,-.020),(.003,.001),(.012,.007),(.05,.010)],lambda u,v,h:pk(np.c_[u,v],h),6)
    for s in(-1,1):
        spin(o,'button',[(0,.010),(.012,.010),(.013,.008),(.014,-.01)],lambda uv,h,s=s:A3([1.747,y+s*.056,1.080])+np.outer(np.asarray(uv)[:,0],[0,1.,0])+A3([.22,0,.97])*h,0,0,0,20); V,N,F=sweep(A3([(1.742,y+s*.056,1.070),(1.768,y+s*.056,1.165)]),circ(.0055,12)); o.add('chrome',V,N,F)
    k=np.linspace(0,1,9); hp=np.c_[1.752+.036*k,1.128+.130*k]; shell(o,y,hp,(-1,.2),[.245,.268,.272,.262,.225],[.034,.044,.042,.030],[.034,.040,.036,.026],lambda v,u:0*v,mid(.70),k,r=.022,seams=[.70])
    # base, rails, height lever and backrest wheel
    rbx(o,'dash',(1.285,y,.350),(.430,.400,.085),.03)
    for s in(-1,1): V,N,F=sweep(A3([(1.02,y+s*.170,.318),(1.60,y+s*.170,.312)]),rrect(.034,.022,.004,2)); o.add('steel',V,N,F); rbx(o,'dash',(1.420,y+s*.262,.400),(.300,.020,.075),.010)
    s=1 if y>0 else -1; q=lambda uv,h:A3([1.500,y+s*.272,.420])+np.outer(np.asarray(uv)[:,0],[1.,0,0])+np.outer(np.asarray(uv)[:,1],[0,0,1.])+A3([0,s*1.,0])*np.reshape(h,(-1,1)); spin(o,'button',[(0,.026),(.030,.026),(.034,.022),(.035,.0)],q,0,0,0,24); solid(o,'button',RR(-.20,-.005,.110,.022,.008),q,.020,.005)
def seats1(): o=M(); seat(o,.365); return o
def seats():
    o=M(); two_=lambda v:((np.abs(v)>.16)&(np.abs(v)<.86))*1.; f=lambda hh:lambda v,u:hh*(box(np.abs(v),.93,1.2,.06)+.55*box(np.abs(v),-.2,.12,.05)); vs=np.unique(np.r_[np.sin(np.linspace(-1,1,33)*np.pi/2),np.linspace(-.9,.9,25)])
    shell(o,0,[(2.000,.420),(2.08,.432),(2.24,.418),(2.44,.395)],(0,1),[1.27,1.31,1.31,1.25],[.052,.066,.066,.060],[.09,.09,.08],f(.022),two_,np.linspace(0,1,11),r=.040,vs=vs,flute=[.25,.45,.65,.85],seams=[.16,.86],gap=.035)
    t=np.linspace(0,1,8); shell(o,0,np.c_[2.440+np.interp(t,[0,.3,1],[0,.055,.195]),.440+.480*t],(-1,.3),[1.27,1.30,1.29,1.25,1.19],[.058,.066,.060,.046],[.05,.05,.04],f(.030),two_,np.linspace(0,1,15),r=.032,vs=vs,flute=[.20,.36,.52,.68,.84],seams=[.16,.86],gap=.030)
    yy=np.linspace(-.700,.700,9); two(o,'carpet',np.stack([np.c_[np.full(9,a),yy*k,np.full(9,b)] for a,b,k in((2.440,.300,1.),(2.520,.600,1.),(2.655,.940,.97),(2.675,.962,.95))],0),(1.4,0,.8))
    k=np.linspace(0,1,7)
    for yc in(-.350,.350):
        shell(o,yc,np.c_[2.655+.026*k,.985+.095*k],(-1,.2),[.225,.248,.246,.205],[.030,.038,.026],[.028,.034,.024],lambda v,u:0*v,lambda v:(np.abs(v)<.70)*1.,k,r=.020,seams=[.70])
        for s in(-1,1): V,N,F=sweep(A3([(2.655,yc+s*.05,.930),(2.664,yc+s*.05,1.00)]),circ(.005,10)); o.add('chrome',V,N,F)
    # side bolsters, buckles, belts on the middle pillars
    for s in(-1,1): loft(o,'seat',smoothline(A3([(2.395,s*.640,.430),(2.425,s*.646,.560),(2.495,s*.642,.720),(2.575,s*.630,.860),(2.625,s*.616,.925)]),.05),.105,.140,e=3.2,n=20)
    for yc in(-.42,-.10,.10,.42): rbx(o,'button',(2.405,yc,.505),(.030,.026,.050),.006,3,rot((0,1,0),20)); rbx(o,'needle',(2.399,yc,.5305),(.016,.018,.006),.002,2,rot((0,1,0),20))
    for s in(-1,1):
        rbx(o,'button',(1.470,s*.108,.520),(.028,.024,.075),.006,3,rot((0,1,0),18)); rbx(o,'needle',(1.482,s*.108,.5585),(.018,.016,.006),.002,2,rot((0,1,0),18))
        V,N,F=sweep(A3([(1.600,s*.578,1.185),(1.575,s*.655,.900),(1.560,s*.690,.560),(1.545,s*.690,.330)]),rrect(.046,.0016,.0007,1),up=(0,-s,0)); o.add('belt',V,N,F); rbx(o,'dash',(1.602,s*.572,1.190),(.05,.018,.028),.006); rbx(o,'button',(1.574,s*.652,.880),(.055,.008,.030),.003,3)
    return o
# ---------- dashboard ----------
def vent(o,pl,u,v,w,h):
    solid(o,'button',RR(u,v,w+.012,h+.012,.010).difference(RR(u,v,w,h,.006)),pl,.0070,.0018); flat(o,'gap',RR(u,v,w,h,.006),pl,.0004)
    for k in np.linspace(-1,1,7)*(w/2-.010): flat(o,'dash',RR(u+k,v,.0016,h-.002,.0004,1),pl,.0016)
    n=max(3,int(round(h/.0115)))
    for k in range(n): z=v+(k-(n-1)/2)*h/n; solid(o,'button',RR(u,z,w-.002,.0034,.0012,2),pl,.0056,.0008)
    solid(o,'button',RR(u,v,.013,.015,.003,3),pl,.0110,.0020)
def button(o,pl,u,v,w,h,icon=None,mat='button',red=False,hh=.0085):
    solid(o,mat,RR(u,v,w,h,.0022,3),pl,hh,.0013)
    if icon is not None: flat(o,'needle' if red else 'mark',af.translate(icon,u,v),pl,hh+.0003)
L_=lambda ls,w=.0009: unary_union([LineString(l).buffer(w/2,quad_segs=3) for l in ls])
def ic(k):
    a=lambda cx,cy,r,p,q,n=12:[(cx+r*np.cos(t),cy+r*np.sin(t)) for t in np.radians(np.linspace(p,q,n))]
    if k=='hazard': t=lambda r:[(r*np.cos(np.radians(b)),r*np.sin(np.radians(b))-.001) for b in(90,210,330,90)]; return L_([t(.0068),t(.0034)],.0011)
    if k=='lamp': return L_([a(.001,0,.0042,-90,90),[(.001,-.0042),(.001,.0042)]]+[[(-.0015,y),(-.0062,y-.0008)] for y in(-.003,0,.003)])
    if k=='fog': return L_([a(.001,0,.0042,-90,90),[(.001,-.0042),(.001,.0042)],[(-.0035,-.0046),(-.0030,0),(-.0042,.0046)]]+[[(-.0012,y),(-.0062,y-.0008)] for y in(-.003,0,.003)])
    if k=='rear': return L_([[(-.0055,-.004),(.0055,-.004),(.0055,.004),(-.0055,.004),(-.0055,-.004)]]+[[(x,-.0022),(x+.0008,0),(x,.0022)] for x in(-.003,0,.003)])
    if k=='fan': return unary_union([af.rotate(af.scale(DISC(.0028,0,.0024,12),1,.55,origin=(.0028,0)),b,origin=(0,0)) for b in(30,120,210,300)])
    if k=='face': return L_([a(-.002,.0035,.0017,0,360),[(-.002,.0012),(-.002,-.0025),(.002,-.0025),(.002,-.0060)],[(.0062,.0005),(.0015,.0005)]])
    if k=='seat': return L_([[(-.003,.005),(-.0018,-.002),(.0040,-.002)],[(-.002,-.0045),(.004,-.0045)]],.0013)
def apart(m,node): r=M(); r.p={(node,mat):v for (_,mat),v in m.p.items()}; return r      # parts the page moves
def climate(o,pl):                                    # Audi 100: automatic air conditioning, a display between keys
    solid(o,'button',RR(0,.0165,.206,.058,.004),pl,.0040,.0010); flat(o,'screen',RR(0,.0290,.120,.0200,.002),pl,.0044); say(o,pl,'22',-.030,.0290,.0125,.0047,'lcd',.12); say(o,pl,'AUTO',.024,.0290,.0070,.0047,'lcd',.12)
    f_=lambda uv,h:pl(uv,np.asarray(h)+.0036)
    for u in(-.082,.082): button(o,f_,u,.0300,.030,.0165,L_([[(-.004,0),(.004,0)]]+[[(0,-.004),(0,.004)]]*(u>0),.0013),hh=.0060)
    for k,t in enumerate(('AUTO',None,None,None,None,'OFF')):
        u=(k-2.5)*.0335; button(o,f_,u,.0030,.0310,.0190,None if t else (ic('fan'),ic('face'),ic('rear'),ic('fan'))[k-1],hh=.0060)
        if t: say(o,f_,t.replace('OFF','0'),u,.0030,.0055,.0063)
def gauges(o,pl):                                     # Audi 100: oil temperature, volts, oil pressure
    solid(o,'button',RR(0,-.1130,.206,.062,.006),pl,.0050,.0014); p=lambda uv,h:pl(uv,np.asarray(h)+.0040)
    for u,t,v,red,mk in((-.066,'C',.42,.90,('50','150')),(0,'V',.62,None,('8','16')),(.066,'bar',.55,None,('0','5'))):
        v0=-.1130; solid(o,'button',DISC(u,v0,.0285,48).difference(DISC(u,v0,.0255,48)),p,.0050,.0012); flat(o,'face',DISC(u,v0,.0255,48),p,.0014); a=lambda k:np.radians(215-250*k)
        flat(o,'mark',unary_union([af.translate(af.rotate(RR(0,0,.0050,.0010,.0002,1),np.degrees(a(k)),origin=(0,0)),u+np.cos(a(k))*.0215,v0+np.sin(a(k))*.0215) for k in np.linspace(0,1,9)]),p,.0018)
        if red: r=a(np.linspace(red,1,8)); flat(o,'needle',LineString(np.c_[u+np.cos(r)*.0236,v0+np.sin(r)*.0236]).buffer(.0008),p,.0020)
        for k,m in zip((0,1),mk): say(o,p,m,u+(-.0105 if k==0 else .0105),v0-.0135,.0045,.0018)
        if t!='bar': say(o,p,t,u,v0+.0075,.0050,.0018)
        n=a(v); solid(o,'needle',af.translate(af.rotate(Polygon([(-.004,-.0009),(.0195,-.0004),(.0195,.0004),(-.004,.0009)]),np.degrees(n),origin=(0,0)),u,v0),p,.0036,.0003); spin(o,'button',[(0,.0056),(.0034,.0056),(.0040,.0048),(.0040,.002)],p,u,v0,0,20)
def dash():
    o=M()
    # padded top, a recessed strip and the lower half with the glove box
    pr=A3([(.470,.905),(.560,.930),(.680,.941),(.800,.944),(.868,.938),(.905,.921),(.921,.894),(.918,.866),(.905,.846)]); q=smoothline(pr,.016); lw=smoothline(A3([(.898,.806),(.921,.796),(.934,.770),(.940,.720),(.938,.660),(.925,.605),(.895,.560),(.840,.525),(.740,.490)]),.018)
    prof=np.vstack([q,[(.889,.842),(.885,.834),(.885,.818),(.888,.809)],lw]); y=np.r_[np.linspace(-.705,-.60,6),np.linspace(-.56,.56,29),np.linspace(.60,.705,6)]
    off=lambda v:-.050*sm(.52,.70,abs(v)); back=lambda v:-.045*C4*box(v,YD-.262,YD+.262,.012)*sm(.780,.830,prof[:,1])*sm(.80,.86,prof[:,0])      # keeps clear of the instruments
    G=np.stack([np.c_[prof[:,0]+back(v)+off(v)*np.interp(prof[:,0],[.47,.9],[0,1]),np.full(len(prof),v),prof[:,1]-.004*abs(v)] for v in y],1); two(o,'dash',G,(1.4,0,1.2))
    for v in(-.705,.705): i=0 if v<0 else -1; g=G[:,i]; c=g.mean(0); V=np.vstack([g,c]); n=len(g); F=np.array([(k,k+1,n) for k in range(n-1)]); o.add('dash',*orient(V,np.tile([0,np.sign(v),0],(n+1,1)),F))
    ps=plane((.8885,.395,.826),(-.02,0,1.)); solid(o,'wood' if C4 else 'strip',RR(0,0,.400,.026 if C4 else .019,.005),ps,.0030,.0008)
    # demister slot along the windscreen
    pt=lambda uv,h:np.c_[np.full(len(uv),.545)+uv[:,1],uv[:,0],np.full(len(uv),.9270+h)+.22*uv[:,1]]; flat(o,'gap',unary_union([RR(k,0,.020,.012,.003,2) for k in np.arange(-.52,.53,.026)]),pt,.0012)
    whole,o=o,M()          # the instruments stay round when the car changes its shape
    # instrument hood: one wide opening for the dials and the two columns of switches
    outline=af.translate(Polygon(rrect(.530,.168,.030,8)).union(Polygon(np.vstack([[(-.265,-.02)],[(.265*np.cos(a)*1.0,.030+.066*np.sin(a)**.55) for a in np.linspace(np.pi,0,41)],[(.265,-.02)]]))),0,0); outline=outline.buffer(-.012).buffer(.012)
    ring=lambda d:resample(np.array(outline.buffer(d,quad_segs=8).exterior.coords)[:-1],.0085,True)
    base=resample(np.array(outline.exterior.coords)[:-1],.0100,True); m=len(base); nr=unit(np.roll(base,-1,0)-np.roll(base,1,0)); nr=np.c_[nr[:,1],-nr[:,0]]; nr*=np.sign((nr*base).sum())
    zc=.8960; lean=lambda v:.26*v        # the upper lip reaches further back than the lower one
    def hoop(x,d,k=1.): p=base+nr*d; return np.c_[x+lean(p[:,1])*k,YD+p[:,0],zc+p[:,1]]
    rows=[]
    for x,k in((.700,0),(.780,.35),(.860,.75),(.930,1),(.965,1)): h=hoop(x,.0,k); top_=h[:,2]>zc; f=np.interp(x,[.70,.80,.90,.965],[-.050,-.018,-.004,0]); h[:,2]+=np.where(top_,f*(h[:,2]-zc)/.10,0); rows.append(h)
    rows+=[hoop(.9790,-.0008),hoop(.9850,-.0035),hoop(.9870,-.0075),hoop(.9850,-.0115),hoop(.9780,-.0140),hoop(.9500,-.0165),hoop(.9230,-.0185)]; V,N,F=grid(np.stack(rows),closed_v=True); mid_=A3([0,YD,zc]); s=np.sign((((V-mid_)*[0,1,1]*N).sum(1))[:3*m].mean()); o.add('dash',*orient(V,N*s,F))
    # dials
    pl=plane((.9290,YD,zc),(.26,0,1.)); inner=Polygon(base-nr*.0100); flat(o,'button',inner,pl,0); glass_=RR(0,.004,.412,.132,.022,6); solid(o,'ink',glass_,pl,.0014,.0004); ang=lambda a0,a1,k:np.radians(a0+(a1-a0)*k)
    def dial(u,v,r,val,a0,a1,major,minor,labels,hh,rl=.66,red=None,nw=.0016,moves=None):
        solid(o,'button',DISC(u,v,r+.0035,64).difference(DISC(u,v,r,64)),pl,.0046,.0010); flat(o,'face',DISC(u,v,r,64),pl,.0017)
        tick=lambda k,L,w:af.translate(af.rotate(RR(0,0,L,w,w*.2,1),np.degrees(ang(a0,a1,k)),origin=(0,0)),u+np.cos(ang(a0,a1,k))*(r-.003-L/2),v+np.sin(ang(a0,a1,k))*(r-.003-L/2))
        flat(o,'mark',unary_union([tick(k,r*.17,r*.028) for k in np.linspace(0,1,major)]+[tick(k,r*.10,r*.014) for k in np.linspace(0,1,minor)]),pl,.0021)
        if red: a=ang(a0,a1,np.linspace(red,1,16)); flat(o,'needle',LineString(np.c_[u+np.cos(a)*(r-.0025),v+np.sin(a)*(r-.0025)]).buffer(.0011),pl,.0024)
        for k,t in labels: a=ang(a0,a1,k); say(o,pl,t,u+np.cos(a)*r*rl,v+np.sin(a)*r*rl,hh,.0021)
        a=ang(a0,a1,val); q_=M() if moves else o; solid(q_,'needle',af.translate(af.rotate(Polygon([(-r*.16,-nw*.6),(r*.84,-nw*.28),(r*.84,nw*.28),(-r*.16,nw*.6)]),np.degrees(a),origin=(0,0)),u,v),pl,.0044,.0003); spin(o,'button',[(0,.0066),(r*.10,.0066),(r*.125,.0056),(r*.13,.002)],pl,u,v,0,24)
        if moves: o.merge(apart(q_,moves))
    dial(-.0720,.008,.0520,0,222,-42,8,36,[(k/7,str(k)) for k in range(8)],.0078,.69,red=6.2/7,moves='rev'); dial(.0720,.008,.0520,0,222,-42,13 if C4 else 12,25 if C4 else 23,[(k/12,str(k*20)) for k in range(13)] if C4 else [(k/11,str(k*20)) for k in range(12)],.0056 if C4 else .0058,.67,moves='speed')
    dial(-.1640,-.006,.0255,.50,215,55,3,7,[(0,'C'),(1,'H')],.0056,.55,red=.88,nw=.0013); dial(.1640,-.006,.0255,.66,125,-35,3,9,[(0,'0'),(.5,'1/2'),(1,'1')],.0050,.50,nw=.0013)
    say(o,pl,'1/min x1000',-.0720,-.0100,.0034,.0021); say(o,pl,'km/h',.0720,-.0100,.0044,.0021)
    solid(o,'button',RR(-.0720,-.0270,.0260,.0100,.0015,2),pl,.0026); say(o,pl,'10:09',-.0720,-.0270,.0062,.0030,'lcd',.13)
    solid(o,'button',RR(.0720,-.0270,.0300,.0085,.0012,2),pl,.0026); say(o,pl,'086 240' if C4 else '124 580',.0720,-.0270,.0048,.0030)
    for k in range(7): flat(o,'face',RR(-.036+k*.012,-.0560,.0095,.0070,.001,1),pl,.0021)
    flat(o,'needle',RR(-.024,-.0560,.0050,.0030,.0008,2),pl,.0024); flat(o,'needle',DISC(.012,-.0560,.0021,14).difference(DISC(.012,-.0560,.0013,14)),pl,.0024); spin(o,'button',[(0,.010),(.0026,.010),(.003,.009),(.003,.001)],pl,.116,-.052,0,14); spin(o,'button',[(0,.010),(.0026,.010),(.003,.009),(.003,.001)],pl,-.116,-.052,0,14)
    # switch columns: lights on the left, rear window and heated seats on the right
    for s,icons in((-1,('lamp','fog','fog')),(1,('rear','seat','seat'))):
        for k,i in enumerate(icons): button(o,pl,s*.2265,.036-k*.031,.026,.028,ic(i),hh=.0075)
    whole.merge(keep(o,A3([.9290,YD,zc]))); o=M()
    # centre console, turned slightly to the driver
    ex=rot((0,0,1),-9)@A3([0,1.,0]); pc=plane((1.0000,.040,.7360),(-.13,0,1.),ex); solid(o,'dash',RR(0,0,.246,.330,.020,6),lambda uv,h:pc(uv,h-.110),.112,.006); solid(o,'button',RR(0,-.002,.214,.302,.010),pc,.0034,.0008); pc_=lambda uv,h:pc(uv,np.asarray(h)+.0030)
    for u in(-.054,.054): vent(o,pc_,u,.112,.090,.048)
    for k,(i,r) in enumerate((('rear',0),('seat',0),('hazard',1),('seat',0),('fog',0))): button(o,pc_,(k-2)*.0405,.064,.037,.021,ic(i) if k in(0,2) else None,red=bool(r),hh=.0065)
    if C4: climate(o,pc_)
    else: flat(o,'face',RR(0,.0165,.204,.062,.004),pc_,.0010)      # heater: fan, temperature, direction of the air
    for n_,(u,lab) in enumerate(((-.066,'fan'),(0,'t'),(.066,'face'))[:0 if C4 else 3]):
        v=.0155; spin(o,'button',[(0,.0190),(.0135,.0190),(.0155,.0175),(.0165,.0030),(.0205,.0020),(.0205,0)],pc_,u,v,.0008,40); solid(o,'button',RR(u,v,.0062,.0300,.0024,3),pc_,.0235,.0014); flat(o,'mark',RR(u,v+.0110,.0013,.0070,.0004,1),pc_,.0238)
        A=np.radians(np.linspace(220,-40,5 if n_!=1 else 11)); R_=.0252
        if lab=='fan': [say(o,pc_,str(k),u+np.cos(a)*R_,v+np.sin(a)*R_,.0042,.0013) for k,a in enumerate(A)]; flat(o,'mark',af.translate(ic('fan'),u,v-.0245),pc_,.0013)
        elif lab=='t':
            for k,a in enumerate(A): flat(o,'needle' if k>5 else 'cold',DISC(u+np.cos(a)*R_,v+np.sin(a)*R_,.0009+.00012*abs(k-5),10),pc_,.0013)
        else:
            for a in A: flat(o,'mark',DISC(u+np.cos(a)*R_,v+np.sin(a)*R_,.0011,10),pc_,.0013)
            flat(o,'mark',af.translate(ic('face'),u,v-.0245),pc_,.0013)
    # radio with cassette
    r0=-.0480; solid(o,'ink',RR(0,r0,.186,.054,.003),pc_,.0060,.0010); flat(o,'screen',RR(.004,r0+.0135,.080,.0170,.0015),pc_,.0063); say(o,pc_,'101.7',.004,r0+.0135,.0088,.0066,'lcd',.12); solid(o,'button',RR(.004,r0-.0020,.104,.0085,.001,2),pc_,.0068,.0004); flat(o,'gap',RR(.004,r0-.0020,.098,.0050,.0008,2),pc_,.0071)
    for u in(-.074,.076): spin(o,'button',[(0,.0150),(.0082,.0150),(.0094,.0138),(.0098,.0)],pc_,u,r0+.010,.0058,28); flat(o,'mark',RR(u,r0+.0160,.0010,.0045,.0003,1),pc_,.0211)
    for k in range(6): button(o,pc_,-.0390+k*.0172,r0-.0165,.0150,.0085,None,hh=.0080); say(o,pc_,str(k+1),-.0390+k*.0172,r0-.0165,.0042,.0083)
    for u in(-.074,.076): button(o,pc_,u,r0-.0165,.0190,.0085,None,hh=.0080)
    # ashtray and lighter
    if C4: gauges(o,pc_)
    else: solid(o,'button',RR(-.022,-.1130,.142,.054,.006),pc_,.0060,.0018); solid(o,'dash',RR(-.022,-.0950,.050,.0080,.003),pc_,.0100,.0016); spin(o,'button',[(0,.012),(.0085,.012),(.0100,.0100),(.0104,.004),(.0135,.0035),(.0140,0)],pc_,.078,-.1130,0,28); flat(o,'mark',af.translate(L_([[(-.0030,-.003),(-.0010,.0035)],[(.0010,-.003),(.0030,.0035)]]),.078,-.1130),pc_,.0123)
    whole.merge(keep(o,A3([1.,.04,.736]))); o=whole
    # glove box, side vents, ignition, lower cover by the driver's knees
    pg=plane((.9400,.400,.6990),(.015,0,1.)); solid(o,'gap',RR(0,-.002,.400,.170,.018),pg,.0010); solid(o,'dash',RR(0,-.002,.393,.163,.016,6),pg,.0080,.0035); solid(o,'button',RR(-.02,.058,.078,.022,.005),pg,.0130,.0024); spin(o,'chrome',[(0,.0010),(.0050,.0010),(.0056,0)],pg,.004,.058,.0130,18)
    for yy in(-.655,.648): vent(o,plane((.8930,yy,.884),(.06,0,1.),(-.32 if yy>0 else .32,1.,0)),0,0,.074,.044)
    pk=plane((.9400,YD,.6900),(.015,0,1.)); solid(o,'gap',RR(0,-.010,.420,.150,.018),pk,.0008); solid(o,'dash',RR(0,-.010,.414,.144,.016,6),pk,.0065,.0030); solid(o,'button',RR(-.150,.030,.060,.016,.005),pk,.0110,.002)
    whole,o=o,M()
    # steering wheel with four spokes: a part of its own, the page turns it
    w_=M(); cw=A3([1.1080,YD,.8000]); ax=unit(A3([.900,0,.436])); e1=A3([0,1.,0]); e2=np.cross(ax,e1); e2=e2 if e2[2]>0 else -e2; pw=lambda uv,h:cw+np.outer(np.asarray(uv)[:,0],e1)+np.outer(np.asarray(uv)[:,1],e2)+ax*np.reshape(h,(-1,1))
    t=np.linspace(0,2*np.pi,96,endpoint=False); V,N,F=sweep(pw(np.c_[np.cos(t),np.sin(t)]*.1880,.0),circ(.0138,16,.0155),up=ax,closed=True); w_.add('wheelrim',V,N,F)
    hub=Polygon([(-.098,.052),(.098,.052),(.082,-.050),(.050,-.078),(-.050,-.078),(-.082,-.050)]).buffer(.016,quad_segs=8)
    def dome(d): return np.array([hub.buffer(-d,quad_segs=8).exterior.interpolate(a,normalized=True).coords[0] for a in np.linspace(0,1,90,endpoint=False)])
    V,N,F=grid(np.stack([pw(dome(d),h) for d,h in((0,-.050),(0,-.022),(.0012,-.0165),(.004,-.0125),(.009,-.0095),(.018,-.0070),(.034,-.0050),(.050,-.0042))]),closed_v=True); N*=np.sign((N@ax).mean()); w_.add('wheelrim',*orient(V,N,F)); flat(w_,'wheelrim',Polygon(dome(.050)),pw,-.0042)
    g=hub.buffer(-.0125); flat(w_,'gap',g.difference(g.buffer(-.0012)),pw,-.0078)
    for sx in(-1,1):
        for (u0,v0),(u1,v1),w0,w1 in(((.090,.012),(.180,.030),.060,.036),((.058,-.062),(.112,-.146),.050,.032)):
            k=np.linspace(0,1,7)[:,None]; p=A3([sx*u0,v0])*(1-k)+A3([sx*u1,v1])*k; pp=pw(p,0)-ax*(.026*(1-sm(0,1,k))+.002); d=unit(A3([sx*(u1-u0),v1-v0])); side_=e1*-d[1]+e2*d[0]; loft(w_,'wheelrim',pp,np.linspace(w0,w1,7),np.linspace(.024,.018,7),side=side_,n=28,e=3.2,cap=False)
    for k in(-1.5,-.5,.5,1.5): a2=np.linspace(0,2*np.pi,32,endpoint=False); V,N,F=sweep(pw(np.c_[k*.0165+.0106*np.cos(a2),-.010+.0106*np.sin(a2)],-.0034),circ(.0012,8),up=ax,closed=True); w_.add('chrome',V,N,F)
    o.merge(apart(w_,'steer'))
    V,N,F=lathe([(.060,-.060),(.056,-.090),(.050,-.100),(.050,-.260)],ax,40); o.add('dash',V+cw,N,F); V,N,F=lathe([(.0,-.045),(.050,-.045),(.060,-.060)],ax,40); o.add('button',V+cw,N,F)
    for sy,dz in((-1,.004),(1,.010)): p=smoothline(A3([cw-ax*.082+[0,sy*.040,0],cw-ax*.074+[0,sy*.090,dz],cw-ax*.066+[0,sy*.172,dz*2.2]]),.012); V,N,F=sweep(p,rrect(.020,.010,.004,3),up=ax,scale=np.interp(np.linspace(0,1,len(p)),[0,.6,.9,1],[.65,.85,1.1,.9])); o.add('button',V,N,F)
    whole.merge(keep(o,cw)); o=whole
    kl=lambda uv,h:cw-ax*.150+e1*.050+np.outer(np.asarray(uv)[:,0],ax)+np.outer(np.asarray(uv)[:,1],e2)+e1*np.reshape(h,(-1,1)); spin(o,'steel',[(0,.020),(.013,.020),(.015,.018),(.015,-.01)],kl,0,-.020,0,24); solid(o,'button',RR(0,-.020,.018,.030,.006),kl,.056,.004)
    for y_,w in((-.225,.048),(-.350,.062),(-.480,.062)):
        rbx(o,'button',(.655,y_,.385 if w>.05 else .365),(.016,w,.060 if w>.05 else .120),.005,3,rot((0,1,0),-32)); V,N,F=sweep(A3([(.640,y_,.40),(.585,y_,.56)]),rrect(.016,.008,.002,1)); o.add('steel',V,N,F)
    return o
def tunnel():
    o=M()
    # console between the seats
    x=np.array([.84,.93,1.05,1.20,1.36,1.52,1.66,1.70]); z=np.array([.590,.560,.505,.482,.474,.470,.462,.430]); prof=lambda x,zt:np.c_[np.full(13,x),[-.112,-.106,-.100,-.096,-.088,-.076,0,.076,.088,.096,.100,.106,.112],[.290,.400,zt-.040,zt-.012,zt-.002,zt,zt,zt,zt-.002,zt-.012,zt-.040,.400,.290]]; two(o,'dash',np.stack([prof(a,b) for a,b in zip(x,z)],0),(1.2,0,1.2)); two(o,'dash',np.stack([prof(1.70,.430),prof(1.712,.31)],0),(2.4,0,.6))
    top_=lambda x0,z0:lambda uv,h:A3([x0,0,z0])+np.outer(np.asarray(uv)[:,1],[-1.,0,.06])+np.outer(np.asarray(uv)[:,0],[0,1.,0])+A3([0,0,1.])*np.reshape(h,(-1,1))
    # gear lever: pleated boot, knob with the pattern of the gears
    b=[(1.100,.066,.4990),(1.100,.062,.5060),(1.097,.050,.5180),(1.096,.053,.5230),(1.092,.040,.5380),(1.091,.043,.5430),(1.087,.030,.5600),(1.086,.033,.5650),(1.081,.020,.5850),(1.078,.013,.5960)]; t=np.linspace(0,2*np.pi,36,endpoint=False); V,N,F=grid(np.stack([np.c_[c_+r*1.15*np.cos(t),r*np.sin(t),np.full(36,zz)] for c_,r,zz in b],0),closed_v=True); s=np.sign((N[:,1]*V[:,1]).mean()); o.add('wheelrim',*orient(V,N*s,F)); solid(o,'button',RR(0,0,.150,.176,.030,6).difference(af.scale(DISC(0,0,.058,40),1,1.15)),top_(1.100,.4925),.0065,.002)
    V,N,F=sweep(A3([(1.080,0,.585),(1.070,0,.662)]),circ(.0062,14)); o.add('steel',V,N,F); loft(o,'wheelrim',A3([(1.0705,0,.650),(1.069,0,.665),(1.067,0,.685),(1.065,0,.705),(1.064,0,.716)]),[.024,.032,.043,.047,.044],[.024,.032,.043,.047,.044],n=28,e=2.4)
    kp=lambda uv,h:A3([1.0640,0,.7210])+np.outer(np.asarray(uv)[:,0],[0,1.,0])+np.outer(np.asarray(uv)[:,1],[-.99,0,-.09])+A3([-.09,0,.99])*np.reshape(h,(-1,1)); spin(o,'button',[(0,.0022),(.0150,.0018),(.0172,.0006),(.0180,-.004)],kp,0,0,0,32); flat(o,'mark',L_([[(-.0066,-.0042),(-.0066,.0042)],[(0,-.0042),(0,.0042)],[(.0066,-.0042),(.0066,.0042)],[(-.0066,0),(.0066,0)]],.0008),kp,.0026)
    for t_,u,v in(('1',-.0066,.0076),('3',0,.0076),('5',.0066,.0076),('2',-.0066,-.0076),('4',0,-.0076),('R',.0066,-.0076)): say(o,kp,t_,u,v,.0038,.0026)
    # tray, handbrake with its boot
    tr_=top_(1.255,.4785); solid(o,'button',RR(0,0,.140,.090,.014,5).difference(RR(0,0,.128,.078,.010,5)),tr_,.0060,.002); flat(o,'gap',RR(0,0,.128,.078,.010,5),tr_,.0030)
    p=smoothline(A3([(1.560,.022,.476),(1.500,.022,.512),(1.420,.022,.538),(1.335,.022,.552)]),.012); V,N,F=sweep(p,circ(.0135,18,.0150),up=(0,0,1.),scale=np.interp(np.linspace(0,1,len(p)),[0,.4,.5,.95,1],[.8,.85,1.05,1.0,.85])); o.add('wheelrim',V,N,F); V,N,F=sweep(A3([(1.336,.022,.552),(1.322,.022,.5535)]),circ(.0065,16)); o.add('button',V,N,F)
    solid(o,'button',RR(.022,0,.060,.200,.018,5),top_(1.500,.4690),.0060,.002); loft(o,'wheelrim',A3([(1.575,.022,.470),(1.545,.022,.484),(1.505,.022,.505)]),[.052,.046,.034],[.050,.044,.034],n=20,e=2.6)
    solid(o,'button',RR(0,0,.110,.060,.008),top_(1.655,.4630),.0050,.002)
    if C4: solid(o,'wood',RR(0,0,.166,.192,.014,5).difference(RR(0,0,.146,.172,.030,6)),top_(1.100,.4925),.0078,.0012); rbx(o,'seat',(1.640,0,.640),(.290,.135,.062),.026,6); rbx(o,'dash',(1.735,0,.555),(.050,.060,.150),.014)      # wood round the lever, armrest
    # carpet, mats, firewall
    xs=np.array([.44,.50,.58,.70,1.00,1.60,1.95,2.02,2.45]); zf=np.array([.700,.560,.420,.318,.300,.300,.300,.330,.360]); y=np.linspace(-.790,.790,12); two(o,'carpet',np.stack([np.c_[np.full(12,a),y,np.full(12,b)] for a,b in zip(xs,zf)],0),(1.4,0,1.2)); two(o,'under',np.stack([np.c_[np.full(12,.440),y/.790*h,np.full(12,b)] for b,h in((.60,.755),(.78,.735),(.875,.670),(.893,.640))],0),(1.4,0,.8)); y7=np.linspace(-.695,.695,9); two(o,'under',np.stack([np.c_[np.full(9,a),y7,np.full(9,b)-.012*np.abs(y7/.695)**3] for a,b in((.500,.893),(.300,.880),(.020,.858))],0),(1.4,0,1.5))
    fl=lambda uv,h:np.c_[np.asarray(uv)[:,1],np.asarray(uv)[:,0],np.full(len(uv),.300)+h]
    for s in(-1,1): solid(o,'mat',RR(s*.400,.880,.430,.350,.040,6),fl,.007,.003); solid(o,'mat',RR(s*.390,1.840,.440,.220,.040,6),fl,.007,.003)
    return o
# ---------- doors ----------
def doors():
    o=M(); yi=lambda x,z:yb_(x,z)-.066
    for x0,x1,frontd in((.475,1.500,True),(1.525,2.330,False)):
        xi0,xi1=x0+(.430 if frontd else .070),x1-.085; xa0,xa1=(x0+.600,x1-.110) if frontd else (x0+.130,x1-.190)          # cloth insert, armrest
        x=np.unique(np.round(np.r_[np.linspace(x0,x1,28),[a+d for a in(xi0,xi1) for d in(-.006,0,.006)],[a+d for a in(xa0,xa1) for d in(-.045,-.03,-.018,-.008,.004,.018)]],5)); zs=np.unique(np.round(np.r_[.300,.340,.400,.440,.470,.474,.480,.520,.555,np.linspace(.585,.665,13),.684,.690,.696,.74,.79,.844,.850,.856,.87,.885,.90,.915,.930,.942,.950],5))
        def add(x,z):
            a=-.010*(1-sm(.30,.34,z))+.020*box(z,.330,.470,.004)*box(x,x0+.06,x1-.12,.012)*1.0+.006*sm(.476,.52,z)                    # map pocket
            a=a+.052*box(x,xa0,xa1,.030)*sm(.580,.622,z)*(1-sm(.634,.668,z))+.010*sm(.52,.60,z)*(1-sm(.655,.690,z))                    # armrest
            a=a-.0035*box(z,.690,.850,.0035)*box(x,xi0,xi1,.004)+.016*sm(.852,.895,z)-.006*sm(.925,.945,z); return a
        X,Z=np.meshgrid(x,zs,indexing='ij'); A=add(X,Z); bl=belt(x)[:,None]; Zt=np.where(Z>.9,Z+(bl-.9475)*(Z-.9)/.05,Z); G=np.stack([X,yi(x,.70)[:,None]-A,Zt],2)
        last=G[:,-1:].copy(); last[:,:,1]+=.050; last[:,:,2]+=.002; G=np.concatenate([G,last],1); V,N,F=grid(G); N*=-np.sign(N[:,1].mean()) if N[:,1].mean()>0 else 1.; c=V[F].mean(1); ins=(c[:,0]>xi0)&(c[:,0]<xi1)&(c[:,2]>.690)&(c[:,2]<.850)
        o.add('cloth',*orient(V,N,F[ins])); low=(c[:,2]<.335)&~ins; o.add('carpet',*orient(V,N,F[low])); o.add('dash',*orient(V,N,F[~ins&~low]))
        f=lambda uv,h:np.c_[np.asarray(uv)[:,0],yi(np.asarray(uv)[:,0],.70)-add(np.asarray(uv)[:,0],np.asarray(uv)[:,1])-np.ravel(h),np.asarray(uv)[:,1]]; at=lambda u,v:(lambda b:lambda uv,h:np.c_[b[0]+np.asarray(uv)[:,0],np.full(len(uv),b[1])-np.ravel(h),b[2]+np.asarray(uv)[:,1]])(f([[u,v]],0)[0])
        # inner handle in its cup
        hx=x0+(.560 if frontd else .170); p=at(hx,.772); solid(o,'button',RR(0,0,.128,.050,.014,5),p,.0050,.002); flat(o,'gap',RR(.004,0,.106,.034,.010,5),p,.0053); solid(o,'handle',RR(-.004,.002,.090,.017,.006,4),p,.0170,.0040)
        # window winder, or switches for electric windows
        if C4:
            for k in range(2 if frontd else 1): p=at((xa0+.060 if frontd else xa0+.05)+k*.044,.700); solid(o,'button',RR(0,0,.040,.026,.004),p,.0050,.0014); solid(o,'handle',RR(0,0,.030,.017,.003),p,.0085,.0022)
            g=lambda uv,h,f=f:f(uv,np.asarray(h)); w0,w1=xi0+.02,xi1-.01; q=Polygon(rrect(w1-w0,.021,.004,4)+[(w0+w1)/2,.8650]).segmentize(.02); solid(o,'wood',q,g,.0040,.0010)
        else:
            wx=(xa0+.045 if frontd else xa0+.05); p=at(wx,.560); spin(o,'button',[(0,.020),(.013,.020),(.018,.016),(.024,.004),(.026,0)],p,0,0,0,28); arm=af.rotate(RR(.045,0,.105,.019,.0095,6),28,origin=(0,0)); solid(o,'button',arm,lambda uv,h,p=p:p(uv,np.asarray(h)+.016),.009,.003); e=A3([.088*np.cos(np.radians(28)),.088*np.sin(np.radians(28))]); spin(o,'button',[(0,.030),(.009,.030),(.0115,.027),(.010,.002),(.009,0)],p,e[0],e[1],.024,20)
        # lock pin
        zz=belt(np.array([x1-.10]))[0]; c=A3([x1-.10,float(yi(np.array([x1-.10]),.70)[0])-.004,zz]); V,N,F=lathe([(0,.034),(.0036,.034),(.0046,.031),(.0040,.0),(.0075,.0),(.0080,-.004)],(0,0,1.),18); o.add('button',V+c,N,F)
        if frontd:                                    # loudspeaker, mirror adjuster
            p=at(x0+.490,.575); solid(o,'button',RR(0,0,.150,.150,.022,6),p,.0070,.003); hol=unary_union([RR(0,k*.0125,.122,.0050,.002,2) for k in range(-5,6)]); flat(o,'gap',hol,p,.0073)
            p=at(x0+.500,.880); spin(o,'button',[(0,.018),(.006,.018),(.0075,.015),(.0065,.006),(.015,.003),(.017,0)],p,0,0,0,24)
    return o
def sides():
    o=M(); y=lambda x:yb_(x,.70)-.066
    # B pillar foot and the panel beside the rear seat
    zz=np.array([.290,.40,.60,.80,.90,.965]); xs=np.array([1.462,1.470,1.545,1.555]); d=np.array([0,.034,.034,0]); two(o,'dash',np.stack([np.c_[np.full(6,x),np.full(6,y(x)+.004-dd)-.02*(zz>.95),zz] for x,dd in zip(xs,d)],0),(1.5,0,.7))
    xs=np.array([2.250,2.325,2.360,2.450,2.600,2.800,2.960]); q=np.array([.700,.690,.660,.652,.645,.640,.620]); zz=np.array([.290,.420,.560,.750,.900,.955,.992]); two(o,'dash',np.stack([np.c_[np.full(7,x),np.minimum(w+np.array([0,0,0,.004,.012,.022,.040]),y(x)+.03),zz+(zz>.94)*(belt(x)-.985)] for x,w in zip(xs,q)],0),(1.8,0,.8))
    # the rear wheel housing reaches into the cabin: cover it
    from wheels import liners
    for (n_,m_),l in liners().p.items():
        for V,N,F in l:
            F=F[(V[F][:,:,0]>1.9).all(1)]
            if len(F): away=vnormals(V,F); c=A3([2.612,.80,.302]); away*=np.sign(((V-c)*away).sum(1,keepdims=True)); i,g=np.unique(F,return_inverse=True); o.add('seat',*orient((V+away*.006)[i],away[i],g.reshape(-1,3)))
    return o
yb_=lambda x,z: S.W(x)+S.S(z)
def upper():
    o=M(); 
    # headliner
    xs=np.linspace(1.030,2.360,24); k=np.linspace(-1,1,25); G=[]
    for x in xs: ye=np.interp(x,[1.03,1.12,1.3,1.67,2.0,2.2,2.36],[.470,.490,.480,.474,.466,.474,.480]); y=ye*k; P=top(up,np.c_[np.full(25,x),y]); G.append(P-[0,0,.030]-np.c_[0*y,np.zeros(25),.012*np.abs(k)**8])
    G=np.stack(G,0); two(o,'headliner',G,(1.6,0,.7))
    n=S.grad(up,WSs[::14]); V,N,F=sweep(WSs[::14]-n*.030,rrect(.052,.024,.010,3),up=n); o.add('headliner',V,N,F)
    d=c3(up,[(1.5300,.732,.958),(1.5660,.638,1.150),(1.6070,.518,1.345),(1.6150,.400,1.388)]); d=d[::10]; n=S.grad(up,d); q=np.interp(np.arange(len(d)),[0,len(d)*.80,len(d)-1],[.032,.030,.018]); V,N,F=sweep(d-n*q[:,None],rrect(.100,.026,.010,3),up=n); o.add('headliner',V,N,F)
    # rear quarter trim between side glass and rear screen
    a=resample(DLf[(DLf[:,0]>2.16)&(DLf[:,2]<1.335)],.03); b=resample(BLs[::-1],.03); m=14; a=a[np.linspace(0,len(a)-1,m).astype(int)]; b=b[np.linspace(0,len(b)-1,m).astype(int)]; G=np.stack([a*(1-t)+b*t for t in(0,.35,.7,1.)],1); G=G-S.grad(up,G.reshape(-1,3)).reshape(G.shape)*.030; two(o,'headliner',G,(1.9,0,1.05))
    # parcel shelf
    xs=np.linspace(2.590,3.020,7); y=np.linspace(-1,1,15); G=np.stack([np.c_[np.full(15,x)-.09*np.abs(y)**2*(x-2.59)/.43,y*np.interp(x,[2.59,2.965],[.660,.610]),np.full(15,.962)+.004*(x-2.59)/.37] for x in xs],0); two(o,'carpet',G,(2.0,0,1.3))
    # dark curtain under the front edge of the boot lid
    e=LDF[::12]; e=np.vstack([e[::-1]*[1,-1,1],e[1:]]); two(o,'under',np.stack([e+[.012,0,-.003],e+[.012,0,-.110]],0),(2.0,0,1.0))
    for s in(-1,1): f=lambda u,v,h:np.c_[v+2.78,u+s*.42,np.full(len(u),.965)+h]; rcap(o,'dash',(0,0),.170,.170,.080,[(0,0),(.002,.008),(.006,.010)],f,8)
    return o
def bits():
    o=M(); 
    # reading lamp behind the mirror
    c=top(up,np.array([[1.215,0.]]))[0]-[0,0,.032]; pr_=lambda uv,h:c+np.outer(np.asarray(uv)[:,1],[1.,0,.10])+np.outer(np.asarray(uv)[:,0],[0,1.,0])-A3([0,0,1.])*np.reshape(h,(-1,1)); solid(o,'headliner',RR(0,0,.190,.080,.016,5),pr_,.012,.004); solid(o,'plate',RR(-.030,0,.090,.050,.008,4),pr_,.0150,.002); solid(o,'button',RR(.050,0,.020,.030,.004,3),pr_,.0155,.002)
    # interior mirror, sun visors, grab handles
    p=A3([1.0350,0,1.2550]); R=rot((0,1,0),12); rbx(o,'dash',p,(.030,.245,.062),.014,5,R); q=p+R@A3([.0156,0,0]); V=np.array([(0,-.112,-.024),(0,.112,-.024),(0,.112,.024),(0,-.112,.024)])@R.T+q; o.add('mirror',*orient(V,np.tile(R@A3([1.,0,0]),(4,1)),np.array([(0,1,2),(0,2,3)]))); V,N,F=sweep(A3([(1.030,0,1.262),(1.030,0,1.305)]),circ(.009,12)); o.add('dash',V,N,F)
    for s in(-1,1): 
        c=top(up,np.array([[1.140,s*.270]]))[0]-[0,0,.046]; rbx(o,'headliner',c,(.155,.345,.016),.0075,4,rot((0,1,0),-9))
        for x in(1.45,2.02): y=np.linspace(-.085,.085,9); c=top(up,np.array([[x,s*.445]]))[0]; pth=np.c_[x+y,np.full(9,s*.452),c[2]-.030-.030*np.clip(1-(np.abs(y)/.085)**6,0,1)]; V,N,F=sweep(pth,rrect(.016,.010,.004,2),up=(0,s*1.,0)); o.add('headliner',V,N,F)
    return o
def tuck(job,pad=.010):
    """push any trim that would stick out through the body skin back inside"""
    def f():
        o=job()
        for k,l in o.p.items():
            for i,(V,N,F) in enumerate(l):
                V=np.array(V,float); s=np.where(V[:,1]<0,-1.,1.)
                for _ in range(4):
                    A=np.c_[V[:,0],np.abs(V[:,1]),V[:,2]]; h=A[:,2]>.90
                    if not h.any(): break
                    d=up(A[h]); b=d>-pad
                    if not b.any(): break
                    j=np.nonzero(h)[0][b]; g=S.grad(up,A[j]); A[j]-=g*(d[b]+pad)[:,None]; V[j]=np.c_[A[j,0],A[j,1]*s[j],A[j,2]]
                l[i]=(V,N,F)
        return o
    return f
JOBS={'seats':seats,'seat_s':seats1,'sides_s':lambda:sides(),'dash':dash,'tunnel':tunnel,'doorcards_s':doors,'upper_s':lambda:upper_half(),'upper':lambda:upper_c(),'bits':bits}
for _k in('doorcards_s','sides_s','upper_s','bits'): JOBS[_k]=tuck(JOBS[_k])
def _split():
    o=upper(); a,b=M(),M()
    for (n,m),l in o.p.items():
        for i,x in enumerate(l): (b if (m=='headliner' and i==0) or m in('carpet','dash') else a).add(m,*x,n)
    return a,b
def upper_half(): return _split()[0]
def upper_c(): return _split()[1]

# Cabin: seats, dashboard, steering wheel, door panels, roof lining. Made without photos, so only approximate.
from curves import *
from trim import orient, rcap
from small import text, solid
from shapely.geometry import Polygon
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
def seat(o,y):
    # cushion
    x=np.linspace(1.045,1.500,9); z=np.interp(x,[1.045,1.10,1.25,1.42,1.50],[.462,.478,.470,.448,.440]); loft(o,'seat',np.c_[x,np.full(9,y),z],np.interp(x,[1.045,1.12,1.5],[.400,.440,.440]),np.interp(x,[1.045,1.1,1.5],[.085,.115,.120]),e=4.5)
    for s in(-1,1): loft(o,'seat',np.c_[x,np.full(9,y+s*.216),z+np.interp(x,[1.045,1.15,1.5],[.004,.022,.030])],np.interp(x,[1.045,1.12,1.5],[.062,.078,.082]),np.interp(x,[1.045,1.12,1.5],[.085,.120,.130]),e=3.2,n=20)
    # backrest
    u=np.linspace(0,1,11); xb=1.470+np.interp(u,[0,.3,1],[0,.075,.262]); zb=.470+.600*u; w=np.interp(u,[0,.2,.55,.85,1],[.400,.420,.430,.400,.350]); t=np.interp(u,[0,.25,.7,1],[.110,.120,.100,.072]); loft(o,'seat',np.c_[xb,np.full(11,y),zb],w,t,e=4.2)
    for s in(-1,1): v=slice(0,9); loft(o,'seat',np.c_[xb[v]-.024,y+s*(w[v]/2-.004),zb[v]],np.interp(u[v],[0,.4,.8],[.080,.088,.060]),np.interp(u[v],[0,.4,.8],[.110,.128,.085]),e=3.,n=20)
    # stitched centre panels
    for a in np.linspace(.18,.78,6):
        i=a; xx=np.interp(i,u,xb); zz=np.interp(i,u,zb); tt=np.interp(i,u,t); d=unit(A3([-.93,0,.37])); yy=np.linspace(y-.150,y+.150,9); V,N,F=sweep(np.c_[np.full(9,xx),yy,np.full(9,zz)]+d*(tt/2-.0006),circ(.0022,6)); o.add('dash',V,N,F)
    # head restraint on two chrome posts, slightly tilted
    for s in(-1,1): V,N,F=sweep(A3([(1.722,y+s*.058,1.060),(1.752,y+s*.058,1.145)]),circ(.0055,10)); o.add('chrome',V,N,F)
    p=np.c_[np.interp(np.linspace(0,1,7),[0,1],[1.742,1.778]),np.full(7,y),np.linspace(1.118,1.246,7)]; loft(o,'seat',p,np.interp(np.linspace(0,1,7),[0,.4,1],[.250,.268,.225]),np.interp(np.linspace(0,1,7),[0,.4,1],[.070,.084,.060]),e=3.6)
    # base, rails and recliner covers
    rbx(o,'dash',(1.285,y,.345),(.440,.400,.120),.03); 
    for s in(-1,1): rbx(o,'dash',(1.490,y+s*.258,.430),(.150,.022,.085),.010)
def seats1(): o=M(); seat(o,.365); return o
def seats():
    o=M()
    # rear bench
    y=np.linspace(-.640,.640,3); x=np.linspace(2.000,2.440,8); z=np.interp(x,[2.0,2.06,2.25,2.44],[.468,.488,.470,.448]); loft(o,'seat',np.c_[x,np.zeros(8),z],np.interp(x,[2.0,2.1,2.44],[1.30,1.33,1.27]),np.interp(x,[2.0,2.08,2.44],[.105,.140,.150]),e=9.,n=44)
    u=np.linspace(0,1,9); xb=2.420+np.interp(u,[0,.3,1],[0,.055,.205]); zb=.470+.480*u
    for yc,w in((-.328,.672),(.328,.672)): loft(o,'seat',np.c_[xb,np.full(9,yc),zb],np.interp(u,[0,.5,1],[w,w*.995,w*.985]),np.interp(u,[0,.3,1],[.150,.150,.100]),e=6.,n=36)
    yy=np.linspace(-.700,.700,9); two(o,'carpet',np.stack([np.c_[np.full(9,a),yy*k,np.full(9,b)] for a,b,k in((2.440,.300,1.),(2.500,.600,1.),(2.640,.940,.97),(2.660,.962,.95))],0),(1.4,0,.8))
    for yc in(-.360,.360):
        p=np.c_[np.linspace(2.640,2.660,6),np.full(6,yc),np.linspace(.990,1.085,6)]; loft(o,'seat',p,np.interp(np.linspace(0,1,6),[0,.4,1],[.245,.255,.215]),np.interp(np.linspace(0,1,6),[0,.4,1],[.066,.074,.052]),e=3.6)
    for s in(-1,1): loft(o,'seat',smoothline(A3([(2.385,s*.632,.430),(2.415,s*.638,.560),(2.480,s*.634,.720),(2.560,s*.622,.860),(2.615,s*.608,.930)]),.06),.120,.150,e=3.2,n=20)
    # belts on the B pillars
    for s in(-1,1): V,N,F=sweep(A3([(1.600,s*.578,1.185),(1.575,s*.655,.900),(1.560,s*.690,.560),(1.545,s*.690,.330)]),rrect(.046,.0016,.0007,1),up=(0,-s,0)); o.add('dash',V,N,F); rbx(o,'dash',(1.602,s*.572,1.190),(.05,.018,.028),.006)
    return o
def dash():
    o=M(); pr=A3([(.470,.905),(.560,.932),(.680,.944),(.800,.946),(.880,.938),(.925,.922),(.945,.902),(.950,.880),(.944,.830),(.930,.770),(.905,.700),(.870,.630),(.835,.560),(.800,.500),(.720,.470)]); q=smoothline(pr,.022); y=np.r_[np.linspace(-.705,-.60,5),np.linspace(-.56,.56,26),np.linspace(.60,.705,5)]
    def off(y,z): e=S.smooth(.52,.70,np.abs(y)); return -.050*e
    G=np.stack([np.c_[q[:,0]+off(v,0)*np.interp(q[:,0],[.47,.9],[0,1]),np.full(len(q),v),q[:,1]-.004*abs(v)] for v in y],1); two(o,'dash',G,(1.4,0,1.4))
    # instrument hood in front of the driver (left-hand drive)
    yc=-.365; a=np.linspace(np.pi,0,30); xs=np.linspace(.700,1.0080,9)
    def hood(x,dr=0.,dz=0.): k=np.interp(x,[.70,.82,1.008],[.25,.85,1.]); return np.c_[np.full(30,x),yc-(.218+dr)*np.sign(np.cos(a))*np.abs(np.cos(a))**.55*-1,.9080+dz+(.0860+dr)*k*np.abs(np.sin(a))**.62]
    G=np.stack([hood(x) for x in xs],0); two(o,'dash',G,(1.2,yc,2.5)); G2=np.stack([hood(x,-.012) for x in xs],0); V,N,F=grid(G2); s=np.sign(((A3([.95,yc,.90])-V)*N).sum(1).mean()); o.add('dash',*orient(V,N*s,F)); two(o,'dash',np.stack([hood(1.008),hood(1.0115,-.006),hood(1.008,-.012)],0),(2.6,yc,.93))
    # cluster: sloping dark panel with dials
    ex=A3([0,1.,0]); ez=unit(A3([-.22,0,1.])); en=np.cross(ex,ez)*1.; en=en if en[0]>0 else -en; c=A3([.9620,yc,.8960]); pl=lambda uv,h:c+np.outer(uv[:,0],ex)+np.outer(uv[:,1],ez)+en*h
    solid(o,'ink',Polygon(rrect(.400,.150,.030,5)),pl,.0010)
    def dial(u,v,r,n,a0,a1,val):
        solid(o,'dash',Polygon(circ(r+.0045,40)+[u,v]).difference(Polygon(circ(r,40)+[u,v])),pl,.0052,.001)
        for i in range(n): t=np.radians(a0+(a1-a0)*i/(n-1)); d=A3([np.cos(t),np.sin(t)]); L=.0085 if i%2==0 else .0050; p=Polygon(rrect(.0014,L,.0003,1)); from shapely import affinity as af; g=af.translate(af.rotate(p,np.degrees(t)-90,origin=(0,0)),u+d[0]*(r-.005-L/2),v+d[1]*(r-.005-L/2)); solid(o,'plate',g,pl,.0014)
        t=np.radians(a0+(a1-a0)*val); from shapely import affinity as af; g=af.translate(af.rotate(Polygon([(-.0018,-.010),(.0018,-.010),(.0007,r*.82),(-.0007,r*.82)]),np.degrees(t)-90,origin=(0,0)),u,v); solid(o,'needle',g,pl,.0034); solid(o,'black',Polygon(circ(.0065,20)+[u,v]),pl,.0050,.0012)
    dial(-.105,.010,.0460,15,225,-45,0.); dial(.105,.010,.0460,17,225,-45,0.); dial(-.012,.028,.0225,7,200,-20,.35); dial(.030,-.030,.0180,5,200,-20,.55)
    # centre console turned slightly to the driver
    Rz=rot((0,0,1),-9); cc=A3([1.0030,.026,.7400]); ex=Rz@A3([0,1.,0]); ez=unit(A3([-.16,0,1.])); en=unit(np.cross(ex,ez)); en=en if en[0]>0 else -en; pc=lambda uv,h:cc+np.outer(uv[:,0],ex)+np.outer(uv[:,1],ez)+en*h
    solid(o,'dash',Polygon(rrect(.250,.330,.018,4)),lambda uv,h:pc(uv,h-.100),.104,.004)
    for u in(-.060,.060):
        solid(o,'ink',Polygon(rrect(.104,.052,.007,3)+[u,.122]),pc,.0046)
        for k in range(5): solid(o,'dash',Polygon(rrect(.098,.0036,.001,1)+[u,.102+k*.0100]),pc,.0072)
    solid(o,'ink',Polygon(rrect(.184,.054,.004,3)+[0,.050]),pc,.0075,.001); solid(o,'screen',Polygon(rrect(.088,.017,.002,2)+[.004,.060]),pc,.0080)
    for u in(-.074,.074): solid(o,'black',Polygon(circ(.0095,24)+[u,.052]),pc,.0165,.0018)
    for k in range(6): solid(o,'black',Polygon(rrect(.0125,.0062,.001,1)+[-.036+k*.0158,.036]),pc,.0095,.0008)
    solid(o,'ink',Polygon(rrect(.200,.046,.004,3)+[0,-.012]),pc,.0050)
    for u in(-.064,0,.064): solid(o,'black',Polygon(circ(.0165,28)+[u,-.012]),pc,.0190,.0022); solid(o,'plate',Polygon(rrect(.0016,.0085,.0004,1)+[u,-.0035]),pc,.0194)
    for k in range(5): solid(o,'black',Polygon(rrect(.0300,.0170,.002,2)+[-.076+k*.038,-.052]),pc,.0080,.0014)
    solid(o,'ink',Polygon(rrect(.205,.070,.006,3)+[0,-.112]),pc,.0046)
    # passenger side: glove box lid, side vents
    ex=A3([0,1.,0]); ez=unit(A3([.24,0,1.])); en=unit(np.cross(ex,ez)); en=en if en[0]>0 else -en; pg=lambda uv,h:A3([.9200,.385,.7300])+np.outer(uv[:,0],ex)+np.outer(uv[:,1],ez)+en*h; solid(o,'dash',Polygon(rrect(.370,.165,.016,4)),pg,.0070,.003); solid(o,'black',Polygon(rrect(.070,.016,.004,3)+[-.02,.062]),pg,.0120,.0020)
    for yy in(-.612,.612):
        pv=lambda uv,h:A3([.9150,yy,.858])+np.outer(uv[:,0],[0,1,0])+np.outer(uv[:,1],unit(A3([-.05,0,1.])))+A3([1.,0,.05])*h; solid(o,'ink',Polygon(rrect(.088,.052,.007,3)),pv,.0050)
        for k in range(5): solid(o,'dash',Polygon(rrect(.082,.0034,.001,1)+[0,-.020+k*.0100]),pv,.0078)
    # steering wheel
    cw=A3([1.1050,yc,.8120]); ax=unit(A3([.900,0,.436])); e1=A3([0,1.,0]); e2=np.cross(ax,e1); e2=e2 if e2[2]>0 else -e2; pw=lambda uv,h:cw+np.outer(uv[:,0],e1)+np.outer(uv[:,1],e2)+ax*h
    t=np.linspace(0,2*np.pi,72,endpoint=False); V,N,F=sweep(pw(np.c_[np.cos(t),np.sin(t)]*.1880,.0),circ(.0138,12,.0150),up=ax,closed=True); o.add('wheelrim',V,N,F)
    hub=Polygon(rrect(.150,.112,.030,6)); solid(o,'wheelrim',hub,lambda uv,h:pw(uv,h-.040),.0360,.0080)
    for sx in(-1,1):
        for (u0,v0),(u1,v1) in(((.060,.018),(.182,.028)),((.052,-.030),(.142,-.118))):
            p=pw(A3([(sx*u0,v0),(sx*(u0*.5+u1*.5),v0*.5+v1*.5),(sx*u1,v1)]),0)-ax*A3([.022,.014,.002])[:,None]; V,N,F=sweep(smoothline(p,.012),rrect(.034,.014,.005,2),up=ax); o.add('wheelrim',V,N,F)
    for k in(-1.5,-.5,.5,1.5): a2=np.linspace(0,2*np.pi,24,endpoint=False); V,N,F=sweep(pw(np.c_[k*.0115+.0074*np.cos(a2),.0074*np.sin(a2)],-.0036),circ(.0009,6),up=ax,closed=True); o.add('chrome',V,N,F)
    V,N,F=sweep(np.vstack([cw-ax*.030,cw-ax*.240]),circ(.040,20)); o.add('dash',V,N,F)
    for sy,dz in((-1,.006),(1,.010)): p=smoothline(A3([cw-ax*.085+[0,sy*.030,0],cw-ax*.070+[0,sy*.090,dz],cw-ax*.055+[0,sy*.160,dz*2.]]),.015); V,N,F=sweep(p,rrect(.016,.011,.004,2),up=ax,scale=np.linspace(1,.8,len(p))); o.add('black',V,N,F)
    # pedals
    for y_ in(-.300,-.395,-.470): rbx(o,'black',(.640,y_,.360),(.018,.060 if y_<-.31 else .040,.075),.004,3,rot((0,1,0),-35))
    return o
def tunnel():
    o=M(); 
    # console with gear lever and handbrake
    x=np.array([.80,.92,1.05,1.20,1.36,1.52,1.60]); z=np.array([.560,.520,.492,.476,.470,.462,.430]); prof=lambda x,zt:np.c_[np.full(9,x),[-.125,-.112,-.104,-.096,0,.096,.104,.112,.125],[.300,.400,zt-.020,zt,zt+.002,zt,zt-.020,.400,.300]]; two(o,'dash',np.stack([prof(a,b) for a,b in zip(x,z)],0),(1.2,0,1.2)); two(o,'dash',np.stack([prof(1.60,.430),prof(1.602,.31)*[1,1,1]],0),(2.4,0,.6))
    b=[(1.080,.055,.4900),(1.078,.046,.5200),(1.074,.034,.5450),(1.070,.022,.5650),(1.068,.012,.5780)]; G=np.stack([np.c_[c_+r*1.15*np.cos(t),r*np.sin(t),np.full(28,zz)] for c_,r,zz in b for t in [np.linspace(0,2*np.pi,28,endpoint=False)]],0); V,N,F=grid(G,closed_v=True); s=np.sign((N[:,1]*V[:,1]).mean()); o.add('wheelrim',*orient(V,N*s,F))
    V,N,F=sweep(A3([(1.068,0,.560),(1.062,0,.640)]),circ(.0065,12)); o.add('steel',V,N,F); loft(o,'wheelrim',A3([(1.063,0,.628),(1.060,0,.650),(1.057,0,.672),(1.055,0,.686)]),[.026,.040,.045,.040],[.024,.036,.041,.036],n=24,e=2.3)
    p=smoothline(A3([(1.475,.020,.478),(1.420,.020,.520),(1.330,.020,.552),(1.255,.020,.566)]),.012); V,N,F=sweep(p,circ(.0125,14),up=(0,1,0)); o.add('wheelrim',V,N,F)
    # carpet, firewall, sides below the doors
    xs=np.array([.44,.50,.58,.70,1.00,1.60,1.95,2.02,2.45]); zf=np.array([.700,.560,.420,.318,.300,.300,.300,.330,.360]); y=np.linspace(-.790,.790,12); two(o,'carpet',np.stack([np.c_[np.full(12,a),y,np.full(12,b)] for a,b in zip(xs,zf)],0),(1.4,0,1.2)); two(o,'under',np.stack([np.c_[np.full(12,.440),y/.790*h,np.full(12,b)] for b,h in((.60,.755),(.78,.735),(.875,.670),(.893,.640))],0),(1.4,0,.8)); y7=np.linspace(-.695,.695,9); two(o,'under',np.stack([np.c_[np.full(9,a),y7,np.full(9,b)-.012*np.abs(y7/.695)**3] for a,b in((.500,.893),(.300,.880),(.020,.858))],0),(1.4,0,1.5))
    return o
def doors():
    o=M(); yi=lambda x,z:yb_(x,z)-.066
    for x0,x1,xr in((.475,1.500,1.),(1.525,2.330,2.)):
        x=np.linspace(x0,x1,22); zs=np.array([.300,.340,.420,.500,.560,.600,.640,.700,.780,.850,.900,.935,.950]); add=np.array([-.010,0,0,.004,.018,.034,.036,.012,.004,.002,.004,.010,.030]); add[-1]=.040; bl=belt(x)
        G=np.stack([np.c_[x,yi(x,.70)-a_*1.0,np.where(z>.9,z+(bl-.9475)*(z-.9)/.05,z)] for z,a_ in zip(zs,add)],1); two(o,'dash',G,(x.mean(),0,.7))
        # cloth insert, armrest, inner handle, speaker
        xm=(x0+x1)/2; f=lambda u,v,h:np.c_[u,yi(u,.70)-.0045-h,v]; rcap(o,'seat',(xm,.775),(x1-x0)*.80,.120,.030,[(0,-.002),(.001,.0025),(.004,.0045),(.010,.0055)],f,5)
        loft(o,'dash',np.c_[np.linspace(xm-.150,xm+.200,7),yi(np.linspace(xm-.150,xm+.200,7),.70)-.045,np.full(7,.625)],.030,[.040,.052,.056,.056,.056,.050,.038],side=(0,0,1.),n=20,e=3.)
        rcap(o,'chrome',(x0+.16,.800),.100,.018,.006,[(0,.004),(.001,.010),(.004,.012)],f,3); 
        if xr<2: rcap(o,'ink',(x0+.17,.455),.150,.150,.070,[(0,-.002),(.002,.006),(.008,.007)],f,8)
    return o
def sides():
    o=M(); y=lambda x:yb_(x,.70)-.066
    # B pillar foot and the panel beside the rear seat
    zz=np.array([.290,.40,.60,.80,.90,.965]); xs=np.array([1.462,1.470,1.545,1.555]); d=np.array([0,.034,.034,0]); two(o,'dash',np.stack([np.c_[np.full(6,x),np.full(6,y(x)+.004-dd)-.02*(zz>.95),zz] for x,dd in zip(xs,d)],0),(1.5,0,.7))
    xs=np.array([2.250,2.325,2.360,2.450,2.600,2.800,2.960]); q=np.array([.700,.690,.660,.652,.645,.640,.620]); zz=np.array([.290,.420,.560,.750,.900,.955,.992]); two(o,'dash',np.stack([np.c_[np.full(7,x),np.minimum(w+np.array([0,0,0,.004,.012,.022,.040]),y(x)+.03),zz+(zz>.94)*(belt(x)-.985)] for x,w in zip(xs,q)],0),(1.8,0,.8)); return o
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
    xs=np.linspace(2.590,2.965,6); y=np.linspace(-1,1,15); G=np.stack([np.c_[np.full(15,x)-.03*np.abs(y)**2*(x-2.59)/.37,y*np.interp(x,[2.59,2.965],[.660,.600]),np.full(15,.962)+.004*(x-2.59)/.37] for x in xs],0); two(o,'carpet',G,(2.0,0,1.3))
    for s in(-1,1): f=lambda u,v,h:np.c_[v+2.78,u+s*.42,np.full(len(u),.965)+h]; rcap(o,'dash',(0,0),.170,.170,.080,[(0,0),(.002,.008),(.006,.010)],f,8)
    return o
def bits():
    o=M(); 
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

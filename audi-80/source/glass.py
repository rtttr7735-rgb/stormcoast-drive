# Side windows with their frames, windscreen, rear screen, the grille below the windscreen.
from curves import *
from body import loop, mid
from shapely.geometry import Polygon, LineString, box
from shapely.ops import split
def uvpoly(C,P): U=C.uv(P); p,_=C.ev(U); m=np.nanmedian(np.linalg.norm(np.diff(p,axis=0),axis=1)/np.maximum(np.linalg.norm(np.diff(U,axis=0),axis=1),1e-9)); return Polygon(U*m).buffer(0),m
def biggest(g): return max(g.geoms,key=lambda q:q.area) if hasattr(g,'geoms') else g
def ext(p,m): c=np.array(p.exterior.coords)[:-1]/m; return resample(c*m,.004,True)/m
def daylight():
    o=M(); C=Chart(up,(1.62,-2.6,-.05),(0,1,.38),off=-.0025,tmax=5.0); Cg=Chart(up,(1.62,-2.6,-.05),(0,1,.38),off=-.0075,tmax=5.0)
    bl=beltline(2.757,.533); bl=np.c_[bl[:,0],bl[:,1],bl[:,2]+.0015]; D=loop(c3(up,[(.545,.7170,.9430),(.533,.7190,.9405)])[:0],DLf,snap(up,bl)); pg,m=uvpoly(C,D)
    line=lambda pts: LineString(C.uv(c3(up,pts))*m)
    lift=lambda dz: LineString(C.uv(snap(up,np.c_[bl[:,0],bl[:,1],bl[:,2]+dz]))*m)
    big=lambda pts: Polygon(C.uv(snap(up,smoothline(np.array(pts,float),.01)) if len(pts)==2 else np.array(pts,float))*m)
    # inner limits of the panes
    inn=pg.buffer(-.0165,quad_segs=8)
    def cut(poly,ln,keep):     # keep the side containing point keep (3D)
        L=np.array(ln.coords); d0=unit(L[1]-L[0]); d1=unit(L[-1]-L[-2]); L=np.vstack([L[0]-d0*.6,L,L[-1]+d1*.6]); r=split(poly,LineString(L)); from shapely.geometry import Point; k=Point(C.uv(np.array([keep]))[0]*m); return max(r.geoms,key=lambda g:-g.distance(k)*1e6+g.area)
    inn=cut(inn,lift(.0125),(1.5,.6,1.15))
    kF=(1.2,.62,1.12); kR=(1.95,.62,1.12); kQ=(2.42,.62,1.10)
    F=cut(cut(inn,line([(1.4985,.733,.955),(1.535,.640,1.150),(1.5700,.530,1.342)]),kF),line([(.706,.75,.94),(.706,.665,1.05),(.706,.56,1.20)]),kF)
    R=cut(cut(inn,line([(1.6130,.737,.955),(1.6300,.640,1.150),(1.6450,.532,1.345)]),kR),line([(2.3240,.708,.985),(2.2200,.620,1.175),(2.1220,.520,1.347)]),kR)
    Q=cut(inn,line([(2.3740,.703,.985),(2.2750,.618,1.170),(2.1760,.525,1.342)]),kQ)
    F,R,Q=[p.buffer(-.012,quad_segs=8).buffer(.012,quad_segs=8) for p in(F,R,Q)]
    # frame parts divided by the door gaps
    BP=line([(1.5240,.735,.958),(1.5600,.640,1.150),(1.6010,.520,1.352)]); RD=line([(2.3640,.706,.982),(2.2620,.618,1.170),(2.1560,.515,1.350)])
    fF=cut(pg,BP,kF); rest=cut(pg,BP,kR); fR=cut(rest,RD,kR); fQ=cut(pg,RD,kQ)
    for fr,hole in((fF,F),(fR,R),(fQ,Q)):
        panel(o,'black',C,[ext(fr,m),ext(hole,m)],gap=.0024,R=.0014,rnd=.003,h=.012,hmax=.05,uvloops=True,depth=.010,lip=.010,tol=2e-4)
        panel(o,'glass',Cg,[ext(hole.buffer(.006),m)],gap=0,R=0,rnd=0,h=.02,hmax=.06,uvloops=True,rings=False,tol=2.5e-4)
    # mirror foot triangle lies on the front frame
    return o
def halfglass(o,C,l,widths,tint,node='body'):
    """half pane with opaque border; l = closed 3D loop incl. centre line; widths callable on boundary not needed: uniform ring by uv buffer"""
    U=C.uv(l); p,_=C.ev(U); m=np.nanmedian(np.linalg.norm(np.diff(p,axis=0),axis=1)/np.maximum(np.linalg.norm(np.diff(U,axis=0),axis=1),1e-9)); full=np.vstack([U,(U*[-1,1])[::-1]]) ; return U,m
def pane(border_mat,loop_half,C,ring,name):
    """Build full-width pane (both halves) in uv: x->-u mirrored because chart axis lies in the symmetry plane."""
    o=M(); U=C.uv(loop_half); p,_=C.ev(U); m=np.nanmedian(np.linalg.norm(np.diff(p,axis=0),axis=1)/np.maximum(np.linalg.norm(np.diff(U,axis=0),axis=1),1e-9)); off=np.abs(p[:,1])>1e-6; H=U[off]; 
    full=Polygon(np.vstack([H,(H*[-1,1])[::-1]])*m).buffer(0); full=biggest(full).buffer(-.02,quad_segs=8).buffer(.02,quad_segs=8); inner=biggest(ring(full,m,C)).buffer(-.02,quad_segs=8).buffer(.02,quad_segs=8)
    e=ext(full,m); i=ext(inner,m); kw=dict(gap=0,R=0,rnd=0,h=.02,hmax=.07,uvloops=True,rings=False,tol=2e-4); panel(o,border_mat,C,[e,i],**kw); panel(o,name,C,[i],**kw); return o
def screen():
    C=Chart(up,(2.6,0,-.6),(-.55,0,.83),off=-.004,tmax=4.0); b=c3(up,[(.4975,.7075,.9430),(.420,.560,.9400),(.360,.350,.9380),(.327,0,.9365)]); l=np.vstack([b[::-1],WSs,WSt]); 
    def ring(f,m,C): a=f.buffer(-.019,quad_segs=8); top=Polygon(C.uv(snap(up,np.array([(1.05,-.7,1.31),(1.012,-.5,1.309),(1.002,-.25,1.3205),(.997,0,1.3250),(1.002,.25,1.3205),(1.012,.5,1.309),(1.05,.7,1.31),(.3,.9,.978),(.3,-.9,.978)],float)))*m); return a.intersection(top.buffer(0)) if top.is_valid else a
    return pane('glassblk',l,C,ring,'glass')
def backlight():
    C=Chart(up,(1.2,0,-.5),(.6,0,.8),off=-.004,tmax=4.0); b=c3(up,[(2.9000,.6330,.9975),(2.945,.565,.9955),(2.985,.430,.9945),(3.012,.220,.9940),(3.020,0,.9940)]); l=np.vstack([BLt[::-1],BLs[::-1],b])
    return pane('glassblk',l,C,lambda f,m,C:f.buffer(-.030,quad_segs=8),'glassrear')
def cowl():
    o=M(); n=90; y=np.linspace(-.70,.70,n); a=np.interp(np.abs(y),[0,.08,.23,.39,.52,.64,.70],[.2975,.300,.318,.345,.372,.402,.4400]); A=np.c_[a-.012,y,S.Zb(a,np.abs(y))-.0135]; B=snap(up,np.c_[np.interp(np.abs(y),[0,.35,.56,.70],[.330,.362,.422,.492]),y,np.full(n,.9420)]); C0=np.c_[A[:,0],A[:,1],A[:,2]-.03]
    G=np.stack([C0,A,A*.66+B*.34+[0,0,.0015],A*.33+B*.67+[0,0,.001],B],0); V,N,F=grid(G); 
    if N[:,2].mean()<0: N=-N;F=F[:,::-1]
    o.add('black',V,N,F); return o
JOBS={'daylight_s':daylight,'screen':screen,'backlight':backlight,'cowl':cowl}

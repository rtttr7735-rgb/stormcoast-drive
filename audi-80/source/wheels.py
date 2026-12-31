# Tyre, rim and the hubcap with twenty slots.
from curves import *
from trim import orient
W_='wheel'
def tyre(o):
    R=.3175; side_=[(.1995,.0770),(.2035,.0815),(.2055,.0842),(.2085,.0838),(.2150,.0880),(.2280,.0945),(.2420,.0985),(.2560,.1003),(.2700,.0998),(.2840,.0962),(.2870,.0962),(.2895,.0935),(.2990,.0870),(.3060,.0795)]
    for sg in(1,-1):
        V,N,F=lathe([(r,y*sg) for r,y in side_],(0,1,0),96,crease=40); c=np.array([.25,0]); rr=np.hypot(V[:,0],V[:,2]); s=np.sign(((rr-.25)*np.where(rr>0,(N[:,0]*V[:,0]+N[:,2]*V[:,2])/rr,0)+V[:,1]*N[:,1]).mean()); o.add('tyre',*orient(V,N*s,F),W_)
    # tread band: ribs, four ring grooves, shoulder slots
    ys=[]; g=[-.0465,-.0165,.0165,.0465]; w=.0042
    Y=[-.0795,-.0740,-.0660]+sum([[a-w-.0008,a-w+.0004,a+w-.0004,a+w+.0008] for a in g],[])+[.0660,.0740,.0795]; Y=np.array(Y); base=np.interp(np.abs(Y),[0,.03,.05,.066,.074,.0795],[R,R-.0002,R-.0012,R-.0040,R-.0078,.3060]); depth=np.zeros(len(Y))
    for a in g: depth[np.abs(Y-a)<w]=.0072
    n=66; ph=np.array([0,.60,.64,.96]); a=((np.arange(n)[:,None]+ph[None])*2*np.pi/n).ravel(); slot=np.tile([0,0,1,1],n)
    sh=((np.abs(Y)>.0500)).astype(float); sh[[0,-1]]=.35; P=[]; rad=base[None]-depth[None]-slot[:,None]*sh[None]*.0060*(np.abs(Y)>.0500)[None]
    rib=(np.abs(Y)<.0405)&(np.abs(Y)>.0215); shift=np.where(Y>0,Y,-Y)*.55
    A=a[:,None]+shift[None]/R; G=np.stack([rad*np.sin(A),np.broadcast_to(Y,rad.shape),rad*np.cos(A)],-1); V,N,F=grid(G,closed_u=True); s=np.sign((V[:,0]*N[:,0]+V[:,2]*N[:,2]).mean())
    # faceted normals for the tread so that the groove walls stay crisp
    T=V[F]; fn=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); fn=fn*np.sign((fn*N[F].mean(1)).sum(1,keepdims=True))*s; V2=T.reshape(-1,3); N2=np.repeat(fn,3,0); flat=np.abs((fn*unit(T.mean(1)*[1,0,1])).sum(1))>.90; rn=unit(V2*[1,0,1]); N2=np.where(np.repeat(flat,3)[:,None],unit(rn+N2*.35),N2); k=np.round(np.c_[V2*2e4,N2*50]).astype(int); _,i,inv=np.unique(k,axis=0,return_index=True,return_inverse=True); o.add('tyre',*orient(V2[i],N2[i],inv.ravel().reshape(-1,3)),W_)
def hub(o):
    pr=np.array([(0,-.0150),(.042,-.0150),(.0465,-.0142),(.0545,-.0065),(.0620,.0020),(.0670,.0062),(.0730,.0084),(.0850,.0095),(.1050,.0092),(.1300,.0078),(.1500,.0060),(.1605,.0046),(.1640,.0036),(.1655,.0018),(.1668,-.0006),(.1690,-.0010),(.1860,-.0010),(.1885,-.0004),(.1920,.0014),(.1975,.0018),(.2030,.0002),(.2062,-.0034),(.2080,-.0085)])
    from front import PI
    h_=PI(pr[:,0],pr[:,1]); y0=.0805
    f=lambda u,v:(lambda r: np.stack([u,y0+h_(r),v],-1))(np.hypot(u,v))
    # structured mesh: smooth dish, a ring of 20 rounded slots, rolled outer rim
    n=20; A=np.pi/n; ri,ro=.1666,.1886; r0,r1=.1692,.1860; rc=.0026; hw=A-.0046/.1776; e1=rc/(hw*.1776); e2=rc/((r1-r0)/2)
    hs=[-1,-1+e1*1.6,-.5,0,.5,1-e1*1.6,1]; ts=[-1,-1+e2*1.5,1-e2*1.5,1]; Q=[(a,-1) for a in hs]+[(1,b) for b in ts[1:-1]]+[(a,1) for a in hs[::-1]]+[(-1,b) for b in ts[1:-1][::-1]]; Q=np.array(Q,float); m=len(Q)
    cor=(np.abs(Q)>.999).all(1); pull=np.where(cor[:,None],1-np.array([e1,e2])*.30,1.); H=np.c_[(r0+r1)/2+Q[:,1]*pull[:,1]*(r1-r0)/2,Q[:,0]*pull[:,0]*hw]; O=np.c_[(ri+ro)/2+Q[:,1]*(ro-ri)/2,Q[:,0]*A]
    dh=lambda r:(h_(r+2e-4)-h_(r-2e-4))/4e-4
    def srf(r,a,dy=0.,wall=None,w=0.): 
        P=np.stack([r*np.sin(a),y0+h_(r)+dy,r*np.cos(a)],-1); k=dh(r); N=unit(np.stack([-k*np.sin(a),np.ones_like(r),-k*np.cos(a)],-1)); 
        if wall is not None: N=unit(N*(1-w)+wall*w)
        return P,N
    def put(P,N,cu=False,cv=False):
        a,b=P.shape[:2]; I=np.arange(a*b).reshape(a,b); I=np.vstack([I,I[:1]]) if cu else I; I=np.hstack([I,I[:,:1]]) if cv else I; q=np.stack([I[:-1,:-1],I[1:,:-1],I[1:,1:],I[:-1,1:]],-1).reshape(-1,4); F=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; o.add('hubcap',*orient(P.reshape(-1,3),N.reshape(-1,3),F),W_)
    dirn=np.roll(H,-1,0)-np.roll(H,1,0); dirn=np.c_[dirn[:,0],dirn[:,1]*.1776]; nrm=unit(np.c_[-dirn[:,1],dirn[:,0]]); cen=H.mean(0); toC=np.c_[cen[0]-H[:,0],(cen[1]-H[:,1])*.1776]; nrm*=np.sign((nrm*toC).sum(1))[:,None]   # points into the slot
    for i in range(n):
        a0=(i+.5)*2*A; Ps,Ns=[],[]
        for k in(1.,.55,.18,0.): X=H*(1-k)+O*k; p,q=srf(X[:,0],X[:,1]+a0); Ps.append(p); Ns.append(q)
        put(np.stack(Ps),np.stack(Ns),cv=True); Ps,Ns=[],[]
        for ph,dy in((0,0),(np.pi/4,0),(np.pi/2,0),(np.pi/2,-.0085)):
            R_=.0011; X=np.c_[H[:,0]+nrm[:,0]*R_*np.sin(ph),H[:,1]+nrm[:,1]*R_*np.sin(ph)/.1776]; aa=X[:,1]+a0; wl=np.stack([nrm[:,0]*np.sin(aa)+nrm[:,1]*np.cos(aa),0*aa,nrm[:,0]*np.cos(aa)-nrm[:,1]*np.sin(aa)],-1); p=np.stack([X[:,0]*np.sin(aa),y0+h_(H[:,0])-R_*(1-np.cos(ph))+dy,X[:,0]*np.cos(aa)],-1); Ps.append(p); Ns.append(unit(np.cos(ph)*np.array([0,1.,0])+np.sin(ph)*wl))
        put(np.stack(Ps),np.stack(Ns),cv=True)
    an=np.concatenate([np.array(hs[:-1])*A+(i+.5)*2*A for i in range(n)])
    for rr in((.0425,.0465,.0505,.0545,.0585,.0625,.0675,.0735,.0850,.1080,.1300,.1500,.1600,.1632,.1648,ri),(ro,.1905,.1935,.1975,.2015,.2045,.2065,.2080)):
        g=[srf(np.full(len(an),r),an) for r in rr]; put(np.stack([x[0] for x in g]),np.stack([x[1] for x in g]),cv=True)
    # centre cap
    ax=(0,1,0)
    def L(mat,prof,seg=48,cr=28): V,N,F=lathe(prof,ax,seg,crease=cr); s=np.sign((N[:,1]).mean()); V=V+[0,y0,0]; o.add(mat,*orient(V,N*s,F),W_)
    L('chrome',[(.0420,-.0145),(.0418,-.0100),(.0408,-.0088),(.0394,-.0090),(.0388,-.0110),(.0388,-.0135)]); L('black',[(0,-.0098),(.0140,-.0099),(.0260,-.0104),(.0330,-.0112),(.0366,-.0124),(.0388,-.0128)])
    for k in(-1.5,-.5,.5,1.5):
        a=np.linspace(0,2*np.pi,24,endpoint=False); P=np.c_[k*.0104+.0068*np.cos(a),np.full(24,y0-.0096)-.0002*np.abs(k),.0068*np.sin(a)]; V,N,F=sweep(P,circ(.0009,6),up=(0,1,0),closed=True); o.add('chrome',V,N,F,W_)
def rim(o):
    for pr in([(.2005,.0790),(.1990,.0808),(.1965,.0800),(.1940,.0745),(.1880,.0690),(.1845,.0480),(.1700,.0380),(.1660,.0300),(.1660,-.0350),(.1790,-.0600),(.1880,-.0700),(.1950,-.0755),(.2005,-.0800)],):
        V,N,F=lathe(pr,(0,1,0),72); r=np.hypot(V[:,0],V[:,2]); s=np.sign((N[:,0]*V[:,0]+N[:,2]*V[:,2]).mean()); o.add('steel',*orient(V,N*-s,F),W_); o.add('steel',*orient(V,N*s,F),W_)
    V,N,F=lathe([(.1660,.0300),(.1500,.0360),(.1250,.0480),(.0950,.0560),(.0750,.0540),(.0500,.0540),(0,.0540)],(0,1,0),48); s=np.sign(N[:,1].mean()); o.add('steel',*orient(V,N*s,F),W_); o.add('steel',*orient(V,-N*s,F),W_)
    V,N,F=lathe([(0,-.030),(.130,-.030),(.132,-.028),(.132,-.012),(.130,-.010),(0,-.010)],(0,1,0),40); s=np.sign((N[:,0]*V[:,0]+N[:,2]*V[:,2]).mean()); o.add('steel',*orient(V,N*s,F),W_)
def wheel():
    o=M(); tyre(o); hub(o); rim(o)
    # weight on the tyre: flat contact patch with a slight bulge
    zf=-.3020
    for k,l in o.p.items():
        if k[1]!='tyre': continue
        for V,N,F in l:
            r=np.hypot(V[:,0],V[:,2]); low=np.clip(-V[:,2]/np.maximum(r,1e-6),0,1); w=S.smooth(.80,1.0,low)*S.smooth(.205,.29,r); V[:,1]+=np.sign(V[:,1])*w*.0050*S.smooth(.04,.09,np.abs(V[:,1])); b=V[:,2]<zf; d=np.clip(-V[:,2]-(-zf)+.004,0,None); V[:,2]=np.where(-V[:,2]>-zf-.004,-(-zf-.004*np.exp(-np.clip(d,0,None)/.004)),V[:,2])
    return o
def liners():
    """inner wheel houses; the outer edge hides behind the bodywork, the lower ends stop at its bottom edge"""
    from trim import yf
    o=M(); ed=dict(front=np.array([(-.246,.556),(-.315,.480),(-.365,.400),(-.395,.310),(-.408,.235),(-.412,.205),(-.415,.150)]),rear=np.array([(2.838,.597),(2.912,.515),(2.972,.420),(3.008,.320),(3.020,.270),(3.026,.200)]))
    sil=(np.array([.245,.262,.275,.300,.335,.350,.42]),np.array([-.080,-.045,-.030,-.020,-.016,-.012,-.010]))
    lim={('front',0):(np.array([.205,.25,.30,.35,.40,.43,.50]),np.array([.702,.749,.789,.817,.837,.847,.850])-.016,.2150),('rear',0):(np.array([.293,.332,.385,.437,.476,.55]),np.array([.778,.792,.812,.824,.828,.836])-.016,.3000),
         ('front',1):(sil[0],sil[1]+float(yf(.350,.37)[0]),.2560),('rear',1):(sil[0],sil[1]+float(yf(2.255,.37)[0]),.2560)}
    for w,(yo,yi) in(('front',(.8310,.505)),('rear',(.8270,.505))):
        cx,cz=S.ARCH[w]['c']; r0=S.ARCH[w]['r']; n=100; a=np.radians(np.linspace(-24,204,n)); sg=-1 if w=='front' else 1; e=ed[w]; ea=np.degrees(np.arctan2(e[:,1]-cz,sg*(e[:,0]-cx))); er=np.hypot(e[:,0]-cx,e[:,1]-cz); k=np.argsort(ea)
        ad=np.degrees(a); r1=np.where(ad<ea.max(),np.interp(ad,ea[k],er[k]),r0); r1=np.convolve(np.pad(r1,2,'edge'),np.ones(5)/5,'valid')
        rows=[(r1+.0100,yo-.010),(r1+.022,yo-.034),(np.maximum(r1*.6+(r0+.034)*.4,r0+.034),yo-.090),(0*r1+r0+.036,yo-.180),(0*r1+r0+.034,yi+.02),(0*r1+r0+.010,yi),(0*r1+r0*.6,yi),(0*r1+.02,yi)]; G=[]
        for r,y in rows:
            x=cx+sg*r*np.cos(a); z=cz+r*np.sin(a); fr=np.cos(a)>0; L0,L1=lim[(w,0)],lim[(w,1)]; z=np.maximum(z,np.where(fr,L0[2],L1[2])); yl=np.where(fr,np.interp(z,L0[0],L0[1]),np.interp(z,L1[0],L1[1])); low=np.where(fr,z<L0[0][-1],z<L1[0][-1]); G.append(np.c_[x,np.where(low,np.minimum(y,yl),y),z])
        G=np.stack(G,0); V,N,F=grid(G); N=np.nan_to_num(N); bad=np.linalg.norm(N,axis=1)<.5; N[bad]=[0,0,-1]; s=np.sign(((np.array([cx,.75,cz])-V)*N).sum(1).mean()); o.add('under',*orient(V,N*s,F)); o.add('under',*orient(V,-N*s,F))
    return o
def floor():
    o=M(); xs=np.array([-.800,-.740,-.60,-.40,-.355,-.335,.345,.365,1.0,1.8,2.235,2.255,2.965,2.985,3.10,3.30,3.42,3.480]); zz=np.interp(xs,[-.87,-.78,-.5,0,.4,2.2,2.6,3.0,3.3,3.535],[.232,.226,.222,.224,.238,.240,.255,.290,.340,.378]); hw=np.array([.30,.48,.60,.70,.70,.50,.50,.745,.745,.745,.745,.50,.50,.70,.70,.66,.56,.40]); k=np.linspace(-1,1,9)
    G=np.stack([np.c_[np.full(9,x),k*h,np.full(9,z)] for x,z,h in zip(xs,zz,hw)],0); V,N,F=grid(G); s=np.sign(N[:,2].mean()); o.add('under',V,N*s,F if s>0 else F[:,::-1]); o.add('under',V,-N*s,F[:,::-1] if s>0 else F)
    # axles and springs hinted in the dark
    for x,y0,y1,z,r in((0,-.56,.56,.290,.026),(2.612,-.60,.60,.285,.040)): V,N,F=sweep(np.array([(x,y0,z),(x,y1,z)]),circ(r,14)); o.add('steel',V,N,F)
    return o
JOBS={'wheel':wheel,'liners_s':liners,'floor':floor}

# Tools for making parts: curves on the body, panels with real gaps, swept and turned shapes.
import numpy as np, triangle as tr
from scipy.interpolate import CubicSpline
from shapely.geometry import Polygon, LineString
import surface as S
def unit(a): return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def resample(P,h,closed=False):
    P=np.asarray(P,float); P=np.vstack([P,P[:1]]) if closed else P
    k=np.r_[True,np.linalg.norm(np.diff(P,axis=0),axis=1)>1e-9]; P=P[k]; s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]
    n=max(int(np.ceil(s[-1]/h)),3 if closed else 1); t=np.linspace(0,s[-1],n+1); t=t[:-1] if closed else t
    return np.stack([np.interp(t,s,P[:,i]) for i in range(P.shape[1])],1)
def smoothline(P,h=.003):      # chord-length cubic spline through points
    P=np.asarray(P,float); 
    if len(P)<3: return resample(P,h)
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1)**.7)]; c=CubicSpline(s,P,bc_type='natural'); q=c(np.linspace(0,s[-1],len(P)*60)); return resample(q,h)
def snap(f,P,it=6):
    P=np.array(P,float)
    for _ in range(it): 
        g=np.stack([(f(P+np.eye(3)[i]*2e-4)-f(P-np.eye(3)[i]*2e-4))/4e-4 for i in range(3)],-1); P-=g*(f(P)/np.maximum((g*g).sum(-1),1e-6))[:,None]
    return P
def side(f,xz): p=np.asarray(xz,float); o=np.c_[p[:,0],np.full(len(p),1.05),p[:,1]]; return S.cast(f,o,np.array([0,-1.,0]),0,1.0,80)
def top(f,xy): p=np.asarray(xy,float); o=np.c_[p[:,0],p[:,1],np.full(len(p),1.6)]; return S.cast(f,o,np.array([0,0,-1.]),0,1.4,80)
def front(f,yz): p=np.asarray(yz,float); o=np.c_[np.full(len(p),-1.2),p]; return S.cast(f,o,np.array([1.,0,0]),0,1.2,80)
def rear(f,yz): p=np.asarray(yz,float); o=np.c_[np.full(len(p),3.9),p]; return S.cast(f,o,np.array([-1.,0,0]),0,1.2,80)
class Chart:                    # stereographic projection of an implicit surface seen from an inner point
    def __init__(s,f,C,axis,off=0.,tmax=2.6):
        s.f=f; s.C=np.array(C,float); s.a=unit(np.array(axis,float)); h=np.array([0,0,1.]) if abs(s.a[2])<.9 else np.array([1.,0,0]); s.e1=unit(np.cross(h,s.a)); s.e2=np.cross(s.a,s.e1); s.off=off; s.tmax=tmax
    def uv(s,P): d=unit(np.asarray(P,float)-s.C); k=1/(1+d@s.a); return np.c_[(d@s.e1)*k,(d@s.e2)*k]
    def dirs(s,uv): q=(uv**2).sum(1); return (2*uv[:,:1]*s.e1+2*uv[:,1:]*s.e2+(1-q)[:,None]*s.a)/(1+q)[:,None]
    def pos(s,uv):
        D=s.dirs(uv); n=26; ts=np.linspace(.12,s.tmax,n); v=np.stack([s.f(s.C+D*t) for t in ts],0); k=(v[:-1]<=0)&(v[1:]>0); i=k.argmax(0); a=ts[i]; b=ts[np.minimum(i+1,n-1)]; bad=~k.any(0)
        for _ in range(11): m=.5*(a+b); o=s.f(s.C+D*m[:,None])<=0; a=np.where(o,m,a); b=np.where(o,b,m)
        fa=s.f(s.C+D*a[:,None]); fb=s.f(s.C+D*b[:,None]); t=a+(b-a)*np.clip(-fa/np.where(np.abs(fb-fa)<1e-15,1,fb-fa),0,1); P=s.C+D*t[:,None]
        if bad.any(): P[bad]=np.nan
        return P
    def ev(s,uv):
        P=s.pos(uv); N=S.grad(s.f,P)
        return (P+N*s.off if np.isscalar(s.off) else P+N*s.off(P)[:,None]),N
class PChart:                   # explicit parametric surface pos(u,v)
    def __init__(s,fn,flip=1,h=1e-4): s.fn=fn; s.flip=flip; s.h=h
    def ev(s,uv):
        u,v=uv[:,0],uv[:,1]; h=s.h; P=s.fn(u,v); return P,unit(np.cross(s.fn(u+h,v)-s.fn(u-h,v),s.fn(u,v+h)-s.fn(u,v-h)))*s.flip
def mesh(chart,loops,hmax=.040,hmin=.003,tol=1.2e-4,it=5,q=26,scale=None,lines=(),pts=None):
    """loops: list of uv arrays (outer first, then holes). Returns uv,P,N,T and loop index lists."""
    V=np.vstack(loops); segs=[];k=0;idx=[]
    for l in loops: n=len(l); i=np.arange(k,k+n); idx.append(i); segs.append(np.c_[i,np.roll(i,-1)]); k+=n
    for l in lines: n=len(l); i=np.arange(k,k+n); segs.append(np.c_[i[:-1],i[1:]]); k+=n; V=np.vstack([V,l])
    if pts is not None and len(pts): V=np.vstack([V,pts])
    segs=np.vstack(segs); P,N=chart.ev(V); m=scale or np.nanmedian(np.linalg.norm(P[segs[:,1]]-P[segs[:,0]],axis=1)/np.maximum(np.linalg.norm(V[segs[:,1]]-V[segs[:,0]],axis=1),1e-9))
    holes=[]
    for l in loops[1:]: holes.append(np.array(Polygon(l).representative_point().coords[0]))
    d=dict(vertices=V*m,segments=segs)
    if holes: d['holes']=np.array(holes)*m
    r=tr.triangulate(d,f'pq{q}a{hmax*hmax*.6:.9f}YY')
    for _ in range(it):
        U=r['vertices']/m; T=r['triangles']; nk=len(P)
        if len(U)>nk: p,nn=chart.ev(U[nk:]); P=np.vstack([P,p]); N=np.vstack([N,nn])
        e=[(0,1),(1,2),(2,0)]; L=np.stack([np.linalg.norm(P[T[:,a]]-P[T[:,b]],axis=1) for a,b in e]); A=np.stack([np.linalg.norm(N[T[:,a]]-N[T[:,b]],axis=1) for a,b in e])
        n0=len(V); bd_=np.stack([(T[:,a]<n0)&(T[:,b]<n0) for a,b in e]); err=np.where(bd_,0,L*A/8).max(0); a3=.5*np.linalg.norm(np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]),axis=1); _a=U[T[:,1]]-U[T[:,0]]; _b=U[T[:,2]]-U[T[:,0]]; q3=np.abs(_a[:,0]*_b[:,1]-_a[:,1]*_b[:,0])*.5*m*m
        s=np.clip(tol/np.maximum(err,1e-12),.12,1.); want=np.minimum(a3*s,hmax*hmax*.6); want=np.maximum(want,hmin*hmin*.5); need=(a3>want*1.05)
        if not need.any(): break
        r=tr.triangulate(dict(vertices=r['vertices'],triangles=T,segments=segs,triangle_max_area=np.where(need,want*q3/np.maximum(a3,1e-12),-1.).reshape(-1,1)),f'rpq{q}aYY')
    U=r['vertices']/m; T=r['triangles']; nk=len(P)
    if len(U)>nk: p,nn=chart.ev(U[nk:]); P=np.vstack([P,p]); N=np.vstack([N,nn])
    fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); fl=(fn*N[T].sum(1)).sum(1)<0; T=T.copy(); T[fl]=T[fl][:,::-1]
    return U,P,N,T,idx
def ring_dirs(P,N,closed=True):
    t=unit(np.roll(P,-1,0)-np.roll(P,1,0)); return t
class M:                        # triangle soup with material and node
    def __init__(s): s.p={}
    def add(s,mat,V,N,F,node='body'):
        if len(F)==0: return
        s.p.setdefault((node,mat),[]).append((np.asarray(V,float),np.asarray(N,float),np.asarray(F,int)))
    def merge(s,o):
        for k,l in o.p.items(): s.p.setdefault(k,[]).extend(l)
    def mirror(s,rename=None):
        o=M(); g=np.array([1,-1,1.])
        for (n,m),l in s.p.items(): o.p[((rename or (lambda a:a))(n),m)]=[(V*g,N*g,F[:,::-1]) for V,N,F in l]
        return o
def edge(out,mat,P,N,ins,R=.0013,depth=.011,sym=None,lip=.009,lipmat='gap',node='body',steps=3):
    """Rolled edge + flange along a closed loop. ins: unit vectors pointing out of the panel (in-surface)."""
    n=len(P); rows=[(P,N)]
    for a in np.linspace(0,np.pi/2,steps+1)[1:]: rows.append((P+ins*R*np.sin(a)-N*R*(1-np.cos(a)),N*np.cos(a)+ins*np.sin(a)))
    rows.append((P+ins*R-N*depth,ins)); V=np.vstack([r[0] for r in rows]); NN=np.vstack([r[1] for r in rows]); F=[]
    i=np.arange(n); j=np.roll(i,-1); keep=np.ones(n,bool) if sym is None else ~(sym&np.roll(sym,-1)); i,j=i[keep],j[keep]
    for k in range(len(rows)-1): a,b,c,d=k*n+i,k*n+j,(k+1)*n+j,(k+1)*n+i; F+= [np.c_[a,b,c],np.c_[a,c,d]]
    F=np.vstack(F); fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); fl=(fn*NN[F].sum(1)).sum(1)<0; F[fl]=F[fl][:,::-1]; out.add(mat,V,NN,F,node)
    if lip:
        A=P+ins*R-N*depth; B=A+ins*lip; V=np.vstack([A,B]); NN=np.vstack([N,N]); F=np.vstack([np.c_[i,j,n+j],np.c_[i,n+j,n+i]]); fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); fl=(fn*NN[F].sum(1)).sum(1)<0; F[fl]=F[fl][:,::-1]; out.add(lipmat,V,NN,F,node)
def panel(out,mat,chart,loops3,gap=.0038,R=.0013,rnd=.004,h=.010,hmax=.040,hmin=.003,tol=1.2e-4,depth=.011,lip=.009,node='body',uvloops=False,rings=True,lipmat='gap',steps=3,lines=(),pts=None):
    """loops3: closed 3D loops lying on the surface (outer, holes...). Insets by half gap + R, rounds corners, meshes, adds edges."""
    L=[];SY=[]
    for li,l in enumerate(loops3):
        U=np.asarray(l,float) if uvloops else chart.uv(l); P0,_=chart.ev(U); m=np.nanmedian(np.linalg.norm(np.diff(P0,axis=0),axis=1)/np.maximum(np.linalg.norm(np.diff(U,axis=0),axis=1),1e-9))
        pg=Polygon(U*m); pg=pg if pg.is_valid else pg.buffer(0)
        if pg.geom_type!='Polygon': pg=max(pg.geoms,key=lambda g:g.area)
        sy=(np.abs(P0[:,1])<2e-6); hassym=sy.sum()>3
        if rnd and not hassym: pg=pg.buffer(-rnd,quad_segs=6).buffer(2*rnd,quad_segs=6).buffer(-rnd,quad_segs=6)
        elif rnd:           # round everything except where the loop meets the centre line: extend beyond it first
            mir=pg; pg2=mir.buffer(-rnd,quad_segs=6).buffer(2*rnd,quad_segs=6).buffer(-rnd,quad_segs=6); near=LineString(U[sy]*m).buffer(rnd*2.5) if sy.sum()>1 else None
            pg=pg2.union(mir.intersection(near)) if near is not None else pg2
            if pg.geom_type!='Polygon': pg=max(pg.geoms,key=lambda g:g.area)
        c=np.array(pg.exterior.coords)[:-1]/m; c=c[::-1] if pg.exterior.is_ccw==(li>0) else c     # outer ccw, holes cw
        # resample: arc length in 3D, finer at corners
        c=resample(c*m,.0015,True)/m; P,N=chart.ev(c)
        w=gap/2+R; t=unit(np.roll(P,-2,0)-np.roll(P,2,0)); inn=unit(np.cross(N,t))
        # direction check using uv orientation
        uvt=np.roll(c,-2,0)-np.roll(c,2,0); left=np.c_[-uvt[:,1],uvt[:,0]]; q=chart.uv(P+inn*1e-3) if not uvloops else None
        if q is not None: 
            if np.nanmedian(((q-c)*left).sum(1))<0: inn=-inn
            sym=np.abs(P[:,1])<1e-5; Q=P+inn*w; Q[sym]=P[sym]; 
            if sym.any(): # keep points adjacent to the centre line on it
                Q[:,1]=np.maximum(Q[:,1],0)
            use=np.ones(len(Q),bool)
            if sym.any() and not sym.all():   # where an edge meets the centre line, inset the corner itself too
                n_=len(Q); Q0=Q.copy()
                for i in np.nonzero(sym)[0]:
                    for s_ in (1,-1):
                        if sym[(i+s_)%n_] or sym[(i+4*s_)%n_]: continue
                        Q[i]=Q0[(i+4*s_)%n_]*[1,0,1]; use[[(i+s_*k_)%n_ for k_ in(1,2,3)]]=False; k_=(i-s_)%n_
                        while sym[k_] and np.linalg.norm(P[k_]-P[i])<w+.0008: use[k_]=False; k_=(k_-s_)%n_
            U2=chart.uv(Q)[use]
        else:
            e=1e-4
            def dd(q): f=(chart.ev(c+q)[0]-P)/e; b=(P-chart.ev(c-q)[0])/e; w_=np.linalg.norm(np.nan_to_num(f),axis=1)>=np.linalg.norm(np.nan_to_num(b),axis=1); return np.where(w_[:,None],f,b)
            du=dd(np.array([e,0])); dv=dd(np.array([0,e])); lf=unit(left[:,:1]*du+left[:,1:]*dv); 
            if np.nanmedian((lf*inn).sum(1))<0: inn=-inn
            G=np.stack([(du*du).sum(1),(du*dv).sum(1),(dv*dv).sum(1)]); b1=(inn*du).sum(1)*w; b2=(inn*dv).sum(1)*w; det=G[0]*G[2]-G[1]**2; sym=np.abs(P[:,1])<1e-5; dU=np.c_[(G[2]*b1-G[1]*b2)/det,(G[0]*b2-G[1]*b1)/det]; dU[sym]=0; U2=c+dU
        # curvature-aware thinning
        P2,_=chart.ev(U2); ang=np.arccos(np.clip((unit(np.roll(P2,-1,0)-P2)*unit(P2-np.roll(P2,1,0))).sum(1),-1,1)); seg=np.linalg.norm(np.roll(P2,-1,0)-P2,axis=1); keep=[0];acc=0;aa=0
        sy2=np.abs(P2[:,1])<1e-5
        N2=chart.ev(U2)[1]
        for i in range(1,len(P2)):
            acc+=seg[i-1]; aa+=ang[i]
            if acc>=h or aa>.16 or (sy2[i]!=sy2[i-1]) or acc*np.linalg.norm(N2[i]-N2[keep[-1]])/8>1.6*tol: 
                if acc>.0012: keep.append(i);acc=0;aa=0
        k=np.array(keep); u=U2[k]; pq=Polygon(u*m)
        if not pq.is_valid:
            pq=pq.buffer(0); pq=max(pq.geoms,key=lambda g:g.area) if hasattr(pq,'geoms') else pq; q=np.array(pq.exterior.coords)[:-1]/m; u=q if Polygon(q).exterior.is_ccw==Polygon(u).exterior.is_ccw else q[::-1]
        L.append(u)
    LN=[];PT=None
    if len(lines) or pts is not None:
        m=np.nanmedian(np.linalg.norm(np.diff(chart.ev(L[0])[0],axis=0),axis=1)/np.maximum(np.linalg.norm(np.diff(L[0],axis=0),axis=1),1e-9)); pg=Polygon(L[0]*m,[x*m for x in L[1:]]).buffer(0).buffer(-.0035)
        for l in lines:
            g=LineString(chart.uv(l)*m).intersection(pg)
            for q in (g.geoms if hasattr(g,'geoms') else [g]):
                if q.geom_type=='LineString' and q.length>.02: LN.append(resample(np.array(q.coords),.012)/m)
        if pts is not None:
            from shapely import contains_xy
            q=chart.uv(pts)*m; PT=q[contains_xy(pg,q[:,0],q[:,1])]/m
    U,P,N,T,idx=mesh(chart,L,hmax,hmin,tol,lines=LN,pts=PT); out.add(mat,P,N,T,node)
    if rings:
        for li,i in enumerate(idx):
            p,n=P[i],N[i]; t=unit(np.roll(p,-1,0)-np.roll(p,1,0)); o=unit(np.cross(t,n)); u=U[i]; uvt=np.roll(u,-1,0)-np.roll(u,1,0); right=np.c_[uvt[:,1],-uvt[:,0]]
            if uvloops: e=1e-4; a,_=chart.ev(u+right/np.maximum(np.linalg.norm(right,axis=1,keepdims=True),1e-12)*e); sg=((a-p)*o).sum(1)
            else: sg=((chart.uv(p+o*1e-3)-u)*right).sum(1)
            if np.nanmedian(sg)<0: o=-o
            sym=np.abs(p[:,1])<1e-5
            for k_ in np.nonzero(sym)[0]:          # at the centre line the edge rolls straight on, not diagonally
                for s_ in(1,-1):
                    q_=(k_+s_)%len(p)
                    if not sym[q_] and not sym.all(): o[k_]=unit(o[q_]*[1,0,1])
            edge(out,mat,p,n,o,R,depth,sym if sym.any() else None,lip,lipmat,node,steps)
    return U,P,N,T
def grid(P,flip=False,closed_u=False,closed_v=False):
    """P[nu,nv,3] -> V,N,F with smooth normals."""
    nu,nv=P.shape[:2]; du=np.roll(P,-1,0)-np.roll(P,1,0); dv=np.roll(P,-1,1)-np.roll(P,1,1)
    if not closed_u: du[0]=P[1]-P[0]; du[-1]=P[-1]-P[-2]
    if not closed_v: dv[:,0]=P[:,1]-P[:,0]; dv[:,-1]=P[:,-1]-P[:,-2]
    N=np.cross(du,dv); L=np.linalg.norm(N,axis=-1,keepdims=True); N=np.where(L>1e-14,N/np.maximum(L,1e-14),0)
    i=np.arange(nu if closed_u else nu-1); j=np.arange(nv if closed_v else nv-1); I,J=np.meshgrid(i,j,indexing='ij'); I2=(I+1)%nu; J2=(J+1)%nv
    a,b,c,d=(I*nv+J).ravel(),(I2*nv+J).ravel(),(I2*nv+J2).ravel(),(I*nv+J2).ravel(); F=np.vstack([np.c_[a,b,c],np.c_[a,c,d]]); V=P.reshape(-1,3); N=N.reshape(-1,3)
    ar=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1); F=F[ar>1e-13]
    if flip: N=-N; F=F[:,::-1]
    return V,N,F
def frames(path,up=None,closed=False):
    """tangent, side, normal frames along a path; up: array of preferred normals or a constant vector (else parallel transport)."""
    P=np.asarray(path,float); t=unit(np.roll(P,-1,0)-np.roll(P,1,0)); 
    if not closed: t[0]=unit(P[1]-P[0]); t[-1]=unit(P[-1]-P[-2])
    if up is None:
        n=np.zeros_like(P); a=np.eye(3)[np.argmin(np.abs(t[0]))]; n[0]=unit(a-t[0]*(a@t[0]))
        for i in range(1,len(P)): v=n[i-1]-t[i]*(n[i-1]@t[i]); n[i]=unit(v)
    else: u=np.broadcast_to(np.asarray(up,float),P.shape); n=unit(u-t*(u*t).sum(1,keepdims=True))
    return t,np.cross(t,n),n
def sweep(path,prof,up=None,closed=False,pclosed=True,caps=True,scale=None):
    """profile points (a,b): a along side, b along normal."""
    P=np.asarray(path,float); t,s,n=frames(P,up,closed); q=np.asarray(prof,float); k=np.ones(len(P)) if scale is None else np.asarray(scale,float)
    G=P[:,None]+s[:,None]*(q[None,:,:1]*k[:,None,None])+n[:,None]*(q[None,:,1:]*k[:,None,None]); V,N,F=grid(G,False,closed,pclosed)
    c=G.mean(1,keepdims=True); 
    if (((G-c).reshape(-1,3)*N).sum(1)).mean()<0 and pclosed: N=-N; F=F[:,::-1]
    if caps and not closed and pclosed:
        m=len(q); 
        for e,sg in((0,-1),(len(P)-1,1)):
            r=G[e]; nn=t[e]*sg; b=len(V); V=np.vstack([V,r,r.mean(0)]); N=np.vstack([N,np.tile(nn,(m+1,1))]); i=np.arange(m); f=np.c_[b+i,b+(i+1)%m,np.full(m,b+m)]
            w=np.cross(V[f[:,1]]-V[f[:,0]],V[f[:,2]]-V[f[:,0]])@nn; f[w<0]=f[w<0][:,::-1]; F=np.vstack([F,f])
    return V,N,F
def circ(r,n=10,ry=None): a=np.linspace(0,2*np.pi,n,endpoint=False); return np.c_[r*np.cos(a),(ry or r)*np.sin(a)]
def rrect(w,h,r,k=3):   # rounded rectangle outline (ccw), centred
    q=[]
    for cx,cy,a0 in((w/2-r,h/2-r,0),(-w/2+r,h/2-r,90),(-w/2+r,-h/2+r,180),(w/2-r,-h/2+r,270)):
        for a in np.radians(a0+np.linspace(0,90,k+1)): q.append((cx+r*np.cos(a),cy+r*np.sin(a)))
    return np.array(q)
def lathe(prof,axis=(0,1,0),seg=64,crease=32,a0=0,a1=2*np.pi):
    """prof: (r,h) polyline; revolved round axis through origin; splits normals at creases."""
    p=np.asarray(prof,float); ax=unit(np.array(axis,float)); e1=unit(np.cross(ax,[0,0,1.] if abs(ax[2])<.9 else [1.,0,0])); e2=np.cross(ax,e1); full=abs(a1-a0-2*np.pi)<1e-9
    a=np.linspace(a0,a1,seg,endpoint=not full); d=np.diff(p,axis=0); d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-12); nrm=np.c_[d[:,1],-d[:,0]]; Vs=[];Ns=[];Fs=[];b=0
    runs=[[0]]
    for i in range(1,len(d)):
        if np.degrees(np.arccos(np.clip(d[i]@d[i-1],-1,1)))>crease: runs.append([i])
        else: runs[-1].append(i)
    for r in runs:
        idx=np.r_[r,r[-1]+1]; nn=np.zeros((len(idx),2)); nn[:-1]+=nrm[r]; nn[1:]+=nrm[r]; nn=unit(nn); R=np.cos(a)[:,None]*e1+np.sin(a)[:,None]*e2
        V=(p[idx,0][None,:,None]*R[:,None]+p[idx,1][None,:,None]*ax); N=(nn[:,0][None,:,None]*R[:,None]+nn[:,1][None,:,None]*ax); m=len(idx); I,J=np.meshgrid(np.arange(len(a) if full else len(a)-1),np.arange(m-1),indexing='ij'); I2=(I+1)%len(a)
        A,B,C,D=(I*m+J).ravel(),(I2*m+J).ravel(),(I2*m+J+1).ravel(),(I*m+J+1).ravel(); F=np.vstack([np.c_[A,B,C],np.c_[A,C,D]]); V=V.reshape(-1,3); N=N.reshape(-1,3)
        cr=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); k=np.linalg.norm(cr,axis=1)>1e-13; F=F[k]; cr=cr[k]; w=(cr*N[F].sum(1)).sum(1)<0; F[w]=F[w][:,::-1]; Vs.append(V);Ns.append(N);Fs.append(F+b);b+=len(V)
    return np.vstack(Vs),np.vstack(Ns),np.vstack(Fs)
def rbox(size,r=.02,n=6,bulge=0.):
    """rounded box centred at origin; size full extents; bulge puffs the faces outward."""
    sx,sy,sz=np.array(size)/2; Vs=[];Fs=[];b=0; t=np.tan(np.linspace(-np.pi/4,np.pi/4,n+1)) if bulge==0 else np.linspace(-1,1,n+1)
    for ax in range(3):
        for sg in(-1,1):
            u,v=np.meshgrid(t,t,indexing='ij'); q=np.zeros((n+1,n+1,3)); q[...,ax]=sg; q[...,(ax+1)%3]=u; q[...,(ax+2)%3]=v; i,j=np.meshgrid(np.arange(n),np.arange(n),indexing='ij'); a=(i*(n+1)+j).ravel(); f=np.vstack([np.c_[a,a+n+1,a+n+2],np.c_[a,a+n+2,a+1]]); f=f if sg>0 else f[:,::-1]; Vs.append(q.reshape(-1,3)); Fs.append(f+b); b+=(n+1)**2
    Q=np.vstack(Vs); F=np.vstack(Fs); h=np.array([sx,sy,sz]); 
    # push grid rows into the rounded rims
    def warp(c,H): rr=min(r/H,1); a=np.abs(c); return c
    P=Q*h; C=np.clip(P,-(h-r),(h-r)); D=P-C; L=np.linalg.norm(D,axis=1,keepdims=True); N=np.where(L>1e-9,D/np.maximum(L,1e-9),0); P=C+N*r
    if bulge: w=(1-(Q**2)); P=P+np.stack([np.sign(Q[:,0])*(np.abs(Q[:,0])>.999)*w[:,1]*w[:,2],np.sign(Q[:,1])*(np.abs(Q[:,1])>.999)*w[:,0]*w[:,2],np.sign(Q[:,2])*(np.abs(Q[:,2])>.999)*w[:,0]*w[:,1]],1)*bulge
    return P,F
def weld(P,F,tol=1e-6):
    k=np.round(P/tol).astype(np.int64); _,i,inv=np.unique(k,axis=0,return_index=True,return_inverse=True); F=inv.ravel()[F]; F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,2]!=F[:,0])]; return P[i],F
def vnormals(P,F):
    n=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); N=np.zeros_like(P); [np.add.at(N,F[:,i],n) for i in range(3)]; return unit(N)
def soft(P,F): P,F=weld(P,F); return P,vnormals(P,F),F
def flat_poly(poly,z=0.,q=20):      # triangulate a shapely polygon -> 2D verts, tris
    V=[];S_=[];H=[];k=0
    for g in (poly.geoms if hasattr(poly,'geoms') else [poly]):
        for i,r in enumerate([g.exterior,*g.interiors]):
            c=np.array(r.coords)[:-1]; n=len(c); V.append(c); a=np.arange(k,k+n); S_.append(np.c_[a,np.roll(a,-1)]); k+=n
            if i: H.append(np.array(Polygon(r).representative_point().coords[0]))
    d=dict(vertices=np.vstack(V),segments=np.vstack(S_)); 
    if H: d['holes']=np.array(H)
    r=tr.triangulate(d,'p'); return r['vertices'],r['triangles']

def tcols(plan,t0,t1,h=.06,da=.055):      # columns along a plan curve, denser where it bends
    t=np.linspace(t0,t1,2400); nx,ny=plan.n(t); a=np.unwrap(np.arctan2(ny,nx)); w=np.r_[0,np.cumsum(np.maximum(np.abs(np.diff(t))/h,np.abs(np.diff(a))/da))]; n=int(np.ceil(w[-1]))+1; return np.interp(np.linspace(0,w[-1],n),w,t)
def orient(V,N,F): fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); w=(fn*N[F].sum(1)).sum(1)<0; F=F.copy(); F[w]=F[w][:,::-1]; k=np.linalg.norm(fn,axis=1)>1e-14; return V,N,F[k]
def ledge(o,mat,fn,plan,te,rows,flip,ends=.02):
    """structured strip: fn(t,v); te(v) = half length for the row; ends = flange depth at both ends"""
    s=tcols(plan,-float(te(rows[0])),float(te(rows[0])))/float(te(rows[0])); C=PChart(fn,flip=flip); T_,V_=np.meshgrid(s,rows,indexing='ij'); T_=T_*np.array([float(te(v)) for v in rows])[None]
    P,N=C.ev(np.c_[T_.ravel(),V_.ravel()]); nu,nv=T_.shape; i,j=np.meshgrid(np.arange(nu-1),np.arange(nv-1),indexing='ij'); a=(i*nv+j).ravel(); F=np.vstack([np.c_[a,a+nv,a+nv+1],np.c_[a,a+nv+1,a+1]]); o.add(mat,*orient(P,N,F))
    G=P.reshape(nu,nv,3)
    for e,sg in((0,-1),(nu-1,1)):
        nx,ny=plan.n(T_[e]); inn=np.c_[nx,ny,0*nx]; t=np.array([-inn[0,1],inn[0,0],0])*0; tt=unit(G[e]-G[e-1 if e else 1]); A=np.vstack([G[e],G[e]-inn*ends]); f=np.arange(nv-1); F=np.vstack([np.c_[f,f+1,f+nv+1],np.c_[f,f+nv+1,f+nv]]); o.add(mat,*orient(A,np.tile(unit(tt.mean(0)),(2*nv,1)),F))
    b=G[:,0]; nx,ny=plan.n(T_[:,0]); A=np.vstack([b,b-np.c_[nx,ny,0*nx]*.010]); f=np.arange(nu-1); F=np.vstack([np.c_[f,f+1,f+nu+1],np.c_[f,f+nu+1,f+nu]]); o.add(mat,*orient(A,np.tile([0,0,-1.],(2*nu,1)),F))
def band(o,mat,plan,t1,zf,off):           # dark backing behind joints; zf(t)-> list of heights
    t=tcols(plan,-t1,t1); x,y=plan(t); nx,ny=plan.n(t); G=np.stack([np.c_[x-nx*off,y-ny*off,z] for z in zf(t)],1); V,N,F=grid(G); n3=np.repeat(np.c_[nx,ny,0*nx],G.shape[1],0); s=np.sign((N*n3).sum()); o.add(mat,V,N*s,F if s>0 else F[:,::-1])

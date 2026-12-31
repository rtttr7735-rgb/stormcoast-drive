# Soft shading: how much of the light each point of the car and of the floor can see.
import numpy as np, os
SKIP={'glass','lens','glassrear'}
def _basis(n):           # smooth tangent frame (Duff et al.)
    s=np.where(n[:,2]>=0,1.,-1.); a=-1/(s+n[:,2]); b=n[:,0]*n[:,1]*a
    return np.stack([1+s*n[:,0]**2*a,s*b,-s*n[:,0]],1),np.stack([b,s+n[:,1]**2*a,-n[:,1]],1)
def _dirs(k):            # cosine weighted spiral
    i=np.arange(k)+.5; r=np.sqrt(i/k); p=i*2.399963229728653; return np.c_[r*np.cos(p),r*np.sin(p),np.sqrt(1-r*r)]
_T=None; _S=None; _G=None
def _scene():
    global _S
    if _S is None:
        from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh; _S=rs.EmbreeScene(); TriangleMesh(_S,_T)
    return _S
EXT=(-3.4,3.4,-2.2,2.2)      # floor map: x0,x1,z0,z1 (metres, y up)
def _floor(a):
    P,k=a; s=_scene(); d=_dirs(k); D=np.c_[d[:,0],d[:,2],d[:,1]]; n=len(P); o=np.repeat(P,k,0).astype(np.float32); dd=np.tile(D,(n,1)).astype(np.float32); h=s.run(o,dd,query='OCCLUDED'); return (np.asarray(h).reshape(n,k)<0).mean(1)
def _job(a):
    P,N,k,eps=a; s=_scene(); d=_dirs(k); t,b=_basis(N); n=len(P); D=(d[None,:,0,None]*t[:,None]+d[None,:,1,None]*b[:,None]+d[None,:,2,None]*N[:,None]); o=(P+N*eps)[:,None]+D*1e-4
    h=np.asarray(s.run(np.broadcast_to(o,D.shape).reshape(-1,3).astype(np.float32),D.reshape(-1,3).astype(np.float32),query='OCCLUDED')).reshape(n,k)<0; v=np.ones((n,k)); dn=D[...,1]<-.02
    q=o+D*np.where(dn,-np.maximum(o[...,1],0)/np.where(dn,D[...,1],-1),0)[...,None]; G=_G; H,W=G.shape; u=np.clip((q[...,0]-EXT[0])/(EXT[1]-EXT[0])*W-.5,0,W-1.001); w=np.clip((q[...,2]-EXT[2])/(EXT[3]-EXT[2])*H-.5,0,H-1.001); i=w.astype(int); j=u.astype(int); g=G[i,j]*(1-(u-j))*(1-(w-i))+G[i,j+1]*(u-j)*(1-(w-i))+G[i+1,j]*(1-(u-j))*(w-i)+G[i+1,j+1]*(u-j)*(w-i); v=np.where(dn,g,v)
    return (h*v).mean(1)
def tris(meshes,nodes):
    from scipy.spatial.transform import Rotation as R; T=[]
    for nn,mesh,t,r,sc in nodes:
        for mat,V,N,F,_,oc in meshes[mesh]:
            if mat in SKIP: continue
            T.append((R.from_quat(r).apply(V*np.array(sc))+np.array(t))[F[oc]])
    return np.vstack(T).astype(np.float32)
def bake_ao(meshes,nodes,rays=128,procs=4,fw=340,frays=256):
    global _T,_G; from multiprocessing import Pool; from scipy.spatial.transform import Rotation as R; from scipy.ndimage import gaussian_filter
    _T=tris(meshes,nodes); W=fw; H=int(fw*(EXT[3]-EXT[2])/(EXT[1]-EXT[0])); X,Z=np.meshgrid(EXT[0]+(np.arange(W)+.5)*(EXT[1]-EXT[0])/W,EXT[2]+(np.arange(H)+.5)*(EXT[3]-EXT[2])/H); P=np.c_[X.ravel(),np.full(X.size,.0006),Z.ravel()]
    with Pool(procs) as p: f=np.concatenate(p.map(_floor,[(q,frays) for q in np.array_split(P,64)])).reshape(H,W)
    _G=gaussian_filter(f,.8); J=[];ref=[]
    # the mirrored half is sampled on both sides and keeps the brighter value, so one-sided parts leave no ghost shadow
    first={}
    for nn,mesh,t,r,sc in nodes:
        if mesh in first and mesh!='half': continue
        first[mesh]=1; turn=nn
        for p in meshes[mesh]:
            q=R.from_quat(r).apply(p[1]*np.array(sc))+np.array(t); n=R.from_quat(r).apply(p[2]*np.array(sc)); m=max(1,len(q)//4000); 
            for a,b in zip(np.array_split(q,m),np.array_split(n,m)): J.append((a,b,rays,.0012)); ref.append((p,nn))
    with Pool(procs) as p: out=p.map(_job,J,chunksize=2)
    acc={}
    for (p,nn),o in zip(ref,out): acc.setdefault(id(p),[p,{}])[1].setdefault(nn,[]).append(o)
    for p,l in acc.values(): p[4]=np.max([np.concatenate(x) for x in l.values()],0) if p[0]!='mirror' else np.ones(len(p[1]))
    return _G

# Writes the .glb file: small whole-number coordinates, plain colours that any viewer understands.
import json, struct, numpy as np
SMOOTH={'paint','chrome','glass','glassrear','glassblk','lens','lensred','smoke','hubcap','mirror','reflector'}
def _lin(h): c=[int(h[i:i+2],16)/255 for i in(1,3,5)]; return [round(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4,4) for x in c]
BASE={}
for _n,(_c,_m,_r,_a) in dict(paint=('#9c0b12',0,.35,1),gap=('#050506',0,1,1),under=('#0c0c0d',0,1,1),black=('#222326',0,.56,1),chrome=('#e9ebed',1,.07,1),mirror=('#dfe5ea',1,.02,1),steel=('#26282b',.4,.55,1),exhaust=('#4c4d4f',1,.46,1),hubcap=('#a9adb2',.55,.36,1),tyre=('#2b2b2d',0,.82,1),
    glass=('#18231f',0,.02,.34),glassrear=('#141d1a',0,.02,.46),glassblk=('#040404',0,.05,1),lens=('#c9d0d4',0,.05,.14),lensred=('#a3040c',0,.2,1),smoke=('#8a8882',0,.3,1),lensamber=('#e0620a',0,.25,1),amberbulb=('#f08a14',0,.25,1),reflector=('#e2e6e9',1,.14,1),plate=('#ecece8',0,.38,1),ink=('#0b0b0c',0,.5,1),
    seat=('#494b50',0,.96,1),cloth=('#5b5e64',0,1,1),wood=('#4a2814',0,.3,1),dash=('#393a3d',0,.74,1),button=('#1f2022',0,.5,1),strip=('#2c2d30',0,.35,1),handle=('#1b1c1e',0,.4,1),face=('#141517',0,.6,1),mark=('#f0efe9',0,.6,1),lcd=('#ff8a2a',0,.6,1),cold=('#4f8fe0',0,.6,1),belt=('#1d1e20',0,.9,1),mat=('#2b2d31',0,1,1),wheelrim=('#242527',0,.58,1),carpet=('#303236',0,1,1),headliner=('#bdbab1',0,1,1),screen=('#16301f',0,.2,1),needle=('#ff3b14',0,.6,1)).items():
    BASE[_n]=dict(pbrMetallicRoughness=dict(baseColorFactor=_lin(_c)+[_a],metallicFactor=_m,roughnessFactor=_r))
    if _a<1: BASE[_n]['alphaMode']='BLEND'
    if _n in('paint','under','black'): BASE[_n]['doubleSided']=True
def _weld(q,n,a,F):
    """join corners that are identical after rounding, drop triangles that collapse"""
    k=np.c_[q.astype(np.int32),n.astype(np.int32),a.astype(np.int32)]; _,i,v=np.unique(k,axis=0,return_index=True,return_inverse=True); v=v.ravel(); o=np.argsort(i); r=np.empty(len(o),int); r[o]=np.arange(len(o)); G=r[v][F]; i=i[o]
    p=q[i]; ok=(G[:,0]!=G[:,1])&(G[:,1]!=G[:,2])&(G[:,2]!=G[:,0])&(p[G[:,0]]!=p[G[:,1]]).any(1)&(p[G[:,1]]!=p[G[:,2]]).any(1)&(p[G[:,2]]!=p[G[:,0]]).any(1); G=G[ok]; u,w=np.unique(G,return_inverse=True); return i[u],w.reshape(-1,3)
def write(path, meshes, nodes, extras=None):
    """meshes: {name: [(material, V, N, F, AO(0..1) or None)]}; nodes: [(nodename, meshname, translation, rotation_quat, scale)]"""
    buf=bytearray(); views=[]; acc=[]; mats=[]; mi={}; G=dict(asset=dict(version='2.0',generator='audi-build'),extensionsUsed=['KHR_mesh_quantization'],extensionsRequired=['KHR_mesh_quantization'])
    def view(b,target,stride=None):
        while len(buf)%4: buf.append(0)
        v=dict(buffer=0,byteOffset=len(buf),byteLength=len(b),target=target); 
        if stride: v['byteStride']=stride
        buf.extend(b); views.append(v); return len(views)-1
    M=[]; T={}; tot=[0,0]
    for name,prims in meshes.items():
        A=np.vstack([p[1] for p in prims]); lo,hi=A.min(0),A.max(0); c=(lo+hi)/2; s=float((hi-lo).max()/2)*1.0001+1e-9; T[name]=(c,s); pr=[]
        for mat,V,N,F,AO in prims:
            if mat not in mi: mi[mat]=len(mats); mats.append(dict(name=mat,**BASE.get(mat,dict(pbrMetallicRoughness=dict(baseColorFactor=[.5,.5,.5,1],metallicFactor=0,roughnessFactor=.6)))))
            fine=mat in SMOOTH; q=np.round((V-c)/s*32767).astype('<i2'); n=np.round(np.clip(N,-1,1)*(32767 if fine else 127)).astype('<i2' if fine else 'i1'); ao=np.round(np.clip(AO if AO is not None else np.ones(len(V)),0,1)*255).astype(np.uint8)[:,None]
            i,F=_weld(q,n,ao//4,F); q,n,ao=q[i],n[i],ao[i]; L=len(i)
            a=np.zeros((L,4),'<i2'); a[:,:3]=q; b=np.zeros((L,4),n.dtype); b[:,:3]=n
            pv=view(a.tobytes(),34962,8); acc.append(dict(bufferView=pv,componentType=5122,normalized=True,count=L,type='VEC3',min=(q.min(0)).tolist(),max=(q.max(0)).tolist())); ip=len(acc)-1
            nv=view(b.tobytes(),34962,8 if fine else 4); acc.append(dict(bufferView=nv,componentType=5122 if fine else 5120,normalized=True,count=L,type='VEC3')); inn=len(acc)-1; at=dict(POSITION=ip,NORMAL=inn)
            if AO is not None: o=np.zeros((L,4),np.uint8); o[:,:3]=ao; av=view(o.tobytes(),34962,4); acc.append(dict(bufferView=av,componentType=5121,normalized=True,count=L,type='VEC3')); at['COLOR_0']=len(acc)-1
            tot[0]+=L; tot[1]+=len(F)
            t='<u2' if L<65536 else '<u4'; iv=view(F.astype(t).tobytes(),34963); acc.append(dict(bufferView=iv,componentType=5123 if L<65536 else 5125,count=int(F.size),type='SCALAR')); pr.append(dict(attributes=at,indices=len(acc)-1,material=mi[mat]))
        M.append(dict(name=name,primitives=pr))
    mn={m['name']:i for i,m in enumerate(M)}; ND=[]; top=[]
    for nn,mesh,t,r,sc in nodes:
        c,s=T[mesh]; ND.append(dict(name=nn+'_g',mesh=mn[mesh],translation=c.tolist(),scale=[s,s,s])); ND.append(dict(name=nn,children=[len(ND)-1],translation=list(map(float,t)),rotation=list(map(float,r)),scale=list(map(float,sc)))); top.append(len(ND)-1)
    G.update(scene=0,scenes=[dict(nodes=top)],nodes=ND,meshes=M,materials=mats,accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(buf))])
    if extras: G['scenes'][0]['extras']=extras
    js=json.dumps(G,separators=(',',':')).encode(); js+=b' '*(-len(js)%4); 
    while len(buf)%4: buf.append(0)
    with open(path,'wb') as f: f.write(struct.pack('<III',0x46546C67,2,12+8+len(js)+8+len(buf))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(buf),0x004E4942)+bytes(buf))
    return 12+8+len(js)+8+len(buf)

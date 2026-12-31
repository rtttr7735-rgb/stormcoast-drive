# Door handles, side mouldings, mirrors, sills and the underside.
from curves import *
from body import loop
from front import PI
yb=lambda x,z: S.W(x)+S.S(z)                       # plain body side, no scoops, no flares
def yf(x,z): P=side(bd,np.c_[np.atleast_1d(x),np.atleast_1d(z)]); return P[:,1]
RH=(lambda x:.5290+.0118*(x-.36)) if C4 else (lambda x:.542+.0142*(x-.36))
def moulding():
    o=M(); q=[(-.0135,-.002),(-.0135,.0040),(-.0120,.0068),(-.0085,.0082),(0,.0088),(.0085,.0082),(.0120,.0068),(.0135,.0040),(.0135,-.002)]
    if C4: q=[(-.0270,-.002),(-.0270,.0050),(-.0250,.0085),(-.0200,.0105),(0,.0118),(.0200,.0105),(.0250,.0085),(.0270,.0050),(.0270,-.002)]
    e=[np.interp(RH(1.0),FSH[::-1,2],FSH[::-1,0]),1.5088,2.2560]
    for a,b in((.3420,e[0]-.0030),(e[0]+.0030,e[1]-.0030),(e[1]+.0030,e[2])):
        n=max(int((b-a)/.055),3); x=np.r_[a+.0,a+.0015,a+.004,np.linspace(a+.010,b-.010,n),b-.004,b-.0015,b]; P=np.c_[x,yb(x,RH(x))+0*x,RH(x)]; P[:,1]=np.maximum(side(bd,np.c_[x,RH(x)])[:,1],yb(x,RH(x))-.0005)
        # rounded ends: shrink the section
        d=np.minimum(x-a,b-x); k=np.sqrt(np.clip(1-(1-np.clip(d/.010,0,1))**2,0,1)); N=np.c_[0*x,np.ones(len(x)),0*x]+0; t,s,nn=frames(P,N); g=np.array(q)
        G=P[:,None]+s[:,None]*(g[None,:,:1]*(.72+.28*k)[:,None,None])+nn[:,None]*(np.where(g[None,:,1:]>0,g[None,:,1:]*(.45+.55*k)[:,None,None],g[None,:,1:])); V,Nn,F=grid(G); 
        if (Nn[:,1]).mean()<0: Nn=-Nn; F=F[:,::-1]
        o.add('black',V,Nn,F)
        for j,sg in((0,-1),(len(x)-1,1)): r=G[j]; c=r.mean(0); m=len(r); f=np.c_[np.arange(m-1),np.arange(1,m),np.full(m-1,m)]; o.add('black',*orient(np.vstack([r,c]),np.tile(t[j]*sg,(m+1,1)),f))
    return o
def sillp():
    o=M(); x=np.r_[.3430,np.linspace(.36,2.255,26),2.272]; top_=yf(x,sillz(x)+.001); pr=[(.0075,.0100),(-.0050,.0100),(-.0050,.0020),(-.0052,-.0100),(-.0072,-.0260),(-.0120,-.0440),(-.0210,-.0620),(-.0330,-.0750),(-.0480,-.0835),(-.0700,-.0880),(-.1500,-.0900)]
    if C4: pr=[(.0075,.0100),(-.0050,.0100),(-.0050,.0020),(-.0052,-.0100),(-.0060,-.0500),(-.0085,-.0850),(-.0160,-.1130),(-.0300,-.1300),(-.0480,-.1390),(-.0700,-.1430),(-.1500,-.1450)]
    x0=np.interp(np.array(pr)[:,1],[-.09,.01],[.352,.340]); x1=np.interp(np.array(pr)[:,1],[-.09,.01],[2.262,2.2765]); G=np.stack([np.c_[x0[j]+(x-x[0])*(x1[j]-x0[j])/(x[-1]-x[0]),top_+a,sillz(x)+b] for j,(a,b) in enumerate(pr)],1); V,N,F=grid(G); 
    if N[:,1].mean()<0: N=-N; F=F[:,::-1]
    o.add('black',V,N,F); return o
def rcap(o,mat,c,w,h,r,prof,fn,seg=6,node='body'):
    """rounded-rect button: prof = [(inset, height), ...] from outer rim to the centre; fn(u,v,h)->points"""
    q0=rrect(w,h,r,seg); m=len(q0); rows=[]
    for ins,hh in prof:
        rr=max(r-ins,.0004); q=rrect(max(w-2*ins,.001),max(h-2*ins,.001),min(rr,(w-2*ins)/2-1e-5,(h-2*ins)/2-1e-5),seg); rows.append(fn(q[:,0]+c[0],q[:,1]+c[1],hh))
    G=np.stack(rows,0); V,N,F=grid(G,closed_v=True); n0=np.cross(fn(np.array([c[0]+.01]),np.array([c[1]]),0)-fn(np.array([c[0]]),np.array([c[1]]),0),fn(np.array([c[0]]),np.array([c[1]+.01]),0)-fn(np.array([c[0]]),np.array([c[1]]),0))[0]; up_=unit(fn(np.array([c[0]]),np.array([c[1]]),.01)-fn(np.array([c[0]]),np.array([c[1]]),0))[0]
    e=G.shape[1]; last=np.arange(len(V)-e,len(V)); cen=fn(np.array([c[0]]),np.array([c[1]]),prof[-1][1]); V=np.vstack([V,cen]); 
    if (N[-e:]@up_).mean()<0: N=-N
    N=np.vstack([N,up_]); F=np.vstack([F,np.c_[last,np.roll(last,-1),np.full(e,len(V)-1)]]); o.add(mat,*orient(V,N,F),node)
bodyfn=lambda nx=0: (lambda u,v,h: np.c_[np.full(len(u),1.)*u, yb(u,v)+h, v+h*.20])
def handles():
    o=M()
    for i,(cx,cz,w) in enumerate(((1.365,.8265,.160),(2.262,.8505,.145)) if C4 else ((1.391,.8515,.163),(2.218,.8735,.150))):
        f=bodyfn(); 
        # grip plate standing proud of the scoop, hinged along its top edge
        prof=[(.0090,-.006),(.0040,-.002),(.0012,.0030),(0,.0070),(.0006,.0095),(.0022,.0113),(.0050,.0123),(.0100,.0128),(.0160,.0130)]; rcap(o,'paint' if C4 else 'black',(cx,cz),w,.0430,.0095,prof,f)
        # finger recess seen as a dark slot under the grip
        # base plate rim
        if i==0:
            c=f(np.array([cx+.055]),np.array([cz]),np.array([.0126]))[0]; ax=unit(np.array([0,1.,.20])); V,N,F=lathe([(0,.0012),(.0062,.0012),(.0070,.0006),(.0074,-.003)],ax,26); o.add('steel',V+c,N,F); P,F=rbox((.0060,.0010,.0014),.0004,2); P,N,F=soft(P,F); o.add('gap',P+c+ax*.0012,N,F)
    return o
def flat3(o,mat,c,ex,ey,ez,w,h,r,prof,seg=6): rcap(o,mat,(0,0),w,h,r,prof,lambda u,v,hh:np.asarray(c)+np.outer(u,ex)+np.outer(v,ey)+np.asarray(ez)*hh,seg)
def repeater():
    if C4: return repeater100()
    o=M(); f=lambda u,v,h:np.c_[u,yf(u,v)+h,v]; rcap(o,'black',(.3615,.7570),.0640,.0420,.0085,[(0,-.003),(.0002,.0012),(.0014,.0020),(.0040,.0021)],f); rcap(o,'lensamber',(.3615,.7570),.0560,.0345,.0070,[(0,.0015),(.0004,.0042),(.0018,.0056),(.0050,.0064),(.0110,.0068)],f)
    f=lambda u,v,h:np.c_[u,yf(u,v)+h,v]; c=(.4000,.4870); a=np.linspace(0,2*np.pi,40,endpoint=False)
    def ov(mat,rx,rz,prof): G=np.stack([f(c[0]+(rx-i)*np.cos(a),c[1]+(rz-i)*np.sin(a),h) for i,h in prof],0); V,N,F=grid(G,closed_v=True); N=N*np.sign(N[:,1].mean()); m=40; l=np.arange(len(V)-m,len(V)); V=np.vstack([V,f(np.array([c[0]]),np.array([c[1]]),prof[-1][1])]); N=np.vstack([N,[0,1,0]]); F=np.vstack([F,np.c_[l,np.roll(l,-1),np.full(m,len(V)-1)]]); o.add(mat,*orient(V,N,F))
    ov('chrome',.0205,.0140,[(0,-.001),(.0003,.0016),(.0012,.0024),(.0022,.0024)]); ov('black',.0184,.0119,[(0,.0022),(.0002,.0027),(.0030,.0030)])
    for k in(-1.5,-.5,.5,1.5):
        t=np.linspace(0,2*np.pi,20,endpoint=False); u=c[0]+k*.0062+.0040*np.cos(t); v=c[1]+.0040*np.sin(t); P=f(u,v,.0032); V,N,F=sweep(P,circ(.0005,5),up=(0,1,0),closed=True); o.add('chrome',V,N,F)
    return o
def repeater100():     # small lamp ahead of the front door, round badge on the moulding
    o=M(); f=lambda u,v,h:np.c_[u,yf(u,v)+h,v]; rcap(o,'black',(.3820,.6670),.0470,.0350,.0080,[(0,-.003),(.0002,.0012),(.0014,.0020),(.0040,.0021)],f); rcap(o,'lensamber',(.3820,.6670),.0400,.0280,.0065,[(0,.0015),(.0004,.0042),(.0018,.0056),(.0050,.0064),(.0100,.0068)],f)
    c=np.array([.3800,float(yf(.38,.529)[0])+.0115,.5292]); m=M(); V,N,F=lathe([(0,.0022),(.0092,.0022),(.0100,.0030),(.0112,.0028),(.0118,.0010),(.0118,-.003)],(0,1.,0),36); m.add('chrome',V+c,N,F); o.merge(keep(m,c,True)); return o
def mirrors():
    o=M(); 
    # housing: superelliptic shell swept from the glass side (rear) to the nose (front)
    cy,cz=.8360,1.0115; W_,H_=.1680,.1130; a=np.linspace(0,2*np.pi,72,endpoint=False)
    def ring(x,w,h,dy,dz,e=5.): c,s=np.cos(a),np.sin(a); return np.c_[np.full(72,x)+.17*(np.sign(c)*np.abs(c)**(2/e)*w/2+dy), cy+dy+np.sign(c)*np.abs(c)**(2/e)*w/2, cz+dz+np.sign(s)*np.abs(s)**(2/e)*h/2]
    st=[(.8210,W_*.945,H_*.915,0,0,6.),(.8250,W_*.990,H_*.985,0,0,6.),(.8200,W_,H_,0,0,6.),(.8020,W_*.995,H_*.99,-.0005,0,5.5),(.7800,W_*.975,H_*.955,-.0015,-.0005,5.),(.7600,W_*.930,H_*.880,-.0035,-.001,4.4),(.7430,W_*.850,H_*.755,-.006,-.0015,3.8),(.7310,W_*.730,H_*.580,-.009,-.002,3.2),(.7240,W_*.540,H_*.360,-.012,-.002,2.8),(.7215,W_*.280,H_*.150,-.014,-.002,2.4)]
    G=np.stack([ring(*s) for s in st],0); V,N,F=grid(G,closed_v=True); c=G.mean((0,1)); 
    if ((V-c)*N).sum(1).mean()<0: N=-N; F=F[:,::-1]
    l=np.arange(len(V)-72,len(V)); V=np.vstack([V,V[l].mean(0)]); N=np.vstack([N,N[l].mean(0)]); F=np.vstack([F,np.c_[l,np.roll(l,-1),np.full(72,len(V)-1)]]); o.add('black',*orient(V,N,F))
    # mirror glass, slightly recessed
    g=ring(.8230,W_*.915,H_*.875,0,0,6.); g[:,0]-=.0060; V=np.vstack([g,g.mean(0)]); F=np.c_[np.arange(72),np.roll(np.arange(72),-1),np.full(72,72)]; n=unit(np.cross(g[18]-g[0],g[36]-g[0])); n=n*np.sign(n[0]); o.add('mirror',*orient(V,np.tile(n,(73,1)),F))
    g2=ring(.8210,W_*.945,H_*.915,0,0,6.); V,N,F=grid(np.stack([g2,g*[1,1,1]],0),closed_v=True); o.add('gap',V,N*np.sign(((V-g.mean(0))*-N).sum(1).mean()),F); o.add('gap',V,-N,F[:,::-1])
    # arm: from the housing's inner lower corner down to the foot on the door
    foot=[(.7560,.7720,1.0000),(.7420,.7540,.9960),(.7240,.7300,.9900),(.7060,.7060,.9830),(.6900,.6800,.9750)] if C4 else [(.7700,.7850,1.0030),(.7480,.7805,.9850),(.7140,.7810,.9580),(.6760,.7850,.9360),(.6400,.7840,.9180),(.6100,.7640,.8990)]
    p=smoothline(foot,.006); u=np.linspace(0,1,len(p)); q=rrect(.060,.044,.017,4); t,s,n=frames(p,(0,1,0)); k1=np.interp(u,[0,.25,.50,.80,.92,1],[1.42,1.40,1.22,1.16,1.24,1.18]); k2=np.interp(u,[0,.25,.50,.80,1],[1.10,1.10,1.0,1.10,1.15])
    G=p[:,None]+n[:,None]*(q[None,:,1:]*k2[:,None,None])+s[:,None]*(q[None,:,:1]*k1[:,None,None]); V,N,F=grid(G,closed_v=True); 
    if ((G-p[:,None]).reshape(-1,3)*N).sum(1).mean()<0: N=-N; F=F[:,::-1]
    o.add('black',V,N,F); return o
JOBS={'moulding_s':moulding,'sill_s':sillp,'handles_s':handles,'repeater_s':repeater,'mirrors_s':mirrors}

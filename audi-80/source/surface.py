# Implicit body surfaces of the B4 saloon. x rearward from front axle, y to the car's right, z up (metres).
import numpy as np
from shape import C4
from scipy.interpolate import CubicSpline
def spl(pts):
    p=np.array(pts,float); f=CubicSpline(p[:,0],p[:,1],bc_type='natural'); lo,hi=p[0,0],p[-1,0]; a,b,da,db=f(lo),f(hi),f(lo,1),f(hi,1)
    tx=np.linspace(lo,hi,int((hi-lo)/.0005)+2); ty=f(tx)
    def g(x):
        x=np.asarray(x,float); return np.interp(x,tx,ty)+np.where(x<lo,da*(x-lo),0)+np.where(x>hi,db*(x-hi),0)
    return g
def smax(a,b,k): h=np.maximum(k-np.abs(a-b),0)/k; return np.maximum(a,b)+h*h*h*k/6
def smin(a,b,k): return -smax(-a,-b,k)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*t*(t*(6*t-15)+10)
DX,DZ=.0112,.0054            # greenhouse/doors moved by this relative to the earlier B3 solution
WB=2.612
ARCH=dict(front=dict(c=(.008,.335),r=.331,a0=-74,a1=59),rear=dict(c=(2.606,.340),r=.330,a0=-80,a1=62))
def arch_curve(which,off=0.,n=60):
    A=ARCH[which]; cx,cz=A['c']; r=A['r']+off; a0,a1=np.radians(A['a0']),np.radians(A['a1']); a=np.linspace(a0,a1,n); a=np.pi/2-a
    p=np.c_[cx+r*np.cos(a),cz+r*np.sin(a)]; p=p[np.argsort(p[:,0])]
    def foot(q,t): s=(q[1]-.10)/max(-t[1],1e-6); return q+t*s
    l,rr=p[0],p[-1]; tl=np.array([-(l[1]-cz),(l[0]-cx)]); tl=tl/np.linalg.norm(tl); tl=tl if tl[1]<0 else -tl; tr=np.array([-(rr[1]-cz),(rr[0]-cx)]); tr=tr/np.linalg.norm(tr); tr=tr if tr[1]<0 else -tr
    if tl[1]>-.2: tl=np.array([-.3,-1.])/np.hypot(.3,1)
    return np.vstack([foot(l,tl),p,foot(rr,tr)])
def arch_dist(x,z):
    x,z=np.broadcast_arrays(np.asarray(x,float),np.asarray(z,float)); best=np.full(x.shape,9.)
    for w,A in ARCH.items():
        cx,cz=A['c']; best=np.minimum(best,np.where(z>cz,np.hypot(x-cx,z-cz),np.hypot(np.abs(x-cx),(z-cz)*.35))-A['r'])
    return best
W=spl([(-.95,.735),(-.80,.7600),(-.65,.7815),(-.45,.8030),(-.20,.8190),(.10,.8290),(.45,.8365),(.90,.8405),(1.40,.8425),(1.90,.8420),(2.30,.8395),(2.62,.8350),(2.92,.8240),(3.17,.8060),(3.36,.7820),(3.60,.7400)])
S=spl([(.10,-.098),(.20,-.069),(.31,-.040),(.42,-.0145),(.50,-.0035),(.58,0),(.68,-.0035),(.78,-.0165),(.865,-.0355),(.935,-.0610),(.985,-.0850),(1.055,-.125),(1.205,-.22)])
def flare(x,z): t=np.clip(1-arch_dist(x,z)/.088,0,1); return .0170*(t*t*(3-2*t))
RIDGE=lambda x:.5775+.0142*(x-.36)      # body line above the side moulding
def step(x,z): e=smooth(.300,.360,x)*(1-smooth(2.235,2.290,x)); return -.0032*(1-smooth(-.007,.001,z-RIDGE(x)))*e
HAN=((1.365,.826),(2.262,.850)) if C4 else ((1.391,.851),(2.218,.873))
def dish(x,z):
    r=0.
    for hx,hz in HAN: q=np.sqrt(((x-hx-.002)/.066)**2+((z-hz+.020)/.043)**2); r=r+.0155*(1-smooth(.30,1.0,q))
    return r
def Yb(x,z): return W(x)+S(z)+flare(x,z)+step(x,z)-dish(x,z)
ZCc=spl([(-.95,.705),(-.88,.7360),(-.80,.7680),(-.66,.8100),(-.45,.8560),(-.20,.8950),(.05,.9250),(.25,.9440),(.40,.9535),(.56,.9580),(.80,.9590),(1.5,.9700),(2.3,.9880),(2.76,.9940),(3.02,.9950),(3.22,.9930),(3.36,.9890),(3.46,.9820),(3.60,.9660)])
Crown=spl([(-.95,.018),(-.6,.020),(-.2,.020),(.2,.018),(.5,.012),(.8,.010),(2.6,.010),(3.0,.016),(3.3,.022),(3.6,.030)])
Ycr=spl([(-.86,.402),(-.80,.413),(-.70,.428),(-.50,.460),(-.20,.512),(.10,.560),(.35,.598),(.50,.618)])     # bonnet crease, half width
Mcr=spl([(-.90,.235),(-.60,.150),(-.20,.085),(.20,.035),(.50,.0)])         # extra slope outside the crease
def Zb(x,y):
    y=np.minimum(np.abs(y),1.); d=y-Ycr(x); w=.016; k=np.where(x<.55,np.maximum(Mcr(x),0),0)
    return ZCc(x)-Crown(x)*(y/.70)**2-k*.5*(d+np.sqrt(d*d+w*w))
def Xf(y,z): y=np.minimum(np.abs(y),1.); return -.8560-.200*(.727-z)+.250*y**2+.40*np.maximum(y-.60,0)**2-.0130*(1-smooth(.376,.424,y))
def Xr(y,z): y=np.minimum(np.abs(y),1.); return 3.5200-.075*(z-.707)-.085*y**2-1.7*np.maximum(y-.53,0)**2
Ktop=spl([(-.95,.12),(-.5,.150),(0,.150),(.30,.115),(.53,.065),(.80,.045),(2.4,.045),(2.80,.075),(3.05,.095),(3.55,.085)])
def f_low(P):
    x,y,z=P[...,0],np.abs(P[...,1]),P[...,2]; f=smax((y-Yb(x,z))*.985,(z-Zb(x,y))*.985,np.maximum(Ktop(x),.01)); f=smax(f,(Xf(y,z)-x)*.90,.085); return smax(f,(x-Xr(y,z))*.97,.110)
Yg0=spl([(.20,.640),(.45,.700),(.70,.7285),(1.1,.7425),(1.5,.7475),(2.0,.7440),(2.35,.7300),(2.62,.7090),(2.80,.6880),(3.0,.6560)])
def Yg(x,z): d=smax(z-.955,-.030,.040); return Yg0(x)-(.455*d+.30*d*d)-.030*smooth(1.9,2.6,x)*np.maximum(d,0)/.38
ZR=spl([(.80,1.262),(.95,1.322),(1.10,1.3595),(1.30,1.3850),(1.50,1.3955),(1.70,1.3970),(1.90,1.3915),(2.10,1.3785),(2.30,1.3570),(2.50,1.3260),(2.8,1.262)])
def Zr(x,y): return ZR(x)-.105*np.minimum(np.abs(y),1.)**2
def Xw(y,z): d=z-.945; return .3310+1.700*d+.12*d*(d-.40)+.236*np.minimum(np.abs(y),1.)**2
def Xbk(y,z): d=z-.985; y=np.minimum(np.abs(y),1.); return 3.0270-1.725*d-.18*d*(d-.36)-.205*y**2-.9*np.maximum(y-.52,0)**2
def f_up(P):
    x,y,z=P[...,0]-DX,np.abs(P[...,1]),P[...,2]-DZ; f=smax((y-Yg(x,z))*.88,z-Zr(x,y),.150); f=smax(f,(Xw(y,z)-x)*.507,.055); return smax(f,(x-Xbk(y,z))*.506,.055)
def f_body(P):
    x=P[...,0]; k=.004+.050*smooth(2.46,2.81,x)*(1-smooth(2.87,2.97,x)); return smin(f_low(P),f_up(P),k)
def grad(f,P,h=4e-4):
    g=np.stack([f(P+np.eye(3)[i]*h)-f(P-np.eye(3)[i]*h) for i in range(3)],-1); return g/np.linalg.norm(g,axis=-1,keepdims=True)
def cast(f,O,D,t0,t1,n=64,it=26):
    O,D=np.broadcast_arrays(np.asarray(O,float),np.asarray(D,float)); ts=np.linspace(t0,t1,n); v=np.stack([f(O+D*t) for t in ts],0); s=(v[:-1]>0)&(v[1:]<=0); i=s.argmax(0); ok=s.any(0)
    a=ts[i]; b=ts[np.minimum(i+1,n-1)]
    for _ in range(it):
        m=.5*(a+b); o=f(O+D*m[...,None])>0; a=np.where(o,m,a); b=np.where(o,b,m)
    r=O+D*(.5*(a+b))[...,None]; r[~ok]=np.nan; return r

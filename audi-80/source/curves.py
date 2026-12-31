# Outlines of the panels, lamps and windows as curves lying on the body surface.
import numpy as np, surface as S
from kit import *
from shape import C4, keep
lo,up,bd=S.f_low,S.f_up,S.f_body
j=lambda *a: np.vstack(a)
sl=lambda f,p,h=.003: side(f,smoothline(p,h)); tl=lambda f,p,h=.003: top(f,smoothline(p,h))
c3=lambda f,p,h=.003: snap(f,smoothline(p,h))
sillz=(lambda x:.3875-.0085*(x-.33)) if C4 else (lambda x:.3355+.0030*(x-.33))       # lower edge of the painted body
# x of the sill line at: wing end, front, middle and rear shut lines, rear arch
XA,XF,XM,XR,XB=(.340,.4695,1.5125,2.1735,2.276) if C4 else (.340,.471,1.517,2.153,2.276)
ZF,ZB=(.5735,.5990) if C4 else (.556,.5930)         # where the bumper gaps meet the arches
def rounded(a,b,r):       # two outlines that meet in a corner: the second one now begins with a round corner
    da=np.linalg.norm(a-a[-1],axis=1); db=np.linalg.norm(b-b[0],axis=1); p,q=a[da>r],b[db>r]; t=np.linspace(0,1,14)[:,None]; return p,np.vstack([snap(lo,(1-t)**2*p[-1]+2*t*(1-t)*(a[-1]+b[0])/2+t*t*q[0]),q[1:]])
# --- shut lines (car's right side, y>0) ---
FSH=sl(bd,[(.519,.9405),(.500,.905),(.485,.855),(.475,.790),(.468,.700),(.4635,.600),(.4625,.520),(.4645,.430),(XF,sillz(XF))])
MSH=sl(bd,[(1.524,.9605),(1.513,.920),(1.509,.870),(1.5095,.780),(1.510,.680),(1.5085,.570),(1.509,.460),(XM,sillz(XM))])
RSH=sl(bd,[(2.366,.9845),(2.381,.930),(2.389,.870),(2.392,.790),(2.385,.730),(2.357,.668),(2.300,.612),(2.258,.555),(2.222,.480),(2.186,.405)]+([] if C4 else [(2.153,.3405)])+[(XR,sillz(XR))]*C4)
belt=lambda x:np.interp(x,[.533,.75,1.086,1.575,2.026,2.376,2.757],[.9405,.9405,.9475,.9610,.9735,.9845,.9930])
def beltline(x0,x1): x=np.linspace(x0,x1,int(abs(x1-x0)/.004)+2); z=np.interp(x,np.linspace(.5,2.8,60),np.convolve(np.pad(belt(np.linspace(.5,2.8,60)),4,'edge'),np.ones(9)/9,'valid')); return side(bd,np.c_[x,z])
def sill(x0,x1): x=np.linspace(x0,x1,int(abs(x1-x0)/.006)+2); return side(bd,np.c_[x,sillz(x)])
def arch(which,z0,z1,off=0.):      # opening outline from front foot (z0) over the top to rear foot (z1)
    A=S.ARCH[which]; cx,cz=A['c']; r=A['r']+off; a=np.linspace(np.pi,0,160); p=np.c_[cx+r*np.cos(a),cz+r*np.sin(a)]
    f=[]; 
    if z0<cz: f=np.c_[np.full(30,cx-r),np.linspace(z0,cz,30)][:-1]
    p=p[(p[:,1]>=z0)|(p[:,0]>cx)]; p=p[(p[:,1]>=z1)|(p[:,0]<cx)]; q=[f] if len(f) else []; q.append(p)
    if z1<cz: q.append(np.c_[np.full(30,cx+r),np.linspace(cz,z1,30)][1:])
    return side(bd,np.vstack(q))
# bonnet
HS=tl(lo,[(.4315,.6885),(.250,.7015),(.070,.7055),(-.200,.6925),(-.450,.6710),(-.600,.6520),(-.680,.6455),(-.7330,.6510)])
HR=tl(lo,[(.4315,.6885),(.402,.640),(.372,.520),(.345,.390),(.318,.230),(.300,.080),(.2975,0)])
# headlamp outline (front view y,z) – inner top, along top, outer edge, bottom
HLT=front(lo,smoothline([(.4215,.7275),(.500,.7275),(.578,.7265),(.6510,.7245),(.700,.7225),(.7360,.7195)]))
HLO=c3(lo,[(-.676,.736,.7195),(-.678,.758,.680),(-.670,.772,.635),(-.6645,.7795,.586)])
HLB=front(lo,smoothline([(.7600,.5875),(.690,.5880),(.600,.5900),(.500,.5935),(.4025,.5975)]))
HLI=front(lo,smoothline([(.4215,.7275),(.414,.690),(.407,.640),(.4025,.5975)]))
if C4:                 # longer turn signal with round corners, reaching along the wing
    HLT=j(front(lo,smoothline([(.4215,.7275),(.500,.7275),(.578,.7265),(.6510,.7245),(.690,.7230)])),side(lo,smoothline([(-.665,.7215),(-.600,.7205),(-.518,.7195)])))
    HLO=side(lo,smoothline([(-.518,.7195),(-.513,.690),(-.522,.640),(-.545,.5870)])); HLB=j(side(lo,smoothline([(-.545,.5870),(-.600,.5870),(-.665,.5875)])),front(lo,smoothline([(.7560,.5876),(.690,.5880),(.600,.5900),(.500,.5935),(.4025,.5975)])))
    HLT,HLO=rounded(HLT,HLO,.026); HLO,HLB=rounded(HLO,HLB,.034)
# glass & daylight opening
WSs=c3(up,[(.497,.7075,.9445),(.580,.683,1.013),(.661,.657,1.071),(.770,.614,1.145),(.875,.574,1.212),(.980,.531,1.271),(1.072,.4935,1.3165)])
WSt=c3(up,[(1.072,.4935,1.3165),(1.060,.400,1.330),(1.049,.250,1.339),(1.042,.120,1.3435),(1.040,0,1.3445)])
BLs=c3(up,[(2.900,.6330,.9975),(2.800,.6290,1.060),(2.723,.6090,1.108),(2.630,.5820,1.165),(2.542,.5550,1.217),(2.420,.5080,1.280),(2.312,.4630,1.3265)])
BLt=c3(up,[(2.312,.4630,1.3265),(2.326,.380,1.3410),(2.338,.250,1.3500),(2.348,.110,1.3555),(2.350,0,1.3565)])
LDF=tl(bd,[(3.0270,0),(3.0225,.150),(3.0085,.300),(2.9930,.430),(2.9700,.520),(2.9450,.5830),(2.9080,.6330)])
DLf=c3(up,[(.533,.7190,.9405),(.610,.695,1.010),(.684,.668,1.072),(.790,.628,1.145),(.896,.589,1.212),(1.000,.550,1.268),(1.115,.516,1.3145),(1.214,.499,1.3365),(1.330,.496,1.3455),(1.439,.495,1.3505),(1.671,.491,1.3550),(1.850,.488,1.3550),(2.000,.483,1.3520),(2.100,.483,1.3455),(2.210,.497,1.3230),(2.330,.535,1.2680),(2.430,.572,1.2030),(2.550,.610,1.1280),(2.650,.643,1.0620),(2.757,.676,.9930)])
# tail
LS=j(tl(bd,[(2.9060,.6320),(2.9500,.6175),(3.000,.6100),(3.090,.6058),(3.200,.6050),(3.330,.6060),(3.375,.6055)]),rear(lo,smoothline([(.6035,.9660),(.5960,.9400),(.5900,.9100),(.5875,.8790)])))
LL=rear(lo,smoothline([(.5875,.8790),(.5875,.7030),(.5875,.6170)]))
TLO=c3(lo,[(3.468,.5875,.8790),(3.450,.6440,.8790),(3.424,.6830,.8790),(3.384,.7200,.8790),(3.335,.7440,.8790)])
TLs=side(lo,smoothline([(3.300,.8740),(3.2915,.8400),(3.2925,.7950),(3.3015,.7600),(3.3200,.7300),(3.3480,.7100)]))
TLB=c3(lo,[(3.362,.7560,.7040),(3.400,.7340,.7000),(3.425,.7080,.6990),(3.455,.6610,.6995),(3.480,.5875,.7030)])
if C4: TLO,TLs=rounded(TLO,TLs,.030); TLs,TLB=rounded(TLs,TLB,.026)
# feature lines that must be mesh edges: the body line above the moulding
def ridge(x0,x1):
    x=np.linspace(x0,x1,int((x1-x0)/.008)+2); return [side(bd,np.c_[x,S.RIDGE(x)+d]) for d in(-.0072,-.0050,-.0030,-.0010,.0010)]
def dishpts(k):
    hx,hz=S.HAN[k]; m=44; a=np.linspace(0,2*np.pi,m,endpoint=False); q=[(hx+.002+.066*r*np.cos(a),hz-.020+.043*r*np.sin(a)) for r in(.30,.40,.50,.60,.70,.79,.87,.94,1.0,1.06)]+[(hx+.002+.066*r*np.cos(a[::4]),hz-.020+.043*r*np.sin(a[::4])) for r in(.10,.20)]; return side(bd,np.vstack([np.c_[x,z] for x,z in q]))

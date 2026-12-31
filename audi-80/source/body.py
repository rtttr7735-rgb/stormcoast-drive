# Outer panels: wings, bonnet, doors, sides with the roof, boot lid.
import numpy as np
from curves import *
def loop(*segs):
    P=np.vstack(segs); P=P[np.isfinite(P).all(1)]; k=np.r_[True,np.linalg.norm(np.diff(P,axis=0),axis=1)>4e-4]; P=P[k]
    if np.linalg.norm(P[0]-P[-1])<4e-4: P=P[:-1]
    return P
mid=lambda f,x0,x1,h=.004: top(f,np.c_[np.linspace(x0,x1,int(abs(x1-x0)/h)+2),np.zeros(int(abs(x1-x0)/h)+2)])
def fender():
    o=M(); C=Chart(lo,(-.05,0,.45),(0,1,.15)); b=side(lo,smoothline([*([(-.539,.5668),(-.40,.5700),(-.2475,ZF)] if C4 else [(-.658,.5665),(-.55,.5660),(-.40,.5625),(-.2475,.5560)])]))
    l=loop(HS,HLT[HLT[:,1]>.6512],HLO,b,arch('front',ZF,sillz(XA)),sill(XA,XF),FSH[::-1],c3(bd,[(.519,.722,.9405),(.4975,.7085,.9430),(.4315,.6885,.9425)])); panel(o,'paint',C,[l],hmax=.035,lines=ridge(.30,.47)); return o
def bonnet():
    o=M(); C=Chart(lo,(-.15,0,.40),(-.35,0,1)); bot=front(lo,smoothline([(.4000,.5890),(.3920,.5790),(.3760,.5700),(.340,.5650),(.250,.5630),(.120,.5625),(0,.5625)]))
    g=front(lo,smoothline([(0,.5885),(.200,.5885),(.3180,.5890),(.3400,.5940),(.3500,.6080),(.3620,.6600),(.3735,.7130),(.3720,.7270),(.3560,.7355),(.200,.7375),(0,.7385)],.002)); g[0,1]=g[-1,1]=0
    cz=lambda z0,z1:front(lo,np.c_[np.zeros(12),np.linspace(z0,z1,12)])
    P0=g[-1]; x=np.linspace(P0[0]+.002,.2975,260); m=np.vstack([front(lo,np.c_[np.zeros(20),np.linspace(.7385,.752,20)]),top(lo,np.c_[x,np.zeros(260)])]); m=m[np.r_[True,np.diff(m[:,0])>0]]
    l=loop(HR[::-1],HS,HLT[(HLT[:,1]<.6500)][::-1],HLI,bot,cz(.5625,.5885),g,m); panel(o,'paint',C,[l],hmax=.035,tol=8e-5); return o
def doorF():
    o=M(); C=Chart(bd,(1.0,0,.60),(0,1,0)); l=loop(FSH,sill(XF,XM),MSH[::-1],beltline(1.524,.519)); panel(o,'paint',C,[l],hmax=.045,lines=ridge(.45,1.52),pts=dishpts(0)); return o
def doorR():
    o=M(); C=Chart(bd,(1.9,0,.60),(0,1,0)); l=loop(MSH,sill(XM,XR),RSH[::-1],beltline(2.366,1.524)); panel(o,'paint',C,[l],hmax=.045,lines=ridge(1.50,2.29),pts=dishpts(1)); return o
FUEL=lambda:sl(bd,[(2.722,.777),(2.715,.840),(2.716,.895)]),
def bodyside(flap=False):
    o=M(); C=Chart(bd,(2.0,0,.45),(0,1,0)); b=j(side(lo,smoothline([(2.8330,ZB),(3.00,.5920),(3.20,.5945),(3.300,.5970)])),c3(lo,[(3.340,.773,.5990),(3.400,.728,.6040),(3.445,.668,.6110),(3.4760,.5875,.6170)]))
    l=loop(WSt[::-1],WSs[::-1],c3(up,[(.4975,.7085,.9430),(.533,.719,.9405)]),DLf,beltline(2.755,2.368),RSH,sill(XR,XB),arch('rear',sillz(XB),ZB),b,LL[::-1][LL[::-1][:,2]<.7030],TLB[::-1],TLs[::-1],TLO[::-1],LS[::-1],BLs,BLt,mid(bd,2.350,1.040))
    H=[l]
    if flap:
        a=smoothline([(2.7100,.8400),(2.7140,.7900),(2.7300,.7780),(2.7920,.7740),(2.8520,.7780),(2.8680,.7900),(2.8720,.8400),(2.8680,.8900),(2.8520,.9020),(2.7920,.9060),(2.7300,.9020),(2.7140,.8900),(2.7100,.8400)],.002)[:-1]; a=(a-[2.791,.840])*[.89,1.10]+[2.934,.770] if C4 else a; h=side(bd,a); H.append(h)
        panel(o,'paint',Chart(bd,(2.8,0,.80),(0,1,0)),[h],gap=.003,rnd=.016 if C4 else .004,hmax=.03,node='body')
    panel(o,'paint',C,H,hmax=.045); return o
def lid():
    o=M(); C=Chart(bd,(3.05,0,.45),(.5,0,1)); t=rear(lo,np.c_[np.linspace(.5875,0,150),np.full(150,.8790)]); cz=rear(lo,np.c_[np.zeros(30),np.linspace(.8790,.955,30)]); x=np.linspace(cz[-1][0]-.002,3.027,120); m=np.vstack([cz,top(lo,np.c_[x,np.zeros(120)])]); m=m[np.r_[True,np.diff(m[:,0])<0]]; m[:,1]=0
    l=loop(LDF,LS[2:],t,m); panel(o,'paint',C,[l],hmax=.035)
    b=loop(LL[LL[:,2]<.7030],rear(lo,smoothline([(.5875,.6170),(.45,.6185),(.30,.6195),(0,.6200)])),rear(lo,np.c_[np.zeros(20),np.linspace(.6200,.7000,20)]),rear(lo,np.c_[np.linspace(0,.5875,150),np.linspace(.7000,.7030,150)])); panel(o,'paint',Chart(lo,(3.0,0,.65),(1,0,0)),[b],hmax=.035); return o
JOBS=dict(fender=fender,bonnet=bonnet,doorF=doorF,doorR=doorR,sideL=bodyside,sideR=lambda:bodyside(True),lid=lid)

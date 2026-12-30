import pickle,cv2,numpy as np,sys
from shapely.geometry import box
D=pickle.load(open("/tmp/faca.pkl","rb")); x0,z0,x1,z1,s=map(float,sys.argv[1:6]); W,H=int((x1-x0)*s),int((z1-z0)*s); im=np.full((H,W,3),30,np.uint8); v=box(x0,z0,x1,z1)
T=lambda q:np.array([[(p[0]-x0)*s,(p[1]-z0)*s] for p in q]).astype(np.int32)
def fill(g,c):
    for q in getattr(g,"geoms",[g]):
        if q.geom_type=="Polygon" and q.intersects(v): cv2.fillPoly(im,[T(q.exterior.coords)]+[T(i.coords) for i in q.interiors],c)
for k,c in (("grass",(50,90,50)),("patio",(80,90,100)),("walk",(150,150,150)),("floor",(120,80,130)),("conc",(130,120,90)),("water",(160,100,40))): fill(D["LAY"][k].intersection(v),c)
fill(D["S"].intersection(v),(45,45,45))
C=[(95,95,105),(60,120,230),(70,170,200),(60,200,90),(0,0,255),(70,70,80),(255,80,200),(180,120,60)]
for ce,l in D["far"].items():
    if not v.intersects(box(ce[0]*96-30,ce[1]*96-30,ce[0]*96+126,ce[1]*96+126)): continue
    for r,f,st,wk,tn,rf,e in l:
        cv2.fillPoly(im,[T(r)],C[st]); cv2.polylines(im,[T(r)],True,(0,0,0),1)
        for i,k in enumerate(e):
            if k==2 and s>1.4: cv2.line(im,tuple(T([r[i]])[0].tolist()),tuple(T([r[(i+1)%len(r)]])[0].tolist()),(255,255,255),2)
for r in D["roads"]: cv2.polylines(im,[T(r["g"].coords)],False,(0,220,255) if r["k"] not in("footway","path","track","cycleway") else (0,120,0),1)
for r in D["rail"]: cv2.polylines(im,[T(r.coords)],False,(0,0,255),2)
cv2.imwrite(sys.argv[6],im)

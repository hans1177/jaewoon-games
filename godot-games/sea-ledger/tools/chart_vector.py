#!/usr/bin/env python3
"""확대해도 깨지지 않는 세계 해도: 자연지리 공개 자료(Natural Earth, 퍼블릭 도메인)를 메르카토르 선·면으로 굽는다.
사용: python3 chart_vector.py <geojson 폴더> <프로젝트 폴더>
나오는 것: data/chart.bin (세 단계 자세함: 땅 면·해안선·강), data/chart_names.json (바다 이름·해역 조각·산·숲 자리), assets/ui/chart/chart_field.png (해안까지 거리·깊이·해역 번호)
해역 27조각의 이름·항구는 원판 SeaAreas.luau, 여섯 권역은 원판 Regions.luau 그대로."""
import json,sys,os,math,struct,heapq,re,zlib,warnings; warnings.filterwarnings('ignore')
import numpy as np
from shapely.geometry import shape,box,Point,LineString,MultiLineString
from shapely.ops import unary_union,transform
from shapely import make_valid,prepare,contains_xy
import mapbox_earcut as earcut
from PIL import Image,ImageDraw
from scipy import ndimage as nd
SRC,G=sys.argv[1:3]; LUAU=sys.argv[3] if len(sys.argv)>3 else None
N,S_=80.,-60.; my=lambda la:.5-np.log(np.tan(np.pi/4+np.radians(la)/2))/(2*np.pi); Y0,Y1=float(my(N)),float(my(S_))
def proj(x,y,z=None): x=np.asarray(x,float); y=np.clip(np.asarray(y,float),-84,84); return (x+180)/360,my(y)
load=lambda n:json.load(open(f'{SRC}/{n}.geojson'))['features']
def geoms(n,f=lambda p:True):
    o=[]
    for q in load(n):
        if q['geometry'] and f(q['properties']): o.append(make_valid(transform(proj,make_valid(shape(q['geometry'])))))
    return o
world=box(0,Y0,1,Y1); D=1/360
prop=lambda p,k:p.get(k,p.get(k.upper()))
print('땅'); land10=unary_union(geoms('ne_10m_land')+geoms('ne_10m_minor_islands')); land50=unary_union(geoms('ne_50m_land'))
lk=lambda r:unary_union([g for g in geoms('ne_10m_lakes',lambda p:'eservoir' not in str(prop(p,'featurecla')) and (prop(p,'scalerank') or 0)<=r)])
LOD=[(land50.difference(lk(0)),.10*D,1,1,2.0),(land10.difference(lk(2)),.030*D,12,6,5.0),(land10.difference(lk(6)),.0075*D,36,18,9.)]   # (땅, 줄임, 가로 칸, 세로 칸, 강 등급)
rivers=[(prop(q['properties'],'scalerank'),transform(proj,shape(q['geometry']))) for q in load('ne_10m_rivers_lake_centerlines') if q['geometry'] and str(prop(q['properties'],'featurecla')).startswith(('River','Lake'))]
def polys(g): return [p for p in (g.geoms if hasattr(g,'geoms') else [g]) if p.geom_type=='Polygon' and p.area>0]
def lines(g):
    if g.is_empty: return []
    if g.geom_type=='LineString': return [g]
    return [l for q in getattr(g,'geoms',[]) for l in lines(q)]
blob=bytearray(); head={'y0':Y0,'y1':Y1,'lods':[]}
for li,(lg,tol,nx,ny,rk) in enumerate(LOD):
    g=make_valid(lg.intersection(world).simplify(tol)); mn=(.28*D)**2 if li==0 else (.085*D)**2 if li==1 else (.012*D)**2; P=[p for p in polys(g) if p.area>mn]; tiles=[]
    from shapely.strtree import STRtree
    T=STRtree(P); B=[p.boundary for p in P]; TB=STRtree(B); RV=[r.simplify(tol*1.2) for k,r in rivers if k is not None and k<=rk]; TR=STRtree(RV); tp=tl=0
    for j in range(ny):
        for i in range(nx):
            x0,x1=i/nx,(i+1)/nx; y0,y1=Y0+(Y1-Y0)*j/ny,Y0+(Y1-Y0)*(j+1)/ny; bx=box(x0,y0,x1,y1); q=lambda V:np.stack([np.clip(np.round((V[:,0]-x0)/(x1-x0)*65535),0,65535),np.clip(np.round((V[:,1]-y0)/(y1-y0)*65535),0,65535)],1).astype('<u2')
            vs,ts,n=[],[],0
            for k in T.query(bx):
                for p in polys(make_valid(P[k].intersection(bx))):
                    rs=[np.array(p.exterior.coords)[:-1]]+[np.array(r.coords)[:-1] for r in p.interiors]; V=np.concatenate(rs); e=np.cumsum([len(r) for r in rs]).astype(np.uint32); t=earcut.triangulate_float64((V-[x0,y0])*1e4,e); vs.append(q(V)); ts.append(t.astype('<u4')+n); n+=len(V)
            def strips(tree,L):   # 굵기를 화면에서 정하는 띠: 점마다 두 꼭짓점 + 옆 방향
                vs_,uv,ix_,n_=[],[],[],0
                for k in tree.query(bx):
                    for l in lines(L[k].intersection(bx)):
                        P_=np.array(l.coords); P_=P_[np.r_[True,np.linalg.norm(np.diff(P_,axis=0),axis=1)>1e-9]]
                        if len(P_)<2: continue
                        d_=np.diff(P_,axis=0); d_/=np.linalg.norm(d_,axis=1,keepdims=True); m_=np.stack([-d_[:,1],d_[:,0]],1); a_=np.vstack([m_[:1],m_]); b_=np.vstack([m_,m_[-1:]])
                        if np.allclose(P_[0],P_[-1]): a_[0]=m_[-1]; b_[-1]=m_[0]
                        t_=a_+b_; t_/=np.maximum(np.linalg.norm(t_,axis=1,keepdims=True),1e-6); t_=t_/np.maximum((t_*a_).sum(1,keepdims=True),.55); t_=np.round(t_*32)/32; q_=q(P_)/65535.; vs_.append(np.repeat(q_,2,0)); u_=np.empty((2*len(P_),2)); u_[0::2]=t_; u_[1::2]=-t_; uv.append(u_); r_=np.arange(len(P_)-1)*2+n_; ix_.append(np.stack([r_,r_+1,r_+2,r_+1,r_+3,r_+2],1).ravel()); n_+=2*len(P_)
                return (np.concatenate(vs_).astype('<f4'),np.concatenate(uv).astype('<f4'),np.concatenate(ix_).astype('<i4')) if vs_ else None
            c_=strips(TB,B); w_=strips(TR,RV)
            if not vs and not w_: continue
            V=(np.concatenate(vs)/65535.).astype('<f4') if vs else np.zeros((0,2),'<f4'); I=np.concatenate(ts).astype('<i4') if ts else np.zeros(0,'<i4'); raw=V.tobytes()+I.tobytes(); d={'r':[round(x0,7),round(y0,7),round(x1,7),round(y1,7)],'n':[len(V),len(I)]+[len(x) for z_ in(c_,w_) for x in((z_[0],z_[2]) if z_ else ((),()))]}
            for z_ in(c_,w_):
                if z_: raw+=z_[0].tobytes()+z_[1].tobytes()+z_[2].tobytes()
            z=zlib.compress(raw,9); d['z']=[len(blob),len(z),len(raw)]; blob.extend(z); tiles.append(d); tp+=len(I)//3; tl+=(len(c_[0])//2 if c_ else 0)
    head['lods'].append({'nx':nx,'ny':ny,'t':tiles}); print('단계',li,'칸',len(tiles),'삼각형',tp,'해안 점',tl)
h=json.dumps(head,separators=(',',':')).encode(); h+=b' '*(-len(h)%4); open(G+'/data/chart.bin','wb').write(b'SLC1'+struct.pack('<I',len(h))+h+bytes(blob)); print('chart.bin',(len(h)+len(blob))//1024,'KB')
# ---------- 거리·깊이·해역 ----------
W=4096; H=int(W*(Y1-Y0)); SS=2; im=Image.new('L',(W*SS,H*SS)); dr=ImageDraw.Draw(im)
def ras(dr,g,s,v):
    for p in polys(g):
        dr.polygon([(x*s,(y-Y0)*s) for x,y in p.exterior.coords],fill=v)
        for r in p.interiors: dr.polygon([(x*s,(y-Y0)*s) for x,y in r.coords],fill=0)
for p in sorted(polys(LOD[1][0].intersection(world).simplify(.01*D)),key=lambda p:-p.area): ras(dr,p,W*SS,255)
a=np.array(im)>127; ds=nd.distance_transform_edt(~a)/SS; dl=nd.distance_transform_edt(a)/SS; pick=lambda q:np.array(Image.fromarray(q.astype('f4')).resize((W,H),Image.BOX)); ds,dl=pick(ds),pick(dl); sea=pick(a.astype(float))<.5
sh=Image.new('L',(W,H)); ras(ImageDraw.Draw(sh),unary_union(geoms('ne_10m_bathymetry_K_200')).intersection(world),W,255); deep=nd.gaussian_filter((np.array(sh)>127).astype(float),7)   # 200m 보다 깊은 바다
PT=json.load(open(G+'/data/ports.json'))['Ports']; src=open(LUAU).read(); areas=dict(re.findall(r'^\t(\w+) = "([a-z_ ]+)",$',src[src.index('SeaAreas.PORTS'):src.index('local byPort')],re.M)); info={k:(n,s) for k,n,s in re.findall(r'^\t(\w+) = \{ "([^"]+)", "([^"]+)" \},',src[src.index('SeaAreas.INFO'):],re.M)}; ids=list(areas); assert len(ids)==27 and set(info)==set(ids),(len(ids),len(info))
w=1440; hh=int(w*(Y1-Y0)); sm=np.array(Image.fromarray((sea*255).astype('u1')).resize((w,hh),Image.BOX))>90; dist=np.full((hh,w),1e9); own=np.full((hh,w),-1); pq=[]; latc=np.cos(2*np.arctan(np.exp((.5-(Y0+(np.arange(hh)+.5)/w))*2*np.pi))-np.pi/2)
xy=lambda p:(int((p['lon']+180)/360*w)%w,int((float(my(p['lat']))-Y0)*w)); ys,xs=np.nonzero(sm)
for k,i in enumerate(ids):
    for pid in areas[i].split():
        if pid not in PT: print('항구 없음',pid); continue
        x,y=xy(PT[pid]); n=np.argmin((xs-x)**2+(ys-y)**2); heapq.heappush(pq,(0.,int(ys[n]),int(xs[n]),k))
while pq:
    d,y,x,k=heapq.heappop(pq)
    if d>=dist[y,x]: continue
    dist[y,x]=d; own[y,x]=k
    for dy,dx,c in((0,1,1),(0,-1,1),(1,0,1),(-1,0,1),(1,1,1.414),(1,-1,1.414),(-1,1,1.414),(-1,-1,1.414)):
        yy,xx=y+dy,(x+dx)%w
        if 0<=yy<hh and sm[yy,xx] and own[yy,xx]<0:
            nd_=d+c*latc[y]*.25
            if nd_<dist[yy,xx] and nd_<34: heapq.heappush(pq,(nd_,yy,xx,k))
ix=nd.distance_transform_edt(own<0,return_distances=False,return_indices=True); far=(own<0)&sm; full=own[ix[0],ix[1]]; full=np.where(far,-1,full)   # 땅도 가까운 해역에 붙인다(누르기 쉽게)
sq=lambda q:np.clip(255*np.sqrt(np.clip(q,0,64)/64),0,255); O=np.stack([sq(ds),sq(dl),deep*255],-1).astype('u1'); os.makedirs(G+'/assets/ui/chart',exist_ok=True); Image.fromarray(O).save(G+'/assets/ui/chart/chart_field.png',optimize=True); Image.fromarray(((full+1)*8).astype('u1')).save(G+'/assets/ui/chart/chart_zone.png',optimize=True)
# 해역 경계선(부드럽게) — 바다 위만
def chaikin(P,k=3):
    for _ in range(k): Q=np.empty((2*len(P)-2,2)); Q[0::2]=P[:-1]*.75+P[1:]*.25; Q[1::2]=P[:-1]*.25+P[1:]*.75; P=np.vstack([P[:1],Q,P[-1:]])
    return P
seg=[]
for y in range(hh-1):
    for x in range(w-1):
        if own[y,x]!=own[y,x+1] and sm[y,x] and sm[y,x+1]: seg.append(((x+1,y),(x+1,y+1)))
        if own[y,x]!=own[y+1,x] and sm[y,x] and sm[y+1,x]: seg.append(((x,y+1),(x+1,y+1)))
from shapely.ops import linemerge
bd=[]
for l in lines(linemerge([LineString(s) for s in seg])):
    if l.length<5: continue
    P=chaikin(np.array(l.simplify(1.6).coords))/w; P[:,1]+=Y0; bd.append([[round(float(a_),5),round(float(b_),5)] for a_,b_ in LineString(P).simplify(.00012).coords])
# 이름 자리: 해역마다 해안에서 가장 먼 물 한가운데
reg={'europe':'north_sea baltic channel biscay iberian_atlantic med_west med_east','w_africa':'west_africa atlantic_islands','new_world':'caribbean gulf_mexico brazil north_atlantic_america','indian':'red_sea arabian swahili cape malabar bengal','far_east':'malacca spice_islands south_china east_china japan_sea','pacific':'pacific_south_america south_pacific north_pacific'}; rof={a:r for r,v in reg.items() for a in v.split()}
ed=nd.distance_transform_edt(np.pad(np.where(sm,own,-9)[None]==np.arange(27)[:,None,None],((0,0),(1,1),(1,1))),sampling=(1e6,1,1))[:,1:-1,1:-1] if False else None; Z=[]
for k,i in enumerate(ids):
    m=np.pad(own==k,1); e=nd.distance_transform_edt(m)[1:-1,1:-1]; e=e*np.exp(-(dist/14)**2*(dist<1e8)) if True else e; y,x=np.unravel_index(np.argmax(e),e.shape); yy,xx=np.nonzero(own==k); near=dist[yy,xx]<np.percentile(dist[yy,xx],70); lo=np.unwrap((xx[near]/w)*2*np.pi)/2/np.pi
    Z.append({'id':i,'region':rof[i],'ports':[p for p in areas[i].split() if p in PT],'at':[round((x+.5)/w,5),round((y+.5)/w+Y0,5)],'room':round(float(e[y,x])/w,5),'box':[round(float(np.percentile(xx[near]/w,3)),4),round(float(np.percentile(yy[near]/w+Y0,3)),4),round(float(np.percentile(xx[near]/w,97)),4),round(float(np.percentile(yy[near]/w+Y0,97)),4)],'ko':info[i][0],'story':info[i][1]})
CLS={'ocean':'ocean','sea':'sea','gulf':'gulf','bay':'gulf','lagoon':'gulf','fjord':'gulf','inlet':'gulf','strait':'strait','channel':'strait','sound':'strait'}; NM=[]
for q in load('ne_10m_geography_marine_polys'):
    p=q['properties']; c=CLS.get(p['featurecla']); 
    if not c or not p.get('name_en'): continue
    g=make_valid(transform(proj,make_valid(shape(q['geometry'])))).intersection(world)
    if g.is_empty: continue
    b=max(polys(g),key=lambda t:t.area,default=None)
    if b is None: continue
    from shapely import maximum_inscribed_circle
    ci=maximum_inscribed_circle(b.simplify(.02*D),tolerance=.0002); c0=ci.coords[0]; en=p['name_en']; ko=p.get('name_ko') or ''
    if en=='Sea of Japan': en='East Sea / Sea of Japan'
    NM.append([c,round(c0[0],5),round(c0[1],5),round(ci.length,5),p.get('min_label') or 5,ko,en,p.get('name_ja') or en,p.get('name_zh') or en])
# 산·숲·모래 자리: 단계마다 고른 간격
RG=load('ne_10m_geography_regions_polys'); pick2=lambda c:unary_union([make_valid(transform(proj,make_valid(shape(q['geometry'])))) for q in RG if q['geometry'] and prop(q['properties'],'featurecla') in c]); mt=pick2(('Range/mtn','Foothills')); de=pick2(('Desert',)); L1=LOD[1][0]
bx=lambda *a:box(*[float(v) for v in(*proj(a[0],a[3]),*proj(a[2],a[1]))]); fo=unary_union([bx(*r) for r in((28,54,140,66),(-128,48,-60,62),(12,57,32,66),(-75,-13,-48,4),(9,-6,30,5),(95,-8,120,18),(120,-9,150,-2),(-12,5,8,8),(-90,33,-72,46),(-123,40,-119,50),(8,48,28,54),(100,24,118,31),(126,36,145,45),(143,-38,151,-20),(-92,12,-84,18),(73,9,77,16))]).difference(mt.buffer(.002)).difference(de)
rng=np.random.default_rng(1517); GL=[]
for li,sp in enumerate((.0125,.0052,.0021)):
    row=[]
    for kind,area,mul in((0,mt,.80),(1,fo,1.25),(2,de,2.2)):
        a_=area.intersection(L1).intersection(world); prepare(a_); s=sp*mul; X,Y=np.meshgrid(np.arange(0,1,s),np.arange(Y0,Y1,s*.62)); X=X+(np.arange(X.shape[0])%2)[:,None]*s*.5+rng.uniform(-.3,.3,X.shape)*s; Y=Y+rng.uniform(-.22,.22,X.shape)*s; ok=contains_xy(a_,X,Y); ok&=contains_xy(L1,X-s*.25,Y)&contains_xy(L1,X+s*.25,Y)
        if kind: ok&=rng.random(X.shape)<(.62 if kind==1 else .5)
        for x,y in zip(X[ok],Y[ok]): row.append([round(float(x),5),round(float(y),5),kind,int(rng.integers(0,4)),round(float(rng.uniform(.8,1.2)),2)])
    row.sort(key=lambda r:r[1]); GL.append(row); print('그림 자리',li,len(row))
json.dump({'zones':Z,'edges':bd,'names':NM,'glyphs':GL},open(G+'/data/chart_names.json','w'),ensure_ascii=False,separators=(',',':')); print('해역',len(Z),'경계',len(bd),'바다 이름',len(NM),os.path.getsize(G+'/data/chart_names.json')//1024,'KB')

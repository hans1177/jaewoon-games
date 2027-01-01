import sys,struct
from mhlib import *
from motion import *
from scipy.spatial import cKDTree
RJ=json.load(open(D+'rigs/standard/rig.game_engine.json')); WJ=json.load(open(D+'rigs/standard/weights.game_engine.json'))['weights']
S=0.1
def order():
    o=[];l=dict(RJ)
    def go(n):
        o.append(n)
        for c in RJ:
            if RJ[c]['parent']==n: go(c)
    go('Root'); return o
NAMES=order(); JI={n:i for i,n in enumerate(NAMES)}
W=np.zeros((NV,len(NAMES)))
for n,l in WJ.items():
    if n in JI:
        for v,w in l: W[v,JI[n]]=w
W/=np.maximum(W.sum(1,keepdims=True),1e-9)
JV={}
for q,g in zip(BF,BG):
    if g.startswith('joint'): JV.setdefault(g,set()).update(a for a,_ in q)
def both(n): return target(n.replace('*','l'))+target(n.replace('*','r')) if '*' in n else target(n)
# 이름: (줄이는 쪽, 늘리는 쪽) — 없으면 한쪽만
MORPH={'face_wide':(['head/head-fat-decr'],['head/head-fat-incr']),'face_long':(['head/head-scale-vert-decr'],['head/head-scale-vert-incr']),
 'jaw':(['chin/chin-width-decr'],['chin/chin-width-incr']),'chin':(['chin/chin-height-decr','chin/chin-prominent-decr'],['chin/chin-height-incr','chin/chin-prominent-incr']),
 'cheek':(['cheek/*-cheek-bones-decr','cheek/*-cheek-volume-decr'],['cheek/*-cheek-bones-incr']),
 'nose_wide':(['nose/nose-scale-horiz-decr'],['nose/nose-scale-horiz-incr']),'nose_long':(['nose/nose-scale-depth-decr'],['nose/nose-scale-depth-incr']),'nose_bridge':(['nose/nose-curve-concave'],['nose/nose-hump-incr']),
 'eye_size':(['eyes/*-eye-scale-decr'],['eyes/*-eye-scale-incr']),'eye_gap':(['eyes/*-eye-trans-in'],['eyes/*-eye-trans-out']),'eye_tilt':(['eyes/*-eye-corner2-down'],['eyes/*-eye-corner2-up']),
 'brow':(['eyebrows/eyebrows-trans-down'],['eyebrows/eyebrows-trans-up']),'mouth_wide':(['mouth/mouth-scale-horiz-decr'],['mouth/mouth-scale-horiz-incr']),
 'lips':(['mouth/mouth-lowerlip-volume-decr','mouth/mouth-upperlip-volume-decr'],['mouth/mouth-lowerlip-volume-incr','mouth/mouth-upperlip-volume-incr']),
 # 문화·사람마다 다른 결: 눈꺼풀·눈구석·이마·코끝·콧방울·콧부리·볼·턱선·입꼬리·귀·눈밑
 'eye_fold':(['eyes/*-eye-epicanthus-out'],['eyes/*-eye-epicanthus-in']),'eye_lid':(['eyes/*-eye-eyefold-up','eyes/*-eye-eyefold-concave'],['eyes/*-eye-eyefold-down','eyes/*-eye-eyefold-convex']),
 'eye_open':(['eyes/*-eye-height2-decr'],['eyes/*-eye-height2-incr']),'eye_deep':(['eyes/*-eye-push1-out'],['eyes/*-eye-push1-in','eyebrows/eyebrows-trans-forward']),
 'brow_angle':(['eyebrows/eyebrows-angle-down'],['eyebrows/eyebrows-angle-up']),'forehead':(['forehead/forehead-scale-vert-decr'],['forehead/forehead-scale-vert-incr']),'forehead_round':(['forehead/forehead-trans-backward'],['forehead/forehead-nubian-incr']),
 'nose_tip':(['nose/nose-point-down'],['nose/nose-point-up']),'nostril':(['nose/nose-flaring-decr','nose/nose-nostrils-width-decr'],['nose/nose-flaring-incr','nose/nose-nostrils-width-incr']),'nose_root':(['nose/nose-width1-decr'],['nose/nose-width1-incr']),
 'cheek_full':(['cheek/*-cheek-inner-decr'],['cheek/*-cheek-volume-incr']),'jaw_line':(['chin/chin-jaw-drop-decr','chin/chin-triangle'],['chin/chin-jaw-drop-incr','chin/chin-bones-incr']),
 'mouth_corner':(['mouth/mouth-angles-down'],['mouth/mouth-angles-up']),'ear':(['ears/*-ear-scale-decr'],['ears/*-ear-scale-incr','ears/*-ear-wing-incr']),'eye_bag':([],['eyes/*-eye-bag-incr'])}
def rig_of(V):
    h={};t={}
    for n in NAMES:
        for k,o in (('head',h),('tail',t)):
            e=RJ[n][k]
            o[n]=(V[list(JV[e['cube_name']])].mean(0) if e['strategy']=='CUBE' else V[e['vertex_indices']].mean(0))*S
    gy=V[list(JV['joint-ground'])].mean(0)*S
    h['Root']=np.array([0,gy[1],0]); return {'names':NAMES,'parent':{n:RJ[n]['parent'] for n in NAMES},'head':h,'tail':t}
class Glb:
    def __init__(s): s.b=bytearray(); s.j={'asset':{'version':'2.0','generator':'sea-ledger human builder'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[],'meshes':[],'accessors':[],'bufferViews':[],'materials':[],'skins':[],'animations':[]}
    def view(s,a,tgt=None):
        while len(s.b)%4: s.b.append(0)
        v={'buffer':0,'byteOffset':len(s.b),'byteLength':a.nbytes}
        if tgt: v['target']=tgt
        s.b+=a.tobytes(); s.j['bufferViews'].append(v); return len(s.j['bufferViews'])-1
    def acc(s,a,ty,ct,mm=False,tgt=None,norm=False):
        d={'bufferView':s.view(a,tgt),'componentType':ct,'count':len(a),'type':ty}
        if mm: d['min']=np.atleast_1d(a.min(0)).tolist(); d['max']=np.atleast_1d(a.max(0)).tolist()
        if norm: d['normalized']=True
        s.j['accessors'].append(d); return len(s.j['accessors'])-1
    def sparse(s,a):
        ix=np.where(np.abs(a).max(1)>2e-5)[0]
        if len(ix)==0: ix=np.array([0])
        d={'componentType':5126,'count':len(a),'type':'VEC3','min':a.min(0).tolist(),'max':a.max(0).tolist(),'sparse':{'count':len(ix),'indices':{'bufferView':s.view(ix.astype('<u2' if len(a)<65535 else '<u4')),'componentType':5123 if len(a)<65535 else 5125},'values':{'bufferView':s.view(a[ix].astype('<f4'))}}}
        s.j['accessors'].append(d); return len(s.j['accessors'])-1
    def save(s,p):
        s.j['buffers']=[{'byteLength':len(s.b)}]
        for k in ['materials','animations','skins']:
            if not s.j[k]: s.j.pop(k)
        j=json.dumps(s.j,separators=(',',':')).encode(); j+=b' '*(-len(j)%4)
        while len(s.b)%4: s.b.append(0)
        open(p,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(s.b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(s.b),0x4E4942)+bytes(s.b))
def person(sex):
    m='male' if sex=='m' else 'female'
    V=BV+target(f'macrodetails/caucasian-{m}-young')+target(f'macrodetails/universal-{m}-young-averagemuscle-averageweight')
    U=lambda a,mu,we: target(f'macrodetails/universal-{m}-{a}-{mu}muscle-{we}weight')
    M={}
    for k,(lo,hi) in MORPH.items():
        M[k+'-']=sum((both(x) for x in lo),np.zeros((NV,3))); M[k+'+']=sum(both(x) for x in hi)
    avg=U('young','average','average')
    M['age']=(U('old','average','average')-avg+target(f'macrodetails/caucasian-{m}-old')-target(f'macrodetails/caucasian-{m}-young'))*0.8
    for r in ['asian','african']: M[r]=target(f'macrodetails/{r}-{m}-young')-target(f'macrodetails/caucasian-{m}-young')
    M['thin']=(U('young','average','min')-avg)*.7; M['heavy']=(U('young','average','max')-avg)*.6; M['strong']=(U('young','max','average')-avg)*.8
    return V,M

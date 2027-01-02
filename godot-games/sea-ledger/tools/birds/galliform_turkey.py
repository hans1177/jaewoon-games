#!/usr/bin/env python3
"""Turkey-specific galliform rig/motion profile for the Godot original maker.

Normalized game-authoring proportions, NOT a recovered biological model. No
geometry, texture, skin weights, GLB, native render or runtime activation is
produced here. An actual exact turkey side/front/dorsal source is required to
emit a source-bound rig recipe; --structure-proof only checks the mathematical
hierarchy and animation samples. Do not feed this profile to the duck SDF.
"""
import argparse, hashlib, json, math, sys
from pathlib import Path

ID=(0.,0.,0.,1.)
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def scale(a,s):return tuple(x*s for x in a)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def length(a):return math.sqrt(dot(a,a))
def unit(a):return scale(a,1/length(a))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def qmul(a,b):
    v=add(add(scale(a[:3],b[3]),scale(b[:3],a[3])),cross(a[:3],b[:3]))
    return (*v,a[3]*b[3]-dot(a[:3],b[:3]))
def qinv(q):return (-q[0],-q[1],-q[2],q[3])
def qrot(q,v):return qmul(qmul(q,(*v,0.)),qinv(q))[:3]
def axis(axis,degrees):
    a=math.radians(degrees)/2
    return (*scale(unit(axis),math.sin(a)),math.cos(a))
def align(a,b):
    a,b=unit(a),unit(b)
    d=max(-1.,min(1.,dot(a,b)))
    if d>1-1e-10:return ID
    if d<-1+1e-10:return axis(cross(a,(1.,0.,0.) if abs(a[0])<.9 else (0.,1.,0.)),180)
    return axis(cross(a,b),math.degrees(math.acos(d)))
def angle(a,b):return math.degrees(2*math.acos(min(1.,abs(dot(a,b)))))
def smooth(x):return x*x*(3-2*x)
def pulse(x):return math.sin(math.pi*x)**2
X=(1.,0.,0.);Y=(0.,1.,0.);Z=(0.,0.,1.)

# +Y up,+Z forward. Units normalized to one game-authoring body scale.
# Deliberately separate galliform foot/toe axes, relatively narrow naked neck,
# broad folded-flight wing hierarchy, and articulated fan display. Number of
# rig feather controls is an artistic approximation, not a species count.
REST={};PARENT={}
def joint(name,parent,pos):
    assert name not in REST and (parent is None or parent in REST)
    REST[name]=tuple(map(float,pos));PARENT[name]=parent
joint('root',None,(0,0,0));joint('pelvis','root',(0,.45,-.075))
joint('chest','pelvis',(0,.48,.14));joint('neck_base','chest',(0,.55,.205))
joint('neck_mid','neck_base',(0,.66,.235));joint('head','neck_mid',(0,.76,.255))
joint('beak','head',(0,.75,.295));joint('snood','head',(0,.78,.285))
joint('tail_base','pelvis',(0,.425,-.27))
for k in range(14):
    x=(k-6.5)*.005
    joint('tail_fan_%02d'%k,'tail_base',(x,.425,-.30-abs(x)*.15))
for lab,sgn in [('L',1),('R',-1)]:
    def j(n,parent,p):joint(n+'_'+lab,parent if parent in ('pelvis','chest') else parent+'_'+lab,(sgn*p[0],p[1],p[2]))
    j('wing_shoulder','chest',(.15,.50,.12))
    j('wing_elbow','wing_shoulder',(.31,.49,.045))
    j('wing_wrist','wing_elbow',(.48,.47,-.035))
    j('wing_tip','wing_wrist',(.62,.445,-.095))
    for k in range(8):
        j('wing_feather_%02d'%k,'wing_wrist',(.49+.015*k,.463-.003*k,-.045-.008*k))
    j('hip','pelvis',(.12,.405,-.03))
    j('knee','hip',(.12,.33,.05))
    j('hock','knee',(.12,.17,-.075))
    j('foot','hock',(.12,.022,.035))
    # Three distinct forward digits and one separate backward digit: no webbing.
    for k,(dx,dz) in enumerate([(-.032,.075),(0,.092),(.035,.075),(.018,-.048)]):
        j('toe%d_a'%(k+1),'foot',(.12+dx*.20,.016,.035+dz*.15))
        j('toe%d_b'%(k+1),'toe%d_a'%(k+1),(.12+dx*.68,.007,.035+dz*.68))
        j('toe%d_tip'%(k+1),'toe%d_b'%(k+1),(.12+dx,0,.035+dz))
NAMES=list(REST)
OFFSETS={n:sub(REST[n],REST[PARENT[n]]) if PARENT[n] else REST[n] for n in NAMES}

# Duration seconds; loop clips intentionally root-in-place. Gameplay motion
# speed must be matched to the documented nominal stride/stance before use.
CLIPS={'Idle':(2.,True),'Walk':(1.05,True),'Run':(.54,True),'Peck':(.85,False),
       'Alert':(.75,False),'Fan_Display':(2.2,False),'Fly_Takeoff':(.75,False),
       'Fly_Flap':(.48,True),'Fly_Glide':(1.,True),'Fly_Land':(.85,False),
       'Flee_Start':(.55,False),'Death':(1.1,False)}
GAIT={'Walk':(.62,.25,.065,.009),'Run':(.52,.31,.095,.016)}

def solve_leg(knee,target,l1,l2):
    """Two-link sagittal solve: hock bends towards rear; fail rather than stretch."""
    d=sub(target,knee);r=length(d)
    if not abs(l1-l2)+1e-8<r<l1+l2-1e-8 or abs(d[0])>1e-8:
        raise ValueError('normalized leg target is unreachable')
    u=scale(d,1/r);along=(l1*l1-l2*l2+r*r)/(2*r)
    height=math.sqrt(max(0.,l1*l1-along*along));p=(0.,-u[2],u[1])
    a=add(knee,add(scale(u,along),scale(p,height)))
    b=add(knee,sub(scale(u,along),scale(p,height)))
    return a if a[2]<b[2] else b

def gait_pose(clip,t):
    stance,stride,lift,bobmax=GAIT[clip]
    bob=bobmax*(1-math.cos(4*math.pi*t))*.5
    translation=(0.,bob,0.);q={n:ID for n in NAMES};targets={}
    for lab,offset in [('L',0.),('R',.5)]:
        phase=(t+offset)%1.
        if phase<stance:
            z=REST['foot_'+lab][2]+stride*(.5-phase/stance)
            y=REST['foot_'+lab][1]
        else:
            u=(phase-stance)/(1-stance)
            z=REST['foot_'+lab][2]+stride*(-.5+smooth(u))
            y=REST['foot_'+lab][1]+lift*pulse(u)
        knee=add(REST['knee_'+lab],translation)
        target=(REST['foot_'+lab][0],y,z)
        hk,ft='hock_'+lab,'foot_'+lab;kn='knee_'+lab
        hock=solve_leg(knee,target,length(OFFSETS[hk]),length(OFFSETS[ft]))
        qk=align(OFFSETS[hk],sub(hock,knee))
        qh=align(OFFSETS[ft],sub(target,hock))
        q[kn]=qk;q[hk]=qmul(qinv(qk),qh);q[ft]=qinv(qh)
        targets[lab]={'position':target,'stance':phase<stance}
    q['neck_base']=axis(X,2*math.sin(4*math.pi*t))
    return translation,q,targets

def pose(clip,t):
    if clip in GAIT:return gait_pose(clip,t)
    q={n:ID for n in NAMES};tr=(0.,0.,0.)
    if clip=='Idle':
        q['chest']=axis(X,1.2*math.sin(2*math.pi*t));q['neck_mid']=axis(Z,2*math.sin(2*math.pi*t))
    elif clip=='Peck':
        q['neck_base']=axis(X,38*pulse(t));q['neck_mid']=axis(X,35*pulse(t));q['head']=axis(X,20*pulse(t))
    elif clip=='Alert':
        q['neck_base']=axis(X,-14*pulse(t));q['head']=axis(Y,22*math.sin(2*math.pi*t)*pulse(t))
    elif clip=='Fan_Display':
        f=pulse(t);q['tail_base']=axis(X,65*f)
        for k in range(14):q['tail_fan_%02d'%k]=axis(Y,(k-6.5)*11*f)
        q['chest']=axis(X,-5*f)
    elif clip in ('Fly_Takeoff','Fly_Flap','Fly_Glide','Fly_Land','Flee_Start'):
        deploy=1. if clip in ('Fly_Flap','Fly_Glide') else (smooth(t) if clip in ('Fly_Takeoff','Flee_Start') else 1-smooth(t))
        flap=0. if clip=='Fly_Glide' else math.sin(2*math.pi*t)*deploy
        for lab,sgn in [('L',1),('R',-1)]:
            q['wing_shoulder_'+lab]=qmul(axis(Y,-sgn*24*(1-deploy)),axis(Z,sgn*36*flap))
            q['wing_elbow_'+lab]=axis(Z,sgn*(12*flap+8*(1-deploy)))
            q['wing_wrist_'+lab]=axis(Z,sgn*(8*math.sin(2*math.pi*t-.35)*deploy if clip!='Fly_Glide' else 0))
            for k in range(8):q['wing_feather_%02d_'%k+lab]=axis(X,5*flap*(k+1)/8)
            q['hip_'+lab]=axis(X,-24*deploy);q['hock_'+lab]=axis(X,46*deploy)
        q['tail_base']=axis(X,-8*deploy);q['neck_base']=axis(X,-8*deploy)
    elif clip=='Death':
        q['pelvis']=axis(Z,78*smooth(t));q['neck_base']=axis(X,21*smooth(t))
    else:raise ValueError('unknown clip')
    return tr,q,{}

def fk(translation,quats):
    positions={};orient={}
    for n in NAMES:
        parent=PARENT[n]
        if parent is None:
            positions[n]=add(OFFSETS[n],translation);orient[n]=quats[n]
        else:
            positions[n]=add(positions[parent],qrot(orient[parent],OFFSETS[n]))
            orient[n]=qmul(orient[parent],quats[n])
    return positions,orient

def verify(samples=65):
    """Mathematical structural proof only; no mesh, visual, or Godot proof."""
    max_unit=0.;maxlen=0.;max_step=0.;max_foot=0.;max_slide=0.;min_toe=1.;max_loop_t=0.;max_loop_r=0.;frames=0
    assert PARENT[NAMES[0]] is None and sum(x is None for x in PARENT.values())==1
    assert all(PARENT[n] is None or NAMES.index(PARENT[n])<NAMES.index(n) for n in NAMES)
    for n in NAMES:
        if n.endswith('_L'):
            other=n[:-2]+'_R';assert other in REST and REST[n]==(-REST[other][0],REST[other][1],REST[other][2])
    for lab in ('L','R'):
        z=REST['foot_'+lab][2]
        assert all(REST['toe%d_tip_'%k+lab][2]>z for k in (1,2,3))
        assert REST['toe4_tip_'+lab][2]<z
    for name,(duration,loop) in CLIPS.items():
        prior=None;first=None;old_targets={};old_world={}
        for i in range(samples):
            t=i/(samples-1);tr,qs,targets=pose(name,t);pos,orient=fk(tr,qs);frames+=1
            for n in NAMES:
                assert all(math.isfinite(x) for x in (*qs[n],*pos[n],*orient[n]))
                max_unit=max(max_unit,abs(length(qs[n])-1),abs(length(orient[n])-1))
                if PARENT[n]:maxlen=max(maxlen,abs(length(sub(pos[n],pos[PARENT[n]]))-length(OFFSETS[n])))
            if prior:max_step=max(max_step,max(angle(prior[n],qs[n]) for n in NAMES))
            if first is None:first=(tr,qs)
            prior=qs
            if targets:
                stance,stride,_,_=GAIT[name]
                world_z=stride*t/stance
                for lab,v in targets.items():
                    foot=pos['foot_'+lab];max_foot=max(max_foot,length(sub(foot,v['position'])))
                    if v['stance']:
                        min_toe=min(min_toe,min(pos['toe%d_tip_'%k+lab][1] for k in range(1,5)))
                        current=foot[2]+world_z
                        if old_targets.get(lab,{}).get('stance'):max_slide=max(max_slide,abs(current-old_world[lab]))
                        old_world[lab]=current
                old_targets=targets
        if loop:
            max_loop_t=max(max_loop_t,length(sub(tr,first[0])))
            max_loop_r=max(max_loop_r,max(angle(first[1][n],qs[n]) for n in NAMES))
    assert max_unit<1e-8 and maxlen<1e-8 and max_foot<1e-8 and max_slide<1e-8 and min_toe>=-1e-8
    assert max_step<45 and max_loop_t<1e-8 and max_loop_r<1e-4
    return {'status':'SYNTHETIC_STRUCTURE_ONLY','joints':len(NAMES),'clips':len(CLIPS),'sampled_frames':frames,
            'max_quaternion_length_error':max_unit,'max_bone_length_error':maxlen,
            'max_sample_rotation_step_deg':max_step,'max_gait_foot_target_error':max_foot,
            'max_adjacent_stance_step_error_with_nominal_root':max_slide,'min_stance_toe_height':min_toe,
            'max_loop_translation_delta':max_loop_t,'max_loop_rotation_delta_deg':max_loop_r,'native_render_verified':False,'geometry_produced':False,
            'visual_approval':False,'production_activation':False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--structure-proof',action='store_true')
    p.add_argument('--reference',type=Path)
    p.add_argument('--reference-sha256')
    p.add_argument('--out',type=Path)
    a=p.parse_args();proof=verify()
    if a.structure_proof:
        if a.reference or a.reference_sha256 or a.out:raise SystemExit('structure-proof cannot produce a source-bound output')
        print(json.dumps(proof,indent=2));return
    if not a.reference or not a.reference_sha256 or not a.out:
        raise SystemExit('HOLD: exact turkey source bytes and receipt SHA required')
    if not a.reference.is_file() or a.reference.is_symlink() or a.reference.suffix.lower()!='.png' or a.reference.stat().st_size>32*1024*1024:
        raise SystemExit('HOLD: exact original PNG absent/unsupported or >32MB')
    raw=a.reference.read_bytes();sha=hashlib.sha256(raw).hexdigest()
    if sha!=a.reference_sha256:raise SystemExit('HOLD: source SHA mismatch')
    sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
    from char_sheet_score import avian_sheet_score
    score,reasons=avian_sheet_score(a.reference)
    if reasons:raise SystemExit('HOLD: '+str(reasons))
    # Layout is a necessary input condition, not species/view semantic approval.
    data={'schema':'sea-ledger-turkey-rig-profile-v1','status':'SOURCE_BOUND_RECIPE_ONLY_HOLD',
          'species':'turkey','source_sha256':sha,'numeric_layout_score':score,
          'source_semantics_verified':False,'anatomy':'authoring proportions; not source-measured',
          'geometry_produced':False,'native_render_verified':False,'visual_approval':False,'production_activation':False,
          'structure_proof':proof,'joints':[{'name':n,'parent':PARENT[n],'offset':OFFSETS[n]} for n in NAMES],
          'clips':[]}
    for name,(duration,loop) in CLIPS.items():
        keys=[]
        for i in range(33):
            t=i/32;translation,qs,_=pose(name,t)
            keys.append({'time':duration*t,'root_translation':translation,'rotations':[qs[n] for n in NAMES]})
        data['clips'].append({'name':name,'duration':duration,'loop':loop,
                              **({'nominal_root_speed':GAIT[name][1]/(GAIT[name][0]*duration)} if name in GAIT else {}),
                              'keys':keys})
    # External new standalone recipe only. Never overwrite the reference or
    # production game paths. Real geometry producer remains a separate missing step.
    if a.out.resolve().is_relative_to(Path(__file__).resolve().parents[4]):
        raise SystemExit('HOLD: external recipe directory required')
    with a.out.open('x',encoding='utf-8') as f:json.dump(data,f,ensure_ascii=False,separators=(',',':'))
    print(json.dumps({k:v for k,v in data.items() if k not in ('joints','clips')},indent=2))

if __name__=='__main__':main()

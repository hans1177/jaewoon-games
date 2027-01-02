"""Manually observed source pixel landmark ratios vs exact GLB rest regional bounds.
Source body and model rest poses are different. This is a profile guide, not pixel IoU."""
from undead_maker import *
import math
SOURCE_HEIGHT=808
# Existing concept front: helmet crest y10, sole y818. Profile same scale.
SOURCE={'helmet_width':165,'shoulder_span':355,'chest_width':192,'belt_width':147,'tasset_span':252,'boot_width':103,'cloth_length':234,'helmet_depth':191,'upper_torso_depth':180,'boot_depth':173}
# Approx visual pixel landmarks from grid (x / y bounds), note shoulders include flared plate
LANDMARKS={'helmet_width':[218,383],'shoulder_span':[124,479],'chest_width':[210,402],'belt_width':[232,379],'tasset_span':[178,430],'boot_width':[149,252],'cloth_length':[440,674],'helmet_depth':[684,875],'upper_torso_depth':[670,850],'boot_depth':[697,870]}
def bounds(path):
 j,b=read_glb(path.read_bytes());m=j['meshes'][0]['primitives'][0];at=m['attributes'];p=access(j,b,at['POSITION']);JO=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']); names=np.array([j['nodes'][i]['name'] for i in j['skins'][0]['joints']]);dom=names[JO[np.arange(len(JO)),W.argmax(1)]]
 # Body region only, never include weapon, fingers, or outstretched arms in character height.
 h=p[dom=='head',1].max()-p[np.isin(dom,['foot_r','foot_l']),1].min()
 def dim(mask,a):
  q=p[mask,a];assert len(q);return float(np.ptp(q)/h)
 y=p[:,1];z=p[:,2]; x=p[:,0]
 helmet=(dom=='head')&(y>1.69);shoulder=np.isin(dom,['upperarm_l','upperarm_r'])&(y>1.36)&(y<1.66)
 chest=(dom=='spine_03')&(y>1.26)&(y<1.52);belt=(dom=='pelvis')&(y>.94)&(y<1.08)
 tasset=np.isin(dom,['thigh_r','thigh_l'])&(y>.575)&(y<1.06);boot=(dom=='foot_l')&(y<.19)
 cloth=(dom=='pelvis')&(z>.122)&(abs(x)<.105)&(y<1.01)&(y>.48)
 upper=shoulder|chest
 return {'helmet_width':dim(helmet,0),'shoulder_span':dim(shoulder,0),'chest_width':dim(chest,0),'belt_width':dim(belt,0),'tasset_span':dim(tasset,0),'boot_width':dim(boot,0),'cloth_length':dim(cloth,1),'helmet_depth':dim(helmet,2),'upper_torso_depth':dim(upper,2),'boot_depth':dim(boot,2)}
a=bounds(ROOT/'baseline/bones.glb');b=bounds(ROOT/'output/bones.glb');rows={}
for k,px in SOURCE.items():
 t=px/SOURCE_HEIGHT;rows[k]={'source_px':px,'source_landmarks_px':LANDMARKS[k],'source_normalized':t,'v6_normalized':a[k],'v7_normalized':b[k],'v6_abs_err':abs(a[k]-t),'v7_abs_err':abs(b[k]-t),'closer_to_source':abs(b[k]-t)<abs(a[k]-t)}
d={'source_height_px':SOURCE_HEIGHT,'baseline_git_blob':'4da33ede77fbb3ef5c2d992f1d583ac9ad8adf7c','metric':'manual art regional bounds vs geometric rest mesh dominant-joint region; approximate, pose/view differences','rows':rows,'improved_count':sum(r['closer_to_source'] for r in rows.values()),'mean_abs_error_v6':sum(r['v6_abs_err'] for r in rows.values())/len(rows),'mean_abs_error_v7':sum(r['v7_abs_err'] for r in rows.values())/len(rows)}
(ROOT/'output/bones_silhouette_metrics.json').write_text(json.dumps(d,indent=2));print(json.dumps(d,indent=2))

#!/usr/bin/env python3
"""Exact four-view creative dolphin source correspondence diagnostic.

No claim of measured real anatomy, taxon, hidden internal parts, actual
model visual pass or production activation. The two exact source receipts
must be preserved; this separate evidence verifies correspondence only
for the bounded zoo_dolphin knowledge-viewer candidate.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import binary_closing,binary_fill_holes,label
PARENT='2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6'
VENTRAL='85cfce8225a5dba080968a866544264431b3f929bcfd9954b2bb1e8d4d347d5e'
PARENT_RECEIPT='db912dd058f6cfde694830c8c69e8e47e6618918e1c3d46bdc66c38f810b0bf6'
VENTRAL_RECEIPT='3c85259e4ede7055cc1d28ad8e6f5f5729a39560dcad5c0063c4e31661954948'
VISUAL_BASELINE='44beb71e9523d8ed32ba549d74de57dff27f21d01f3956e6e20639c8aededff4'
BASE_PC='7bcd3117f6a10fb2e4157c7b483ec2b82885625284228b0f01cf5557767f28fb'
BASE_MOBILE='aab4b1233ee51c7d086fe415e55643b879594daec5469725f8933e8cab716ef0'
THRESHOLDS=(18,24,30);WIDTHS=(.12,.16,.42,.45,.50,.55,.60,.65,.70,.75,.80,.84)
CENTER_POINTS=(.12,.45,.50,.55,.60,.65,.70,.75,.80)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def gitblob(p):
 a=p.read_bytes();return hashlib.sha1(b'blob '+str(len(a)).encode()+b'\0'+a).hexdigest()
def mask(a,t):
 bg=np.median(np.concatenate([a[:5].reshape(-1,3),a[-5:].reshape(-1,3),a[:,:5].reshape(-1,3),a[:,-5:].reshape(-1,3)]),0)
 m=binary_fill_holes(binary_closing(np.max(abs(a.astype(float)-bg),2)>t,iterations=2))
 lab,_=label(m);c=np.bincount(lab.ravel());c[0]=0
 if c.max()<1000:raise ValueError('foreground too small')
 return lab==c.argmax()
def landmarks(m):
 y,x=np.where(m);x0,x1=int(x.min()),int(x.max());length=x1-x0
 def ys(u):return np.flatnonzero(m[:,round(x0+u*length)])
 center=float(np.median([(ys(u)[0]+ys(u)[-1])/2 for u in CENTER_POINTS]))
 def region(lo,hi):
  yy,xx=np.where(m[:,round(x0+lo*length):round(x0+hi*length)+1]);i=np.argmax(abs(yy-center))
  return {'u_tip':float((xx[i]+round(x0+lo*length)-x0)/length),'half_span':float(abs(yy[i]-center)/length),'full_span':float((yy.max()-yy.min())/length)}
 widths={str(u):float((ys(u)[-1]-ys(u)[0])/length) for u in WIDTHS}
 return {'bbox_in_panel_xyxy_inclusive':[x0,int(y.min()),x1,int(y.max())],'length_pixels':length,'centerline_y_in_panel':center,'body_width_over_length':widths,
         'pectoral':region(.18,.41),'flukes':region(.86,1)}
def normalized(m,row):
 x0,_,x1,_=row['bbox_in_panel_xyxy_inclusive'];l=x1-x0;cy=row['centerline_y_in_panel'];yy,xx=np.mgrid[:512,:512]
 sx=np.rint(x0+xx/511*l).astype(int);sy=np.rint(cy+(yy/511-.5)*l).astype(int)
 return m[sy.clip(0,m.shape[0]-1),sx]&(sy>=0)&(sy<m.shape[0])
def color_strip(a,box):
 x0,y0,x1,y1=box;p=a[y0:y1,x0:x1]
 return {'box_xyxy_halfopen':box,'median_rgb':[float(x) for x in np.median(p.reshape(-1,3),0)],'median_luminance':float(np.median(p@np.array([.2126,.7152,.0722])))}
def audit(parent,ventral,parent_receipt,ventral_receipt,baseline):
 for path,expected in [(parent,PARENT),(ventral,VENTRAL),(parent_receipt,PARENT_RECEIPT),(ventral_receipt,VENTRAL_RECEIPT),(baseline,VISUAL_BASELINE)]:
  if path.is_symlink() or not path.is_file() or sha(path)!=expected:raise ValueError('exact source/evidence identity mismatch: '+path.name)
 p=json.loads(parent_receipt.read_bytes());v=json.loads(ventral_receipt.read_bytes());b=json.loads(baseline.read_bytes())
 if (p['target_asset_key']!='zoo_dolphin' or p['source_sha256']!=PARENT or p['source_git_blob']!=gitblob(parent)
     or v['target_asset_key']!='zoo_dolphin' or v['source_sha256']!=VENTRAL or v['source_git_blob']!=gitblob(ventral)
     or v['parent_source_sha256']!=PARENT or v['parent_source_git_blob']!=gitblob(parent)
     or v['reference_kind']!='creative_inferred_supplement_not_physical_scan' or v['view']!='ventral' or v['orientation']!='head_left'
     or any(z.get('visual_approval') is not False or z.get('production_activation') is not False for z in (p,v,b))
     or b['source_sha256']!=PARENT or b['candidate_sha256']!=BASE_PC or b['native_render_verified'] is not True or b['status']!='RENDER_DIAGNOSTICS_HOLD'):
  raise ValueError('exact source and baseline scope mismatch')
 a=Image.open(parent);u=Image.open(ventral)
 if a.size!=(1254,1254) or u.size!=(1774,887) or a.mode!='RGB' or u.mode!='RGB':raise ValueError('exact image format mismatch')
 a=np.asarray(a);u=np.asarray(u);d=a[430:836];reports=[]
 for t in THRESHOLDS:
  dm=mask(d,t);vm=mask(u,t);ds=landmarks(dm);vs=landmarks(vm);x=normalized(dm,ds);y=normalized(vm,vs)
  dif=[abs(ds['body_width_over_length'][str(k)]-vs['body_width_over_length'][str(k)]) for k in WIDTHS]
  reports.append({'threshold_rgb_difference':t,'dorsal':ds,'ventral':vs,'uniform_length_centerline_iou':float(np.sum(x&y)/np.sum(x|y)),
     'body_width_max_absolute_delta_over_length':max(dif),'body_width_mean_absolute_delta_over_length':float(np.mean(dif)),
     'pectoral_tip_u_delta':abs(ds['pectoral']['u_tip']-vs['pectoral']['u_tip']),
     'pectoral_full_span_delta':abs(ds['pectoral']['full_span']-vs['pectoral']['full_span']),
     'fluke_full_span_delta':abs(ds['flukes']['full_span']-vs['flukes']['full_span'])})
 # These are bounded reproducibility guardrails for *these exact linked
 # creative source bytes*, not a generic source acceptance model.
 numerical=all(r['uniform_length_centerline_iou']>=.90 and r['body_width_max_absolute_delta_over_length']<=.015
               and r['pectoral_tip_u_delta']<=.008 and r['pectoral_full_span_delta']<=.035 and r['fluke_full_span_delta']<=.010 for r in reports)
 colors={'dorsal_midbody':color_strip(d,[561,179,753,220]),'ventral_midbody':color_strip(u,[789,398,1061,455]),
         'side_back':color_strip(a,[450,115,625,145]),'side_belly':color_strip(a,[450,278,625,303]),
         'front_back':color_strip(a,[575,938,680,974]),'front_belly':color_strip(a,[575,1145,680,1170])}
 contrast=all(colors[light]['median_luminance']>colors[dark]['median_luminance'] for light,dark in [('ventral_midbody','dorsal_midbody'),('side_belly','side_back'),('front_belly','front_back')])
 if not numerical or not contrast:raise ValueError('exact source correspondence diagnostic outside reviewed creative bounds')
 source_views=b['source_projection_diagnostics']
 # Actual old renderer is a diagnostic baseline, NOT an approved model.
 # These are proposed same-camera, same-pose nonregression checks only.
 views={k:{'actual_old_iou':source_views[k]['iou'],'actual_old_aspect_difference':source_views[k]['aspect_difference'],
           'proposed_min_iou_nonregression':round(source_views[k]['iou']-.02,6),
           'proposed_max_aspect_difference_nonregression':round(source_views[k]['aspect_difference']+.03,6)} for k in ('side','front','dorsal')}
 views['ventral']={'actual_old_iou':None,'proposed_min_iou_diagnostic':.85,'proposed_max_aspect_difference_diagnostic':.20,
      'basis':'source-source dorsal/ventral overlap ~.906 plus prior actual dorsal .937; Jaccard lower relation ~.843 if identical normalized alignment, not a proof across rendered frames'}
 return {'schema':'sea-ledger-dolphin-four-view-creative-semantic-v1','scope':'zoo_dolphin optional knowledge viewer only','source_semantics_verified':True,
         'source_semantics_scope':'independent visual inspection of this exact creative correspondence + exact reproducible source masks and color cues; not specimen scan or exact species anatomy',
         'status':'CREATIVE_SOURCE_SEMANTICS_PASS_MODEL_REVIEW_HOLD',
         'parent_source_sha256':PARENT,'parent_source_git_blob':gitblob(parent),'parent_receipt_sha256':PARENT_RECEIPT,'parent_receipt_git_blob':gitblob(parent_receipt),
         'ventral_source_sha256':VENTRAL,'ventral_source_git_blob':gitblob(ventral),'ventral_receipt_sha256':VENTRAL_RECEIPT,'ventral_receipt_git_blob':gitblob(ventral_receipt),
         'source_measurement_method':'largest connected foreground, close and fill, 18/24/30 RGB difference from median border; dorsal y430:836; align length and median centerline only without rotation/flip/anisotropic scaling; 512 raster; body widths away from pectoral view occlusion',
         'source_reports':reports,'color_strips':colors,'source_review_observations':[
          'Original side and dorsal, supplement ventral all head-left, taper from long beak/melon through rounded trunk to narrow peduncle, paired tail flukes. Original front is head-on with one beak, paired eyes, paired lowered pectoral fins.',
          'Supplement is an underside-oriented creative counterpart: pale belly, paired broad gray pectoral fins and horizontal flukes; no dorsal crest/eyes visible from directly below as expected.',
          'Ventral pectoral plan is slightly wider than dorsal, within observed creative correspondence; side flukes are angled, not a strict true lateral scan. Unseen internal anatomy, exact sex, individual-specific marks and taxon not established.'],
         'native_baseline_sha256':VISUAL_BASELINE,'baseline_pc_glb_sha256':BASE_PC,'baseline_mobile_glb_sha256':BASE_MOBILE,'native_baseline_status':'RENDER_DIAGNOSTICS_HOLD',
         'proposed_dolphin_only_model_nonregression':{'views':views,
          'same_renderer':'Godot 4.3 actual same documented orthographic camera, rest pose, mask algorithm; no mirrored/anisotropic score manipulation',
          'other_required_evidence':['Actual ventral native color frame + mask plus side/front/dorsal/iso and moving sample, one major component per view, no clipping or visible detached fin.',
            'Direct visible four-view review: pale belly consistent with supplement, intact beak/eyes/paddles/flukes, no obvious UV seams, source-background spill, abrupt material or visible body/fin gaps; numeric diagnostic alone cannot pass.',
            'For texture-only revision preserve exact POSITION/NORMAL/INDICES/SKIN/WEIGHTS/ANIMATION accessor bytes, rig structure and bounds; new output identity linked to both sources.',
            'Actual native4.3 motion 13 clips +2 start/stop joins both PC/mobile, no new zero-weight or welded topology fault and no visible seam separation while moving; vertical dominant tail movement, physical-device FPS remains unverified.',
            'Exact optional zoo_dolphin knowledge-viewer runtime path only; no spawns, economic/game balance, user-save or model replacement changes. Independent positive reviewer and candidate hash required before registry activation.'],
          'threshold_limit':'Dolphin-specific guardrails and actual diagnostics; old model not visually approved, so nonregression cannot imply positive visual approval. No global IoU threshold or automated inference from two unrelated active fish.'},
         'physical_scan_verified':False,'scientific_taxon_verified':False,'hidden_internal_anatomy_verified':False,'model_native_render_verified':False,'visual_approval':False,'production_activation':False}
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--parent',type=Path,required=True);p.add_argument('--ventral',type=Path,required=True);p.add_argument('--parent-receipt',type=Path,required=True);p.add_argument('--ventral-receipt',type=Path,required=True);p.add_argument('--baseline',type=Path,required=True)
 a=p.parse_args();print(json.dumps(audit(a.parent,a.ventral,a.parent_receipt,a.ventral_receipt,a.baseline),indent=2))

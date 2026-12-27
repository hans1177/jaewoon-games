"""Exact source art sampled onto cylindrical skin and fin UV atlas. Artist-traced profile guides original 3D geometry."""
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import map_coordinates,distance_transform_edt
import numpy as np,json,pathlib,hashlib
P=pathlib.Path('.')
spec={
'capture_mahi':{
 'angle':-27,'sha':'a2bcfc68feccd6d09a409ccb3b26a87650252329aea6c02e67e2860dbf16424f','length_scale':.00265,
 'profile':[[214,709,739,.010],[231,674,758,.035],[260,630,779,.075],[300,594,791,.12],[341,578,796,.15],[400,578,798,.16],[480,584,799,.158],[560,595,798,.15],[640,607,789,.135],[720,619,770,.11],[800,632,744,.085],[880,642,720,.060],[945,650,693,.038],[980,656,682,.026],[1012,654,683,.024]],
 'crop':[185,480,1200,850],
 'eye':[329,698,.037],
 'fins':[
 {'name':'continuous dorsal','kind':'mid','points':[[337,584],[363,562],[406,531],[452,505],[495,502],[550,508],[615,524],[685,547],[760,570],[830,591],[900,620],[953,646],[971,652],[930,649],[873,643],[796,635],[718,623],[643,611],[560,598],[480,589],[408,584],[342,590]]},
 {'name':'long anal','kind':'mid','points':[[686,775],[714,785],[739,796],[780,795],[817,780],[857,758],[900,731],[942,706],[958,695],[925,704],[885,716],[843,731],[799,749],[757,763],[718,773]]},
 {'name':'forked caudal','kind':'mid','points':[[979,663],[1017,630],[1050,608],[1093,584],[1136,570],[1174,568],[1147,585],[1110,610],[1075,638],[1047,667],[1065,693],[1089,718],[1111,752],[1114,778],[1088,767],[1056,746],[1030,720],[1007,694],[980,680]]},
 {'name':'pectoral','kind':'pair','root':[473,711],'points':[[470,706],[489,702],[525,703],[559,709],[596,720],[628,734],[640,743],[616,739],[580,737],[539,750],[504,752],[475,724]]},
 {'name':'pelvic','kind':'pair','root':[486,790],'points':[[473,786],[500,787],[533,801],[571,826],[576,844],[554,839],[526,821],[502,805],[478,797]]}
 ],
 'occlusions':[[305,675,350,724,365],[465,702,647,759,690]]
},
'capture_swordfish':{
 'angle':-34,'sha':'0fad9296b01611ea6b89548712182ad563136852bf0b236cdd52d12e4de8ff44','length_scale':.0024,
 'profile':[[190,735,738,.0015],[260,731,740,.005],[320,728,741,.008],[390,722,744,.013],[450,711,748,.019],[487,698,758,.033],[525,682,774,.055],[560,667,786,.090],[610,650,801,.13],[665,638,807,.17],[720,637,811,.18],[780,647,813,.17],[842,666,811,.15],[902,692,804,.12],[958,713,789,.085],[1005,734,778,.048],[1045,744,773,.032],[1080,744,774,.027]],
 'crop':[175,505,1240,950],
 'eye':[584,713,.032],
 'fins':[
 {'name':'first crescent dorsal','kind':'mid','points':[[675,638],[698,618],[735,583],[778,552],[823,533],[875,521],[909,519],[889,530],[867,548],[847,572],[837,592],[840,616],[852,639],[870,660],[842,654],[809,645],[764,637],[718,634],[680,643]]},
 {'name':'second dorsal','kind':'mid','points':[[983,722],[992,713],[1008,711],[1002,723],[1016,735],[992,729]]},
 {'name':'first anal','kind':'mid','points':[[879,801],[906,810],[923,824],[942,840],[929,837],[910,831],[893,815],[882,807]]},
 {'name':'second anal','kind':'mid','points':[[974,784],[985,787],[995,797],[981,794],[970,788]]},
 {'name':'crescent caudal','kind':'mid','points':[[1042,753],[1072,729],[1112,707],[1157,684],[1195,670],[1228,668],[1208,681],[1175,701],[1143,724],[1115,747],[1096,770],[1094,801],[1101,843],[1105,869],[1105,889],[1090,879],[1076,855],[1065,826],[1055,793],[1042,773]]},
 {'name':'pectoral','kind':'pair','root':[686,787],'points':[[673,781],[688,779],[708,795],[730,832],[751,873],[777,926],[764,922],[741,899],[716,861],[690,818],[676,799]]}
 ],
 'occlusions':[[565,694,604,732,610],[670,777,719,814,780]]
}}
def sample(im,x,y):
 return np.stack([map_coordinates(im[:,:,i],[y,x],order=1,mode='nearest') for i in range(3)],axis=-1)
for id,s in spec.items():
 raw=(P/(id+'.png')).read_bytes();assert hashlib.sha256(raw).hexdigest()==s['sha']
 im=np.array(Image.open(P/(id+'.png')).rotate(s['angle'],expand=True,fillcolor=(255,255,255)),dtype=float)
 prof=np.array(s['profile'],float); x=prof[:,0]; interp=[PchipInterpolator(x,prof[:,j]) for j in [1,2,3]]
 dense_x=np.linspace(x[0],x[-1],65);s['profile_dense']=np.column_stack([dense_x,*[f(dense_x) for f in interp]]).tolist()
 X=np.linspace(x[0],x[-1],1024);V=np.linspace(1,0,512);px,theta=np.meshgrid(X,2*np.pi*V)
 top=interp[0](px);bot=interp[1](px);norm=-np.sin(theta)
 py=(top+bot)*.5+(bot-top)*.5*norm*.89;rgb=sample(im,px,py)
 # Exclude painted eyes and overlapping pectoral from body map; use neighbouring actual skin at same body height.
 for x0,y0,x1,y1,rep in s['occlusions']:
  mask=np.clip(np.minimum.reduce([(px-x0)/7,(x1-px)/7,(py-y0)/5,(y1-py)/5]),0,1)
  rx=np.clip(rep+(px-(x0+x1)/2)*.6,x[0]+5,x[-1]-5)
  rt=interp[0](rx);rb=interp[1](rx);ry=(rt+rb)*.5+(rb-rt)*.5*norm*.86
  rgb=rgb*(1-mask[:,:,None])+sample(im,rx,ry)*mask[:,:,None]
 # Avoid pure-white exterior if profile estimates overshoot; use real neighbouring sample within body.
 white=(np.min(rgb,axis=-1)>223)&(np.ptp(rgb,axis=-1)<20)
 ry=(top+bot)/2+(bot-top)/2*norm*.65
 rgb=np.where(white[:,:,None],sample(im,px,ry),rgb)
 Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(id+'_body.png')
 x0,y0,x1,y1=s['crop'];crop=im[y0:y1,x0:x1].copy()
 # Preserve real artwork; extend nearest actual dark/chromatic material across antialiased fin boundary only.
 mask=(crop.min(axis=2)<190)|(np.ptp(crop,axis=2)>30)
 # Limit replacement to high-light white surroundings; interior fish highlights retained.
 iy,ix=distance_transform_edt(~mask,return_distances=False,return_indices=True)
 white=(crop.min(axis=2)>218)&(np.ptp(crop,axis=2)<18)
 crop[white]=crop[iy[white],ix[white]]
 Image.fromarray(np.uint8(np.clip(crop,0,255))).save(id+'_fins.png')
 print(id,im.shape,s['crop'])
(P/'fish_profiles.json').write_text(json.dumps(spec,indent=2)+'\n')

from undead_maker import *
def skeleton_model(m,j,b,atlas):
 names={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i] for i in j['skins'][0]['joints']};B=names
 # Source left hand retains exact selected source geometry and weights. Skull is reconstructed below.
 prim=j['meshes'][0]['primitives'][0];at=prim['attributes'];p=access(j,b,at['POSITION']);n=access(j,b,at['NORMAL']);uv=access(j,b,at['TEXCOORD_0']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,prim['indices']).reshape(-1,3);facep=p[f];dom=J[np.arange(len(J)),W.argmax(1)]
 head_idx=B['head']; selhead=(facep[:,:,1].mean(1)>1.635)&(facep[:,:,1].mean(1)<1.842)&((dom[f]==head_idx).sum(1)>=2)
 # source skull proportions adapted at head anchor, as concept has a larger head than the Mare pirate.
 headcenter=np.array([0.,1.737,.07]);headscale=np.array([1.33,1.23,1.18])
 def skull_uv(v,chart):
  x,y,z=v;u=(x+.163)/.326 if chart=='face_front' else ((.163-x)/.326 if chart=='face_rear' else (z+.07)/.30)
  # source original lower face approximately y=1.64..1.84, use art skull jaw through brow.
  vy=(1.845-y)/.21;return atlas.uv(chart,u,vy)
 # The source pirate hat ridge and jaw remesh overlap its face. Replace only the visible
 # skull shell using the exact approved tri-view skull, keeping the exact source rig.
 m.mark('head');headtri=0
 im=atlas.face
 # Detect silhouette using background sampled from outside the three face views.
 crop=im[195:659,104:434];bg=np.median(im[100:170,30:440].reshape(-1,3),axis=0)
 mask=np.linalg.norm(crop.astype(float)-bg,axis=2)>20
 rows=np.linspace(1,462,32); widths=[]
 for py in rows:
  q=np.flatnonzero(mask[int(py)])
  widths.append((max(.007,(q[0]-165)*.00096) if len(q) and q[0]>165 else ((q[0]-165)*.00096 if len(q) else -.007),((q[-1]-165)*.00096 if len(q) else .007)))
 # Robust smooth silhouette: original artwork's forehead, cheek and jaw widths.
 widths=np.asarray(widths); widths[:,0]=np.minimum(widths[:,0],-.006);widths[:,1]=np.maximum(widths[:,1],.006)
 front=[];rear=[];N=29;R=15
 for k,py in enumerate(rows):
  v=py/463;yy=1.945-v*.332;left,right=widths[k];xc=(left+right)*.5;w=(right-left)*.5
  # Depth profile follows artist's side view. Sculpt socket, cheek, nasal and jaw relief
  # directly in mesh; no separately projected giant spheres or pirate hat remain.
  z0=np.interp(v,[0,.10,.27,.38,.51,.61,.72,.85,1],[.083,.132,.174,.220,.213,.230,.209,.213,.155])
  edge=.055-np.interp(v,[0,.5,1],[0,.008,.005]);back=np.interp(v,[0,.22,.50,.75,1],[.068,-.098,-.094,-.050,.069])
  rr=[]
  def frontz(x):
   ratio=(x-xc)/w;z=z0-(z0-edge)*abs(ratio)**2.15
   for sx in (-.071,.071):
    z-=.049*math.exp(-(((x-sx)/.037)**2+((v-.49)/.095)**2))
    z+=.024*math.exp(-(((x-sx*1.30)/.035)**2+((v-.61)/.040)**2))
   z-=.022*math.exp(-((x/.022)**2+((v-.60)/.070)**2))
   z-=.021*math.exp(-((x/.071)**8+((v-.795)/.022)**2))
   z-=.026*math.exp(-(((abs(x)-.100)/.022)**2+((v-.75)/.10)**2))
   return z
  for q in range(N):
   x=left+(right-left)*q/(N-1);z=frontz(x)
   dx=.001;dz=(frontz(min(right,x+dx))-frontz(max(left,x-dx)))/max(1e-7,min(right,x+dx)-max(left,x-dx));norm=(-dz,.05,1.)
   # exact canonical face pixel footprint; art's cyan eyes remain recessed.
   u=(x/.00096+165)/330
   rr.append(m.vert((x,yy,z),norm,B['head'],uv=atlas.uv('face_front',u,v)))
  front.append(rr);rr=[]
  for q in range(R):
   ang=math.pi*q/(R-1);x=xc+w*math.cos(ang);z=edge+(back-edge)*math.sin(ang)
   if q==0:z=frontz(right)
   if q==R-1:z=frontz(left)
   # back hemisphere texture is exact rear artwork. The lateral cheeks use profile chart via
   # a separate chart only on the interior rear half, not a smeared front/seam blend.
   u=.5-x/.326
   rr.append(m.vert((x,yy,z),(math.cos(ang),.06,-math.sin(ang)),B['head'],uv=atlas.uv('face_rear',u,v)))
  rear.append(rr)
 for k in range(len(rows)-1):
  for q in range(N-1):m.quad(front[k][q],front[k][q+1],front[k+1][q+1],front[k+1][q])
  for q in range(R-1):m.quad(rear[k][q],rear[k][q+1],rear[k+1][q+1],rear[k+1][q])
 # cap tiny top and chin cross sections (helmet and jaw hide the seam).
 for k,v in ((0,1),(-1,-1)):
  ring=front[k]+rear[k][1:-1];ct=m.vert(np.mean([m.p[i] for i in ring],axis=0)+np.array([0,.004*v,0]),(0,v,0),B['head'],'bone')
  for q in range(len(ring)):m.tri(ct,ring[q],ring[(q+1)%len(ring)])
 # Approved bone_head_lite's visual hull has duplicated eyes; retain original relief skull.
 # The source armor cap silhouette is instead rebuilt with actual front/profile/rear projected art.
 m.mark('armor');k=len(m.f)
 m.loft([(1.810,0,.035,.194,.180),(1.853,0,.035,.187,.174),(1.918,0,.032,.164,.152),(1.965,0,.021,.118,.122),(1.998,0,.003,.065,.070),(2.015,0,-.008,.015,.020)],B['head'],'metal',24)
 m.proj(k,'helmet')
 # Broad, continuous rounded kettle helmet brim, exact source silhouette.
 k=len(m.f)
 m.loft([(1.789,0,.035,.225,.220),(1.802,0,.035,.235,.226),(1.823,0,.035,.221,.215),(1.855,0,.035,.187,.175)],B['head'],'metal2',32,False)
 m.proj(k,'brim')
 for sign in (-1,1):
  k=len(m.f)
  # Extended cheek guards follow exact source narrow outward flare, not a rounded ball.
  m.sculpt_plate([(sign*.174,1.837,.122),(sign*.188,1.805,.010),(sign*.183,1.742,-.071),(sign*.200,1.671,-.055),(sign*.143,1.666,.085),(sign*.135,1.736,.143)],B['head'],'metal2','trim',.016,(sign,.05,.18),.010,.10)
  m.proj(k,'cheek')
 # Continuous connected crest, embedded into exact helmet loft radii. Each section has
 # left/right feet inside the cap and raised ridgeline; no disconnected panel gaps.
 k=len(m.f)
 path=[(1.823,.216,.021,.013),(1.858,.205,.024,.016),(1.918,.174,.025,.017),(1.965,.131,.024,.016),(1.998,.067,.020,.014),(2.015,-.008,.016,.014),(1.998,-.061,.015,.012),(1.965,-.089,.013,.010),(1.918,-.110,.010,.009)]
 rings=[]
 for y,z,w,h in path:
  crest_n=unit((0,max(0.,y-1.825),z-.035));P=np.array([0,y,z]);left=P+(-w,0,0)-crest_n*.011;right=P+(w,0,0)-crest_n*.011;ridge=P+crest_n*h;under=P-crest_n*.023
  rings.append([m.vert(left,unit(crest_n+(-.7,0,0)),B['head'],'metal2'),m.vert(ridge,crest_n,B['head'],'trim'),m.vert(right,unit(crest_n+(.7,0,0)),B['head'],'metal2'),m.vert(under,-crest_n,B['head'],'metal2')])
 for i in range(len(rings)-1):
  for q in range(4):
   v=(q+1)%4;m.quad(rings[i][q],rings[i][v],rings[i+1][v],rings[i+1][q])
 m.quad(*rings[0]);m.quad(*rings[-1])
 m.proj(k,'crest')
 # Bony neck vertebrae, thoracic rib cage and open waist.
 m.mark('body')
 for yy,rx in [(1.06,.043),(1.12,.047),(1.18,.047),(1.24,.052),(1.30,.055),(1.38,.057),(1.46,.055)]:
  bond=B['spine_01'] if yy<1.16 else B['spine_02'] if yy<1.24 else B['spine_03'] if yy<1.52 else B['neck_01']
  m.ellipsoid((0,yy,-.029),(rx,.037,.044),bond,'joint',10,5)
 # Continuous cervical column joins the collar to posterior skull base with blended skin weights.
 # The old separated spherical vertebra created an obvious silhouette gap in side/45 views.
 def neckblend(neck,head):
  return ((B['spine_03'],B['neck_01'],B['head'],0),(max(0.,1-neck-head),neck,head,0))
 neck_start=len(m.f)
 m.tube(CERVICAL_RINGS,CERVICAL_RADII,
 [neckblend(.1,0),neckblend(.55,0),neckblend(.9,0),neckblend(1,0),neckblend(.78,.22),neckblend(.35,.65),neckblend(0,1)],'bone',14)
 for yy,zz in [(1.54,-.002),(1.583,.015),(1.621,.034)]:
  m.tube([(0,yy-.013,zz),(0,yy,zz),(0,yy+.013,zz+.006)],[.050,.056,.050],neckblend(.85,.08),'bone',12,1.12)
 m.region('cervical_bone',neck_start)
 # Open paired ribs; these are discrete bones, not a solid torso.
 for k,(yy,width) in enumerate([(1.24,.147),(1.29,.167),(1.34,.179),(1.39,.170),(1.44,.153)]):
  for s in (-1,1):
   pts=[(s*.019,yy,-.048),(s*width*.67,yy-.014,-.097),(s*width,yy-.029,-.04),(s*width*.94,yy-.051,.063),(s*width*.55,yy-.074,.112),(s*.025,yy-.08,.117)]
   m.tube(pts,[.015,.017,.017,.017,.016,.012],B['spine_03'],'bone',7)
 # pelvis half plates and spine central opening.
 for s in (-1,1):
  m.ellipsoid((s*.086,1.005,-.006),(.074,.068,.064),B['pelvis'],'bone',10,6)
  m.tube([(s*.049,.974,-.046),(s*.096,.927,-.032),(s*.082,.900,.033),(s*.025,.927,.058)],[.025,.025,.022,.021],B['pelvis'],'bone',8)
  side='l' if s==1 else 'r'
  # anatomical limbs follow existing joint locations; enlarged joint caps on exposed ends.
  for start,end,bone in [('upperarm','lowerarm','upperarm'),('lowerarm','hand','lowerarm'),('thigh','calf','thigh'),('calf','foot','calf')]:
   r1,r2,mid=LIMB_PROFILE[bone];limb_start=len(m.f)
   a=pos[start+'_'+side];e=pos[end+'_'+side];axis=e-a; k=B[bone+'_'+side]
   m.tube([a,a+axis*.16,a+axis*.50,a+axis*.84,e],[r1,r1*.82,min(r1,r2)*mid,r2*.9,r2],k,'limb_bone' if bone!='calf' else 'bone',9)
   m.region('shaft_'+bone+'_'+side,limb_start);joint_start=len(m.f)
   m.ellipsoid(a,(r1*1.10,r1*1.00,r1*1.00),k,'limb_joint' if bone!='calf' else 'joint',9,5)
   m.region('joint_'+bone+'_'+side,joint_start)
  # clavicle, small paired forearm bones and joints.
  shoulder=pos['upperarm_'+side];m.tube([(s*.026,1.513,.034),(s*.105,1.515,.032),shoulder], [.028,.022,.028],B['spine_03'],'bone',8)
 # Main chest/neck armor: shaped with source pointed front and back, open lower sides.
 m.mark('armor');chest_start=len(m.f)
 for s in (1,-1):
  z=.138 if s==1 else -.121
  norm=(0,0,s);plate=[(-.216,1.499,z*.69),(-.132,1.516,z),(0,1.460,z*1.13),(.132,1.516,z),(.216,1.499,z*.69),(.183,1.342,z*.80),(0,1.215,z*1.15),(-.183,1.342,z*.80)]
  m.sculpt_plate(plate,B['spine_03'],'metal','trim',.026,norm,.041,.09,'chest_art' if s==1 else None)
  # center ridge and rivets
  m.sculpt_plate([(-.012,1.46,z*1.42),(0,1.285,z*1.42),(.012,1.46,z*1.42),(0,1.49,z*1.42)],B['spine_03'],'metal2','trim',.008,norm,.008,.04)
  for x in (-.112,.112):m.ellipsoid((x,1.416,z*1.07),(.014,.014,.009),B['spine_03'],'trim',8,5)
 # separate lower breastplate accent leaves ribs & waist gaps.
 for s in (1,-1):
  z=.129*s;m.sculpt_plate([(-.092,1.282,z),(.092,1.282,z),(.061,1.179,z*1.03),(0,1.115,z*1.10),(-.061,1.179,z*1.03)],B['spine_03'],'metal2','trim',.021,(0,0,s),.017,.10)
 m.proj(chest_start,'chest')
 # teal scarf from original characteristic; ring avoids covering entire neck.
 scarf_start=len(m.f)
 m.weighted_collar(COLLAR_RINGS,B['spine_03'],B['neck_01'],'cloth',16,COLLAR_THICKNESS)
 m.region('scarf_collar',scarf_start)
 m.sculpt_plate([(-.152,1.537,.113),(0,1.490,.183),(.168,1.542,.112),(.145,1.453,.188),(-.042,1.345,.193),(-.168,1.261,.170),(-.139,1.444,.187)],B['spine_03'],'cloth','cloth',.009,(0,0,1),.019,.06,'cloth_art')
 m.panel([(-.114,1.535,-.099),(.114,1.535,-.099),(.10,1.467,-.111),(0,1.438,-.123),(-.078,1.48,-.111)],B['spine_03'],'cloth','cloth',.012,(0,0,-1))
 m.proj(scarf_start,'scarf')
 # Belt, buckle and asymmetric layered tassets with open gap through pelvic bones.
 belt_start=len(m.f)
 m.loft([(0.926,0,.006,.177,.120),(0.944,0,.006,.195,.143),(1.002,0,.006,.195,.143),(1.018,0,.006,.182,.121)],B['pelvis'],'leather',20,False)
 m.loft([(1.024,0,.006,.165,.112),(1.038,0,.006,.177,.130),(1.089,0,.006,.173,.130),(1.102,0,.006,.163,.111)],B['pelvis'],'leather',20,False)
 m.proj(belt_start,'belt');buckle_start=len(m.f)
 m.panel([(-.065,.944,.155),(.065,.944,.155),(.065,1.005,.155),(-.065,1.005,.155)],B['pelvis'],'metal','trim',.019,(0,0,1),.17)
 m.panel([(-.051,1.043,.143),(.051,1.043,.143),(.051,1.093,.143),(-.051,1.093,.143)],B['pelvis'],'metal','trim',.015,(0,0,1),.17)
 m.proj(buckle_start,'buckle')
 for s in (-1,1):
  side='l' if s==1 else 'r';thigh=B['thigh_'+side]
  tasset_start=len(m.f)
  for k in range(3):
   y=1.032-k*.103;xx=s*(.156+.012*k)
   for front in (1,-1):
    z=front*(.115+k*.008);m.sculpt_plate([(xx-s*.064,y,z),(xx+s*.052,y+.024,z*.78),(xx+s*.102,y-.127,z*.85),(xx+s*.036,y-.167,z),(xx-s*.057,y-.141,z*1.07)],thigh,'metal2' if k else 'metal','trim',.022,(s*.45,0,front),.007,.08,'tasset_art' if front==1 else None)
   # outer lateral continuation hugs same thigh bone and gives side profile thickness.
   m.sculpt_plate([(xx+s*.058,y+.018,-.088),(xx+s*.070,y+.025,.085),(xx+s*.104,y-.143,.097),(xx+s*.102,y-.151,-.086)],thigh,'metal2','trim',.018,(s,0,0),.006,.08)
  m.proj(tasset_start,'tasset');shoulder_start=len(m.f)
  # Rounded proximal shell plus two individually flared articulated overlapping lamellae.
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];axis=unit(E-A);sidebone=B['upperarm_'+side]
  m.tube([A-axis*.028,A+axis*.005,A+axis*.060,A+axis*.111],[.074,.098,.105,.076],sidebone,'metal',12,1.04)
  c=A+axis*.018;x,y,z=c
  for fz in (-1,1):
   # source outer silhouette is high pointed shoulder, long falling edge and flared lower lip.
   for k in range(3):
    q=axis*(k*.076);cx=x+q[0];cy=y+q[1];cz=z+q[2];h=.125-k*.030
    outline=[(cx-s*.072,cy+.087-k*.022,cz+fz*.082),(cx+s*.024,cy+h,cz+fz*.076),(cx+s*(.130-.012*k),cy+.028,cz+fz*.084),(cx+s*(.174-.025*k),cy-.058,cz+fz*.092),(cx+s*.067,cy-.075,cz+fz*.133),(cx-s*.048,cy-.042,cz+fz*.134)]
    m.sculpt_plate(outline,sidebone,'metal' if k==0 else 'metal2','trim',.020,(s*.20,.16,fz),.018,.12,'shoulder_art' if fz==1 else None)
  # Outer pauldron shell visible in profile, formed over upper arm rather than flat side box.
  m.sculpt_plate([(x+s*.092,y+.083,z-.091),(x+s*.117,y+.082,z+.087),(x+s*.165,y-.075,z+.115),(x+s*.170,y-.104,z-.108)],sidebone,'metal2','trim',.020,(s,.1,0),.014,.12)
  for q in (.03,.118):
   c=A+axis*q;m.ellipsoid((c[0]+s*.073,c[1]+.013,c[2]+.105),(.013,.013,.009),sidebone,'trim',8,5)
  cap_start=len(m.f);m.shoulder_medial_bridge(A+axis*.018,s,sidebone);m.region('shoulder_medial_'+side,cap_start)
  m.region('shoulder_'+side,shoulder_start)
  m.compress_medial_shoulder(shoulder_start,A,s,side)
  m.proj(shoulder_start,'shoulder');bracer_start=len(m.f)
  # arm wraps around existing forearm direction. Dark bracer beneath angular raised plate.
  E=pos['lowerarm_'+side];H=pos['hand_'+side];q=H-E;lb=B['lowerarm_'+side]
  m.tube([E+q*.16,E+q*.25,E+q*.75,E+q*.84],[.060,.064,.048,.052],lb,'metal2',10,1.0)
  for t in (.20,.76):
   c=E+q*t;axis=unit(q);m.tube([c-axis*.014,c+axis*.014],[.066 if t<.4 else .055]*2,lb,'trim',10)
  c=E+q*.49;x,y,z=c
  m.panel([(x-s*.055,y+.07,z+.060),(x+s*.047,y+.053,z+.057),(x+s*.060,y-.053,z+.060),(x-s*.025,y-.08,z+.072)],lb,'metal','trim',.020,(0,0,1))
  m.proj(bracer_start,'bracer')
  # shin and boot armor, separate calf and foot rig regions.
  K=pos['calf_'+side];F=pos['foot_'+side];D=K-F;cb=B['calf_'+side];fb=B['foot_'+side]
  # 1 knee: full convex diamond plate in front, joint cuff in back; both anchored calf.
  knee_start=len(m.f);x,y,z=K
  m.sculpt_plate([(x-.107,y+.035,z+.060),(x,y+.103,z+.073),(x+.107,y+.035,z+.060),(x+.074,y-.048,z+.095),(x,y-.102,z+.115),(x-.074,y-.048,z+.095)],cb,'metal','trim',.023,(0,0,1),.021,.10)
  m.sculpt_plate([(x-.093,y+.024,z-.056),(x+.093,y+.024,z-.056),(x+.073,y-.067,z-.071),(x-.073,y-.067,z-.071)],cb,'metal2','trim',.016,(0,0,-1),.012,.12)
  m.proj(knee_start,'knee')
  # 2 shin: tapered shaped steel greave with pronounced longitudinal ridges, not plain cylinder.
  shin_start=len(m.f)
  c=F+D*.49;x,y,z=c
  m.tube([F+D*.17,F+D*.31,F+D*.64,F+D*.81],[.061,.077,.083,.074],cb,'metal2',12)
  for fz in (-1,1):
   m.sculpt_plate([(x-.073,y+.126,z+fz*.053),(x+.073,y+.126,z+fz*.053),(x+.065,y-.060,z+fz*.070),(x,y-.107,z+fz*.095),(x-.065,y-.060,z+fz*.070)],cb,'metal2','trim',.018,(0,0,fz),.019,.10)
  m.proj(shin_start,'shin')
  # 3 ankle: separate broad flare, upper overlap at shin; axis follows existing calf.
  ankle_start=len(m.f);A=F+D*.18;u=A[0];v=A[1];w=A[2]
  m.loft([(v-.053,u,w,.086,.090),(v-.032,u,w,.120,.115),(v+.017,u,w,.111,.103),(v+.061,u,w,.072,.076)],cb,'metal2',16)
  m.sculpt_plate([(u-.101,v-.028,w+.074),(u,v+.029,w+.103),(u+.101,v-.028,w+.074),(u+.094,v-.063,w+.088),(u,v-.043,w+.117),(u-.094,v-.063,w+.088)],cb,'metal','trim',.014,(0,.2,1),.012,.09)
  m.proj(ankle_start,'ankle')
  # 4 instep: shoe shell, recognisable raised toe/instep plates and distinct low sole.
  boot_start=len(m.f);x,y,z=F
  m.loft([(.006,x,z+.083,.101,.144),(.022,x,z+.083,.114,.155),(.051,x,z+.085,.114,.154),(.078,x,z+.082,.110,.146),(.112,x,z+.050,.093,.120),(.158,x,z+.022,.081,.090)],fb,'metal2',20)
  m.loft([(.008,x,z+.083,.110,.151),(.029,x,z+.083,.114,.155)],fb,'metal2',20,False)
  m.sculpt_plate([(x-.089,.060,z+.196),(x,.094,z+.239),(x+.089,.060,z+.196),(x+.077,.112,z+.117),(x,.151,z+.105),(x-.077,.112,z+.117)],fb,'metal','trim',.014,(0,.5,1),.016,.10)
  m.sculpt_plate([(x-.088,.096,z+.091),(x,.148,z+.135),(x+.088,.096,z+.091),(x+.077,.146,z+.054),(x,.174,z+.050),(x-.077,.146,z+.054)],fb,'metal2','trim',.012,(0,.65,1),.012,.10)
  m.proj(boot_start,'boot')
 # Teal torn cloth panel: geometric outline copied concept drape (no blocking rib gap).
 cloth_start=len(m.f)
 for s in (1,-1):
  z=s*.152
  m.sculpt_plate([(-.090,1.004,z),(.09,1.004,z),(.098,.835,z*1.08),(.085,.677,z*1.1),(.023,.706,z*1.12),(-.012,.514,z*1.12),(-.041,.684,z*1.12),(-.095,.733,z*1.06)],B['pelvis'],'cloth','cloth',.006,(0,0,s),.018,.03,'cloth_art')
 m.proj(cloth_start,'cloth')
 for i in np.unique(np.asarray(m.f[cloth_start:]).ravel()):
  x,y,z=m.p[i];
  if z<0 and y>.90:
   t=float(np.clip((y-.90)/.104,0,1));m.p[i][2]+=.026*t*t*(3-2*t);m.n[i][1]-=.026*6*t*(1-t)/.104*m.n[i][2];m.n[i]=unit(m.n[i])
 # Shield hand: closed, articulated same-rig bone fingers around a visual grip.
 m.mark('hands')
 hand=pos['hand_l'];idx=pos['index_01_l'];pk=pos['pinky_01_l'];axis=unit(pk-idx);forward=unit((idx+pk)*.5-hand);forward=unit(forward-axis*(forward@axis));normal=unit(np.cross(axis,forward));center=(idx+pk)*.5+normal*.017
 left_grip=(center,axis,forward,normal)
 for d in ['index','middle','ring','pinky']:
  a=pos[d+'_01_l'];off=(a-center)@axis;g=center+axis*off
  p0=hand+(g-hand)*.18;p1=g-forward*.026;p2=g+forward*.016-normal*.016;p3=g+forward*.035+normal*.014;p4=g+normal*.036+forward*.006
  m.tube([p0,p1],[.011,.014],B['hand_l'],'bone',7)
  for k,(aa,ee) in enumerate([(p1,p2),(p2,p3),(p3,p4)],1):
   m.tube([aa,ee],[.0115,.010],B[d+'_%02d_l'%k],'bone',7);m.ellipsoid(aa,(.011,.011,.011),B[d+'_%02d_l'%k],'joint',6,4)
 a=pos['thumb_01_l'];q=[a,center-axis*.041-normal*.018,center-axis*.019+normal*.021,center-axis*.008+forward*.020+normal*.027]
 for k in range(3):m.tube([q[k],q[k+1]],[.014,.012],B['thumb_%02d_l'%(k+1)],'bone',8)
 # Right hand: anatomically curved bone fingers around the same art's fictional sword handle.
 # This is bind-pose grip mesh; source motions do not animate individual fingers.
 hand=pos['hand_r'];idx=pos['index_01_r'];pk=pos['pinky_01_r'];axis=unit(pk-idx);forward=unit((idx+pk)*.5-hand);forward=unit(forward-axis*(forward@axis));normal=unit(np.cross(axis,forward));center=(idx+pk)*.5+normal*.017
 # Palm has open metacarpal gaps, each finger chain uses original joint labels.
 for d in ['index','middle','ring','pinky']:
  a=pos[d+'_01_r'];off=(a-center)@axis;g=center+axis*off
  p0=hand+(g-hand)*.18;p1=g-forward*.026;p2=g+forward*.016-normal*.016;p3=g+forward*.035+normal*.014;p4=g+normal*.036+forward*.006
  m.tube([p0,p1],[.011,.014],B['hand_r'],'bone',7)
  for k,(aa,ee) in enumerate([(p1,p2),(p2,p3),(p3,p4)],1):
   m.tube([aa,ee],[.0115,.010],B[d+'_%02d_r'%k],'bone',7);m.ellipsoid(aa,(.011,.011,.011),B[d+'_%02d_r'%k],'joint',6,4)
 # thumb wraps crosswise on opposite edge.
 a=pos['thumb_01_r'];q=[a,center-axis*.041-normal*.018,center-axis*.019+normal*.021,center-axis*.008+forward*.020+normal*.027]
 for k in range(3):m.tube([q[k],q[k+1]],[.014,.012],B['thumb_%02d_r'%(k+1)],'bone',8)
 # The prop is a direct stylized projection of the existing sword illustration; no external design.
 m.mark('prop'); # use handed bone for all prop vertices, grip matches center.
 # sword blade along axis toward thumb/index direction (negative axis); make art-coordinate projection.
 D=-axis;U=forward;N=normal;C=center; scale=.70/529
 # source art endpoints as proportions, preserve recognizable hilt, guard and broad blade silhouette.
 outline=[(121,933),(143,897),(176,905),(181,922),(270,918),(272,868),(289,851),(307,870),(310,893),(342,899),(499,900),(542,908),(597,919),(649,932),(598,949),(540,963),(343,971),(315,960),(307,1002),(289,1010),(272,991),(270,955),(180,955),(168,969),(141,962)]
 # midpoint grip art x220; y935. Build planar colored art, shape rendered for fantasy game use only.
 P=[C+D*((x-220)*scale)+U*((935-y)*scale) for x,y in outline]
 uvm=lambda p:atlas.uv('sword',((p-C)@D/scale+220-121)/529,(935-(p-C)@U/scale-850)/160)
 m.panel(P,B['hand_r'],'metal','trim',.018,N,.035,uv_override=uvm)
 return names,pos,left_grip,headtri

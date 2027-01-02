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
 rows=np.linspace(1,462,18); widths=[]
 for py in rows:
  q=np.flatnonzero(mask[int(py)])
  widths.append((max(.007,(q[0]-165)*.00096) if len(q) and q[0]>165 else ((q[0]-165)*.00096 if len(q) else -.007),((q[-1]-165)*.00096 if len(q) else .007)))
 # Robust smooth silhouette: original artwork's forehead, cheek and jaw widths.
 widths=np.asarray(widths); widths[:,0]=np.minimum(widths[:,0],-.006);widths[:,1]=np.maximum(widths[:,1],.006)
 front=[];rear=[];N=18;R=10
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
 # Budgeted source-specific low-poly rider helmet with actual double horns.
 m.mark('armor');k=len(m.f)
 m.loft([(1.802,0,.038,.179,.165),(1.852,0,.038,.176,.163),(1.910,0,.032,.148,.135),(1.958,0,.018,.105,.104),(1.983,0,.003,.044,.055),(1.990,0,-.003,.010,.012)],B['head'],'metal',12);m.proj(k,'helmet')
 k=len(m.f);m.sculpt_plate([(-.175,1.826,.168),(-.102,1.863,.198),(0,1.889,.218),(.102,1.863,.198),(.175,1.826,.168),(.085,1.822,.217),(0,1.849,.236),(-.085,1.822,.217)],B['head'],'metal2','trim',.016,(0,.2,1),.012,.10);m.proj(k,'brim')
 for sign in (-1,1):
  k=len(m.f);m.panel([(sign*.175,1.826,.117),(sign*.181,1.785,-.055),(sign*.194,1.658,-.092),(sign*.144,1.661,.092),(sign*.133,1.752,.146)],B['head'],'metal2','trim',.015,(sign,.05,.2));m.proj(k,'cheek')
  k=len(m.f);outline=[(sign*.140,1.909,.041),(sign*.198,2.023,.021),(sign*.178,2.141,.004),(sign*.125,2.228,-.018),(sign*.214,2.158,-.038),(sign*.279,2.057,-.042),(sign*.313,1.895,-.006),(sign*.235,1.941,.028),(sign*.199,1.883,.056)]
  m.sculpt_plate(outline,B['head'],'metal2','trim',.024,(0,0,1),.012,.06);m.proj(k,'horn')
 k=len(m.f);m.panel([(-.025,1.846,.220),(0,1.918,.194),(.025,1.846,.220),(0,1.830,.234)],B['head'],'trim','metal2',.006,(0,.3,1));m.proj(k,'crest')
 # Visible anatomy under source breastplate (intentionally omit fully hidden dense bones).
 m.mark('body')
 m.tube([(0,1.014,-.027),(0,1.16,-.027),(0,1.28,-.029),(0,1.43,-.025)],[.060,.052,.050,.055],[B['pelvis'],B['spine_02'],B['spine_03'],B['spine_03']],'joint',8)
 m.tube([(0,1.47,-.016),(0,1.54,.008),(0,1.62,.040),(0,1.67,.060)],[.053,.048,.046,.051],[B['spine_03'],B['neck_01'],B['neck_01'],B['head']],'bone',6)
 for sign in (-1,1):
  side='l' if sign==1 else 'r'
  for yy,width in [(1.24,.153)]: # upper ribs fully hidden under knight's source breastplate
   m.tube([(sign*.024,yy,-.050),(sign*width*.75,yy-.023,-.079),(sign*width,yy-.046,.045),(sign*.040,yy-.072,.108)],[.018]*4,B['spine_03'],'bone',6)
  m.ellipsoid((sign*.080,1.006,-.006),(.082,.073,.070),B['pelvis'],'bone',6,4)
  for start,end,bone in [('upperarm','lowerarm','upperarm'),('lowerarm','hand','lowerarm'),('thigh','calf','thigh'),('calf','foot','calf')]:
   a=pos[start+'_'+side];e=pos[end+'_'+side];r1,r2,mid=LIMB_PROFILE[bone];q=e-a;k=B[bone+'_'+side]
   m.tube([a,a+q*.48,e],[r1*.92,min(r1,r2)*mid,r2*.95],k,'limb_bone',6);m.ellipsoid(a,(r1,r1,r1),k,'limb_joint',6,3)
 # Detailed armor source facets: paired chest, diagonal shoulder lamellae, greaves.
 m.mark('armor');k=len(m.f)
 for sg in (-1,1):
  z=sg*.135;m.sculpt_plate([(-.205,1.489,z*.7),(-.115,1.520,z),(0,1.470,z*1.1),(.115,1.520,z),(.205,1.489,z*.7),(.172,1.340,z*.85),(0,1.220,z*1.15),(-.172,1.340,z*.85)],B['spine_03'],'metal','trim',.020,(0,0,sg),.035,.08)
  m.panel([(-.128,1.285,z),(.128,1.285,z),(.081,1.170,z),(0,1.110,z*1.08),(-.081,1.17,z)],B['spine_03'],'metal2','trim',.015,(0,0,sg))
 # Wrap exposed flank/rear chest with source-projected lamellar plate. Existing front,
 # helmet, skull and shoulder vertices remain unchanged; shell is behind them.
 m.loft([(1.115,0,0,.122,.125),(1.24,0,0,.174,.151),(1.36,0,0,.203,.157),(1.49,0,0,.194,.139)],B['spine_03'],'metal2',8,False)
 m.proj(k,'chest');k=len(m.f)
 m.weighted_collar([(1.48,0,.02,.124,.106,0.,.05),(1.548,0,.014,.091,.082,.60,.025),(1.618,0,.036,.058,.054,1.,.00)],B['spine_03'],B['neck_01'],'cloth',8,.010)
 m.panel([(-.161,1.527,.129),(0,1.467,.183),(.161,1.527,.129),(.058,1.420,.186),(0,1.392,.191),(-.058,1.420,.186)],B['spine_03'],'cloth','cloth',.007,(0,0,1));m.proj(k,'scarf')
 k=len(m.f);m.loft([(0.934,0,.003,.166,.115),(.968,0,.003,.185,.137),(1.054,0,.003,.187,.134),(1.076,0,.003,.173,.116)],B['pelvis'],'leather',12,False);m.proj(k,'belt');k=len(m.f);m.sculpt_plate([(-.071,1.004,.15),(0,1.075,.15),(.071,1.004,.15),(0,.933,.15)],B['pelvis'],'metal','trim',.016,(0,0,1),.015,.15);m.proj(k,'buckle')
 for sign in (-1,1):
  side='l' if sign==1 else 'r';th=B['thigh_'+side];A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];axis=unit(E-A);k=len(m.f)
  # Three actual source-inspired layered pauldron panels, kept modest for mounted silhouette.
  for l in range(3):
   c=A+axis*(.018+l*.082);x,y,z=c;h=.126-l*.024
   for f in (-1,1):
    outline=[(x-sign*.050,y+.065,z+f*.076),(x+sign*.024,y+h,z+f*.076),(x+sign*(.147-.020*l),y+.020,z+f*.085),(x+sign*(.160-.021*l),y-.058,z+f*.095),(x+sign*.055,y-.069,z+f*.123),(x-sign*.039,y-.035,z+f*.122)]
    m.panel(outline,B['upperarm_'+side],'metal2','trim',.017,(sign*.18,.12,f),.09)
  m.tube([A-axis*.02,A+axis*.04,A+axis*.09],[.080,.108,.084],B['upperarm_'+side],'metal2',8);m.proj(k,'shoulder')
  k=len(m.f);q=H-E;c=E+q*.50;x,y,z=c;lb=B['lowerarm_'+side]
  m.tube([E+q*.15,E+q*.40,E+q*.82],[.063,.067,.053],lb,'metal2',8)
  m.panel([(x-sign*.050,y+.078,z+.056),(x+sign*.047,y+.055,z+.056),(x+sign*.063,y-.065,z+.060),(x-sign*.030,y-.082,z+.060)],lb,'metal','trim',.017,(0,0,1));m.proj(k,'bracer')
  k=len(m.f)
  # Tassets weighted to respective thighs so they follow the straddled seated legs.
  for l in range(3):
   y=1.032-l*.110;x=sign*(.153+.014*l)
   for sg in (-1,1):
    z=sg*(.126+l*.010);m.panel([(x-sign*.056,y,z),(x+sign*.057,y+.021,z*.83),(x+sign*.112,y-.112,z*.91),(x-sign*.055,y-.148,z*1.06)],th,'metal2','trim',.015,(sign*.40,0,sg),.065)
  m.proj(k,'tasset');k=len(m.f)
  # Source torn teal side drapes follow outer thigh rather than hanging through saddle/barrel.
  x=sign*.19
  for sg in (-1,1):
   z=sg*.151;m.panel([(x-sign*.034,1.012,z),(x+sign*.066,1.012,z),(x+sign*.116,.827,z),(x+sign*.131,.605,z*.94),(x+sign*.067,.685,z),(x+sign*.025,.515,z*.9),(x-sign*.022,.735,z)],th,'cloth','cloth',.006,(sign*.39,0,sg),.035)
  m.proj(k,'cloth')
  K=pos['calf_'+side];Ft=pos['foot_'+side];D=K-Ft;cb=B['calf_'+side];fb=B['foot_'+side];k=len(m.f);x,y,z=K
  m.panel([(x-.095,y+.035,z+.067),(x,y+.097,z+.072),(x+.095,y+.035,z+.067),(x+.066,y-.053,z+.09),(x,y-.096,z+.102),(x-.066,y-.053,z+.09)],cb,'metal','trim',.017,(0,0,1),.10);m.proj(k,'knee')
  k=len(m.f);c=Ft+D*.49;x,y,z=c;m.tube([Ft+D*.17,Ft+D*.43,Ft+D*.78],[.062,.078,.073],cb,'metal2',8);m.panel([(x-.071,y+.116,z+.051),(x+.071,y+.116,z+.051),(x+.059,y-.085,z+.072),(x,y-.106,z+.088),(x-.059,y-.085,z+.072)],cb,'metal','trim',.014,(0,0,1));m.proj(k,'shin')
  k=len(m.f);c=Ft+D*.16;x,y,z=c;m.loft([(y-.051,x,z,.084,.091),(y-.028,x,z,.104,.109),(y+.039,x,z,.074,.079)],cb,'metal2',10);m.proj(k,'ankle')
  k=len(m.f);x,y,z=Ft;m.loft([(.007,x,z+.073,.087,.133),(.029,x,z+.080,.098,.145),(.076,x,z+.075,.096,.139),(.141,x,z+.028,.076,.086)],fb,'metal2',10);m.proj(k,'boot')
 # Central short source tabard at belt, adapted to seated saddle front; side drapes retain length.
 k=len(m.f);m.panel([(-.075,1.002,.146),(.075,1.002,.146),(.078,.866,.161),(.028,.884,.166),(0,.787,.173),(-.034,.878,.165),(-.077,.861,.16)],B['pelvis'],'cloth','cloth',.007,(0,0,1),.03);m.proj(k,'cloth')
 # Compact articulated grip hands. Four distinct curled fingers, original joint labels.
 m.mark('hands');grips={}
 for side in ['l','r']:
  H=pos['hand_'+side];idx=pos['index_01_'+side];pk=pos['pinky_01_'+side];axis=unit(pk-idx);fwd=unit((idx+pk)/2-H);fwd=unit(fwd-axis*(fwd@axis));normal=unit(np.cross(axis,fwd));C=(idx+pk)*.5+normal*.017;grips[side]=(C,axis,fwd,normal)
  m.tube([H-fwd*.023,H+fwd*.022,H+fwd*.055],[.027,.029,.024],[B['lowerarm_'+side],B['hand_'+side],B['hand_'+side]],'bone',8)
  for d in ['index','middle','ring','pinky']:
   a=pos[d+'_01_'+side];g=C+axis*((a-C)@axis);p1=g-fwd*.026;p2=g+fwd*.015-normal*.014;p3=g+fwd*.032+normal*.016;p4=g+normal*.034+fwd*.006
   m.tube([H+(g-H)*.23,p1,p2,p3,p4],[.012,.014,.011,.010,.010],[B['hand_'+side],B['hand_'+side],B[d+'_01_'+side],B[d+'_02_'+side],B[d+'_03_'+side]],'bone',4)
  a=pos['thumb_01_'+side];m.tube([a,C-axis*.040-normal*.016,C-axis*.018+normal*.020,C-axis*.008+fwd*.020+normal*.027],[.013,.013,.012,.010],[B['thumb_01_'+side],B['thumb_01_'+side],B['thumb_02_'+side],B['thumb_03_'+side]],'bone',4)
 # Exact approved fantasy lance visual outline in the right hand. No external asset.
 m.mark('lance');C,A,D,N=grips['r'];up=-A;length=1.16;scale=length/965.;x0=532;y0=694
 # silhouette uses distinct fantasy cyan spearhead and decorated shaft/counterweight pixels.
 outline=[(532,24),(550,163),(562,258),(584,285),(569,319),(609,410),(577,392),(547,418),(571,445),(548,477),(545,503),(546,841),(556,905),(566,934),(532,989),(498,934),(510,905),(518,841),(520,503),(515,477),(495,445),(519,418),(487,392),(451,410),(493,319),(480,285),(501,258),(514,163)]
 P=[C+up*((y0-y)*scale)+D*((x-x0)*scale) for x,y in outline]
 uv=lambda p:k_uv(atlas,p,C,up,D,scale,x0,y0)
 m.panel(P,B['hand_r'],'metal','trim',.026,N,.035,uv_override=uv)
 return names,pos,grips
def k_uv(a,p,C,up,D,scale,x0,y0):
 return a.uv('lance_front',((p-C)@D/scale+x0-451)/158,(y0-(p-C)@up/scale-24)/965)

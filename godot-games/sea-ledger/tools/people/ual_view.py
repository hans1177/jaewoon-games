import ual,numpy as np,sys
from PIL import Image,ImageDraw
rows=[('Sword_Regular_Combo',0,3.0),('Sword_Heavy_Combo',0,2.2),('Sword_Heavy_Combo',2.2,4.3),('Sword_Attack',0,1.5),('Sword_Dash',0,1.5),('Melee_Hook',0,.47),('Shield_OneShot',0,.83),('Shield_Dash',0,1.1),('TreeChopping_Loop',0,.97),('Punch_Cross',0,1.0),('Sword_Block',0,1.23)]
C=[('pelvis','spine_02'),('spine_02','neck_01'),('neck_01','head')]+[(a+s,b+s) for s in('_l','_r') for a,b in(('upperarm','lowerarm'),('lowerarm','hand'),('thigh','calf'),('calf','foot'),('foot','ball'))]+[('upperarm_l','upperarm_r'),('thigh_l','thigh_r')]
W,H,N=150,170,14; im=Image.new('RGB',(W*N,H*len(rows)),'white'); d=ImageDraw.Draw(im)
for j,(n,a,b) in enumerate(rows):
    l=ual.lib(n); G,P,L=l.clip(n); ax=l.rest['hand_r'][:3,:3].T@ual.nrm(l.rest['index_01_r'][:3,3]-l.rest['pinky_01_r'][:3,3]); ax2=l.rest['hand_l'][:3,:3].T@ual.nrm(l.rest['index_01_l'][:3,3]-l.rest['pinky_01_l'][:3,3])
    for i in range(N):
        t=a+(b-a)*i/(N-1); k=min(int(t*60),len(P['root'])-1); r=P['root'][k]; th=-.9
        def pj(p): p=p-r; x=p[0]*np.cos(th)-p[2]*np.sin(th); return (W*i+W/2+x*62,H*j+150-p[1]*70+(p[0]*np.sin(th)+p[2]*np.cos(th))*12)
        for x,y in C: d.line([pj(P[x][k]),pj(P[y][k])],fill=(200,60,40) if x.endswith('_r') else (40,90,200) if x.endswith('_l') else (40,40,40),width=4)
        h=P['hand_r'][k]; d.line([pj(h),pj(h+G['hand_r'][k]@ax*.85)],fill=(0,150,60),width=3); d.text((W*i+4,H*j+2),'%s %.2f'%(n[:14],t),fill=(0,0,0))
im.save('ual_view.png')

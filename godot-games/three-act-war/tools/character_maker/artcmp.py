# 원화와 같은 부위를 같은 배율로 나란히: artcmp.py 이름 → cmp_이름.jpg
import json,subprocess,sys,cv2,numpy as np,os
k=sys.argv[1];v=json.load(open('sl/taw/%s/view.json'%k));im=cv2.imread(v['body']);H=640
P=[('머리·깃',115,190),('어깨·가슴',250,300),('허리·치마',450,300),('무릎·정강이',790,290)]
A=','.join('idle:0.2:art:%d:%d:%d'%(y,c,h) for _,c,h in P for y in (0,-90,180));subprocess.run(['bash',os.path.join(os.path.dirname(os.path.abspath(__file__)),'go.sh'),A,'zz_%s.jpg'%k,'3'],env={**os.environ,'CHAR':k},capture_output=True)
rows=[]
for _,c,h in P:
    r=[];w=int(h*480/640)
    for y,cx in ((0,v['cf']),(-90,v['cs']),(180,v['cb'])):
        M=np.float32([[H/h,0,240-cx*H/h],[0,H/h,320-c*H/h]]);r.append(cv2.warpAffine(im,M,(480,640),flags=cv2.INTER_CUBIC,borderValue=(140,140,140)));r.append(cv2.imread('out/%s/s_idle_0.2_art_%d_%d_%d.png'%(k,y,c,h)))
    rows.append(np.hstack(r))
q=np.vstack(rows);cv2.imwrite('cmp_%s.jpg'%k,cv2.resize(q,None,fx=.62,fy=.62,interpolation=cv2.INTER_AREA),[1,90])

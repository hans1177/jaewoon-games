from make import *
from PIL import ImageDraw,ImageFilter
G=sys.argv[1]+'/assets/people/tex/'
def cut(im,s): return im.resize((s,s),Image.LANCZOS)
# 피부: 옷에 가려지는 자리는 살색 한 가지로 덮는다(맨몸 그림을 게임에 넣지 않는다)
for sex,F in (('m',None),('f',None)):
    m=Maker(sex); C='a/clothes/'
    hide=set(json.load(open(f'hide_{sex}.json')))
    m.body(hide); mk=Image.new('L',(2048,2048),0); d=ImageDraw.Draw(mk)
    for q in m.bodyF: d.polygon([(BT[u][0]*2048,(1-BT[u][1])*2048) for _,u in q],fill=255)
    mk=mk.filter(ImageFilter.MaxFilter(9))
    w='male' if sex=='m' else 'female'
    for out,src in (('light',f'young_caucasian_{w}/*diffuse.png'),('asia',f'young_asian_{w}/*.png'),('dark',f'young_african_{w}/*.png'),('old',f'old_caucasian_{w}/*.png')):
        f=sorted(glob.glob('a/skins/'+src)); im=Image.open(f[0]).convert('RGB').resize((2048,2048),Image.LANCZOS); a=np.array(im)[np.array(mk)>0]; flat=Image.new('RGB',(2048,2048),tuple(int(x) for x in np.median(a,0)))
        im=Image.composite(im,flat,mk); im.save(G+f'skin_{sex}_{out}.jpg',quality=88); print(out,f[0],np.median(a,0))
def hair(src,out,s=1024):
    im=Image.open(src).convert('RGBA').resize((s,s),Image.LANCZOS); a=np.array(im).astype(float); g=a[...,:3]@[.3,.59,.11]; k=a[...,3]>40; md=np.median(g[k]); hi=np.percentile(g[k],99)
    g=np.clip((g-np.percentile(g[k],1))/(hi-np.percentile(g[k],1)+1e-6),0,1); md=np.median(g[k]); g=np.clip(g**(np.log(.5)/np.log(max(.05,min(.95,md)))),0,1)*255
    # 투명한 곳 색 번짐 채우기
    Image.merge('RGBA',[Image.fromarray(np.where(k,g,128).astype('u1'))]*3+[Image.fromarray(a[...,3].astype('u1'))]).save(G+out+'.png',optimize=True)
for h in ['short02','short04','short01','braid01','ponytail01','long01','bob01']: hair(f'a/hair/{h}/{h}_diffuse.png','hair_'+h)
hair('a/clothes/rehmanpolanski_moustache_viking/MoustacheViking.png',' hair('a/clothes/grinsegold_beard_sigmund_wip/Material_Diffuse_Color1_d.png','beard_full')
hair('a/eyebrows/eyebrow001/eyebrow001.png','brow_m',512); hair('a/eyebrows/eyebrow005/eyebrow005.png','brow_f',512)
for a,b in (('eyelashes01','lash_m'),('eyelashes02','lash_f')): Image.open(f'a/eyelashes/{a}/{a}.png').save(G+b+'.png')
for c in ['brown','brownlight','green','blue','grey']: Image.open(f'a/eyes/materials/{c}_eye.png').convert('RGB').resize((512,512),Image.LANCZOS).save(G+f'eye_{c}.jpg',quality=90)
for a,b in (('rough_linen','linen'),('wool_boucle','wool'),('velour_velvet','velvet'),('quatrefoil_jacquard_fabric','brocade'),('fabric_leather_02','leather'),('crepe_satin','satin')):
    for k in ('diff','nor_gl','rough'):
        im=Image.open(f'fab/{a}_{k}.jpg').convert('RGB' if k!='rough' else 'L').resize((512,512),Image.LANCZOS)
        if k=='diff':
            g=np.array(im.convert('L')).astype(float); g=np.clip(g/np.mean(g)*165,0,255); im=Image.fromarray(g.astype('u1'))
        im.save(G+f'fab_{b}_{k[:3]}.jpg',quality=88)
Image.open('a/clothes/toigo_ankle_boots_male/BootsAnkleM.png').convert('RGB').resize((1024,1024),Image.LANCZOS).save(G+'shoe_low.jpg',quality=88)
Image.open('a/clothes/rehmanpolanski_viking_boots/BootsViking.png').convert('RGB').save(G+'boot_tall.jpg',quality=88)
Image.open('a/clothes/toigo_ankle_boots_male/BootsAnkle-norm.png').convert('RGB').resize((1024,1024),Image.LANCZOS).save(G+'shoe_low_nor.jpg',quality=88)
# 뜨개·말총 결
y,x=np.mgrid[0:512,0:512]/512.0; k=24; u=(x*k)%1-.5; v=(y*k*1.3+np.abs(u)*1.2)%1-.5; h=np.exp(-((np.abs(u)-.24)/.15)**2)*np.cos(v*np.pi)**.7
def tonor(h,s):
    gx=np.roll(h,-1,1)-np.roll(h,1,1); gy=np.roll(h,1,0)-np.roll(h,-1,0); n=np.stack([-gx*s,-gy*s,np.ones_like(h)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); return Image.fromarray(((n*.5+.5)*255).astype('u1'))
tonor(h,3).save(G+'fab_knit_nor.jpg',quality=92); Image.fromarray(np.clip(95+95*h,0,255).astype('u1')).save(G+'fab_knit_dif.jpg',quality=90); Image.new('L',(16,16),225).save(G+'fab_knit_rou.jpg')
m1=(np.abs(((x+y)*64)%1-.5)<.17)|(np.abs(((x-y)*64)%1-.5)<.17); Image.merge('LA',[Image.new('L',(512,512),200),Image.fromarray(np.where(m1,235,92).astype('u1'))]).save(G+'fab_mesh.png')

"""Source-native virtual shield cosmetic atlas; original geometry, UV0, and mount intact."""
import pathlib,struct,json,hashlib,copy,io,numpy as np,math
from PIL import Image,ImageDraw,ImageFilter
P=pathlib.Path('../mare-full-source-review/arm_shield.glb');raw=P.read_bytes();sha=lambda b:hashlib.sha256(b).hexdigest();assert sha(raw)=='4fda62a9cac44cf61d0ad79b5e48143fd432c9f819b525d6e9ba1976b69b7534';l=struct.unpack_from('<I',raw,12)[0];original=json.loads(raw[20:20+l]);buf=raw[28+l:];j=copy.deepcopy(original);bb=bytearray(buf);N=1024;cx=cy=(N-1)/2;rng=np.random.default_rng(411)
y,x=np.mgrid[0:N,0:N];xx=(x-cx)/(N*.5);yy=(y-cy)/(N*.5);rr=np.sqrt(xx**2+yy**2);th=np.arctan2(yy,xx)
# Fine painted wood grain, restrained contrast. Procedural original heraldic artwork, no external textures.
noise=rng.normal(0,1.0,(N,N));grain=np.sin(xx*118+np.sin(yy*9)*.7)*.9+np.sin(xx*211+np.sin(yy*13)*.5)*.45;vignette=1.0-.13*np.minimum(rr,1.);base=np.array([27,63,108.]);arr=np.clip(base[None,None,:]*vignette[:,:,None]+(noise+grain)[:,:,None],0,255).astype(np.uint8);wood=Image.fromarray(arr);d=ImageDraw.Draw(wood)
# Real paint design, deliberate broad silhouette readable at mobile display scale.
def ring(rad,width,color):d.ellipse((cx-rad,cy-rad,cx+rad,cy+rad),outline=color,width=width)
ring(N*.445,12,(205,154,66));ring(N*.425,4,(239,214,144));ring(N*.403,3,(73,119,160));ring(N*.306,5,(88,132,174))
def poly(points,color):d.polygon(points,fill=color)
def rot(points,a):return [(cx+N*.5*(px*math.cos(a)-py*math.sin(a)),cy+N*.5*(px*math.sin(a)+py*math.cos(a))) for px,py in points]
# Four pointed petals around the existing central iron boss, not copied from any game logo.
petal=[(.205,0),(.36,-.105),(.67,0),(.36,.105)];inner=[(.24,0),(.375,-.064),(.59,0),(.375,.064)]
for i in range(4):
 a=i*math.pi/2;poly(rot(petal,a),(216,166,78));poly(rot(inner,a),(235,220,167));
 # Four narrow diagonal diamonds form recognizable original radial badge.
 a+=math.pi/4;poly(rot([(.48,0),(.57,-.038),(.71,0),(.57,.038)],a),(184,134,58));poly(rot([(.535,0),(.57,-.022),(.65,0),(.57,.022)],a),(238,214,147))
# Tiny circumference ticks, consistent visual rhythm without clutter.
for i in range(12):
 a=i*math.pi/6;poly(rot([(.792,-.011),(.824,-.011),(.824,.011),(.792,.011)],a),(205,154,66))
# Subtle brush grain across emblem colors, no blurred edges.
w=np.asarray(wood,dtype=np.float32);w=np.uint8(np.clip(w+(.8*noise+.55*grain)[:,:,None],0,255));wood=Image.fromarray(w)
# Existing rim / rivets aged gold, existing central boss blue-gray steel; no mesh shape changes.
metal=np.zeros((N,N,3),np.float32);radial=np.clip((rr-.40)/.27,0,1);steel=np.array([119,139,155.]);gold=np.array([183,135,63.]);metal=steel[None,None,:]*(1-radial[:,:,None])+gold[None,None,:]*radial[:,:,None];metal+=((np.sin(th*28)*.6+noise*.65+grain*.25)[:,:,None]);metal=np.uint8(np.clip(metal,0,255));metal=Image.fromarray(metal)
# PNG exact source art archive.
wood.save('shield_navy_heraldic.png',optimize=True);metal.save('shield_steel_gold.png',optimize=True)
def append(data,align=4,target=None):
 bb.extend(b'\0'*((-len(bb))%align));i=len(j['bufferViews']);v={'buffer':0,'byteOffset':len(bb),'byteLength':len(data)}
 if target:v['target']=target
 j['bufferViews'].append(v);bb.extend(data);return i
def acc(i):
 a=original['accessors'][i];v=original['bufferViews'][a['bufferView']];return np.frombuffer(buf,'<f4',count=a['count']*3,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,3)
j['images']=[];j['textures']=[];j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}]
for i,(p,name,rough,metallic) in enumerate([(wood,'wood',.76,0.),(metal,'iron',.42,.76)]):
 pr=j['meshes'][i]['primitives'][0];V=acc(pr['attributes']['POSITION']);uv=np.ascontiguousarray(np.column_stack([V[:,0]/.64+.5,V[:,1]/.64+.5]),dtype='<f4');vi=append(uv.tobytes(),target=34962);ai=len(j['accessors']);j['accessors'].append({'bufferView':vi,'componentType':5126,'count':len(uv),'type':'VEC2','min':uv.min(0).tolist(),'max':uv.max(0).tolist()});pr['attributes']['TEXCOORD_1']=ai
 f=io.BytesIO();p.save(f,format='PNG',optimize=True);bi=append(f.getvalue());j['images'].append({'bufferView':bi,'mimeType':'image/png','name':f'{name}_cosmetic_original'});j['textures'].append({'sampler':0,'source':i});j['materials'][i]['pbrMetallicRoughness']={'baseColorTexture':{'index':i,'texCoord':1},'metallicFactor':metallic,'roughnessFactor':rough}
# Preserve original source object and bytes exactly, except explicit additive TEXCOORD_1 and material fields.
for i in range(2):
 assert all(j['meshes'][i]['primitives'][0]['attributes'][k]==v for k,v in original['meshes'][i]['primitives'][0]['attributes'].items());assert j['meshes'][i]['primitives'][0]['indices']==original['meshes'][i]['primitives'][0]['indices']
assert j['nodes']==original['nodes'] and j['accessors'][:len(original['accessors'])]==original['accessors'] and bytes(bb[:len(buf)])==buf
bb.extend(b'\0'*((-len(bb))%4));j['buffers'][0]['byteLength']=len(bb);z=json.dumps(j,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out=pathlib.Path('arm_shield_navy_heraldic_review.glb');out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(bb))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(bb),0x004E4942)+bb);receipt={'source_sha256':sha(raw),'candidate_sha256':sha(out.read_bytes()),'source_nodes_exact':True,'source_position_normal_uv0_indices_exact':True,'source_bin_prefix_exact':True,'added_uv1_planar':True,'original_geometry_footprint_unchanged':True,'source_wood_double_sided':True,'source_triangles':1968,'textures':['shield_navy_heraldic.png','shield_steel_gold.png'],'texture_sha256':[sha(pathlib.Path(f).read_bytes()) for f in ['shield_navy_heraldic.png','shield_steel_gold.png']],'status':'HOLD_COSMETIC_GAME_ART_REVIEW_NO_ACTIVATION'};pathlib.Path('shield_cosmetic_receipt.json').write_text(json.dumps(receipt,indent=2));print(receipt)

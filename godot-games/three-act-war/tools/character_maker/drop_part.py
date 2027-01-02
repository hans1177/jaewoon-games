# 모델에서 이름이 맞는 조각을 뗀다: python3 drop_part.py 안.glb 밖.glb 이름조각
import sys,os,json,struct
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from head_swap import load
J,B=load(sys.argv[1]);d=[i for i,x in enumerate(J['nodes']) if sys.argv[3] in (x.get('name') or '') and 'mesh' in x]
for i in d: J['nodes'][i].pop('mesh');J['nodes'][i].pop('skin',None)
for a in J['animations']: a['channels']=[c for c in a['channels'] if c['target'].get('node') not in d]
j=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4);open(sys.argv[2],'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(B))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(B),0x004E4942)+bytes(B));print('뗀 조각',len(d))

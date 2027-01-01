"""Godot StandardMaterial-compatible first-UV routing; original UV bytes retained second channel."""
import json,struct,pathlib,hashlib
p=pathlib.Path('arm_shield_navy_heraldic_review.glb');b=p.read_bytes();ln=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+ln]);buf=b[28+ln:];assert hashlib.sha256(b).hexdigest()=='5f43078acd92ae940b6f15ba24ad8288d1e2c2168363a73bdfa3c830ab86fa18'
for i in range(2):
 a=j['meshes'][i]['primitives'][0]['attributes'];a['TEXCOORD_0'],a['TEXCOORD_1']=a['TEXCOORD_1'],a['TEXCOORD_0'];j['materials'][i]['pbrMetallicRoughness']['baseColorTexture']['texCoord']=0
z=json.dumps(j,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out=pathlib.Path('arm_shield_navy_heraldic_native_uv_review.glb');out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(buf))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(buf),0x004E4942)+buf);assert hashlib.sha256(out.read_bytes()).hexdigest()=='7be8f3b747f846aeab5bbce6424f6b58a9cc68fe66dfbf9785fc293f06abc2fc';print(hashlib.sha256(out.read_bytes()).hexdigest())

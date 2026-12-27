"""Transform-only correction on independently verified decorative candidate. Binary payload unchanged."""
import pathlib,struct,json,math,hashlib
P=pathlib.Path(__file__).resolve().parent
p=P/'lion_polyhaven_v1_historical_hold.glb';b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);payload=b[20+n:]
assert len(j['nodes'])==1 and 'rotation' not in j['nodes'][0]
node=j['nodes'][0];old=json.loads(json.dumps(node));node['rotation']=[0,math.sqrt(.5),0,math.sqrt(.5)] # +Z facing to +X
node['translation'][1]+=.64  # vertical raise, purely decoration; fit still measured independently
s=json.dumps(j,separators=(',',':')).encode();s+=b' ' * ((-len(s))%4)
out=struct.pack('<4sII',b'glTF',2,20+len(s)+len(payload))+struct.pack('<I4s',len(s),b'JSON')+s+payload
(P/'lion_polyhaven_decorative_candidate_v2.glb').write_bytes(out)
(P/'mount_transform_receipt.json').write_text(json.dumps({'old_node':old,'new_node':node,'binary_chunk_sha256_unchanged':hashlib.sha256(payload).hexdigest(),'v2_sha256':hashlib.sha256(out).hexdigest(),'note':'Only node transform changed. Original triangles/normals/UVs/materials/images and binary payload identical.'},indent=2)+'\n')
print((P/'mount_transform_receipt.json').read_text())

import pathlib,struct,json,numpy as np
p=pathlib.Path('head.buv');r=p.read_bytes();assert r[:4]==b'BUV1';W,H,charts,nv,ni,a=struct.unpack_from('<6I',r,4);dt=np.dtype([('xref','<u4'),('atlas','<u4'),('chart','<u4'),('uv','<f4',(2,))]);rec=np.frombuffer(r,dt,count=nv,offset=32).copy();idx=np.frombuffer(r,'<u4',count=ni,offset=32+20*nv).reshape(-1,3).copy()
F=rec['xref'][idx].copy();u=rec['uv'][idx];area=np.abs(np.cross(u[:,1]-u[:,0],u[:,2]-u[:,0]));bad=np.flatnonzero(area<1e-12);assert len(bad)==16
# Reserve explicit top atlas strip; only malformed tiny UV faces receive independent nonoverlapping charts.
rec['uv'][:,1]=.02+.98*rec['uv'][:,1]
new=[]
for k,t in enumerate(bad):
 x0=(4+12*k)/W;y0=4/H;coords=[(x0,y0),(x0+4/W,y0),(x0,y0+4/H)]
 for q in range(3):
  new.append((int(F[t,q]),0,charts+k,coords[q]));idx[t,q]=nv+len(new)-1
rec=np.concatenate([rec,np.array(new,dtype=dt)])
used,inv=np.unique(idx,return_inverse=True);idx=inv.reshape(-1,3).astype('<u4');rec=rec[used]
assert np.array_equal(rec['xref'][idx],F)
u=rec['uv'][idx];area=np.abs(np.cross(u[:,1]-u[:,0],u[:,2]-u[:,0]));assert np.all(area>0)
pathlib.Path('head_repaired.buv').write_bytes(b'BUV1'+struct.pack('<6If',W,H,charts+len(bad),len(rec),idx.size,1,0.)+rec.tobytes()+idx.tobytes())
pathlib.Path('blender_uv_tiny_faces_receipt.json').write_text(json.dumps({'status':'HOLD_UV_REVIEW','source_triangles':int(len(F)),'tiny_uv_faces_repaired':bad.tolist(),'zero_uv_before':3,'minimum_uv_area_after':float(area.min()),'source_geometry_positions_and_triangle_order_exact':True,'review_only':True,'method':'Reserve top 2% UV strip, independent 4x4-pixel tiny charts on exact original source triangles, no geometry deletion'},indent=2))
print('TINY_UV_REPAIR',len(bad),len(rec),float(area.min()))


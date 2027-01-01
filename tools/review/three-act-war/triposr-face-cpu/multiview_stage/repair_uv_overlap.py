import pathlib,struct,json,subprocess,numpy as np
p=pathlib.Path('head_repaired.buv');r=p.read_bytes();assert r[:4]==b'BUV1';W,H,charts,nv,ni,a=struct.unpack_from('<6I',r,4);dt=np.dtype([('xref','<u4'),('atlas','<u4'),('chart','<u4'),('uv','<f4',(2,))]);rec=np.frombuffer(r,dt,count=nv,offset=32).copy();idx=np.frombuffer(r,'<u4',count=ni,offset=32+20*nv).reshape(-1,3).copy();F=rec['xref'][idx].copy()
# One explicit reserved strip for all independently validated conflict faces.
rec['uv'][:,1]=.08+.92*rec['uv'][:,1];tile=12;cols=W//tile;capacity=int((.08*H-8)//tile)*cols;used=0;steps=[]
for k in range(4):
 path=pathlib.Path('atlas_overlap_'+str(k)+'.ras');out=path.with_suffix('.out')
 path.write_bytes(b'RAS1'+struct.pack('<4I',W,H,len(rec),len(idx))+(rec['uv']*np.array([W,H])).astype('<f4').tobytes()+np.zeros(len(rec),'<f4').tobytes()+idx.astype('<u4').tobytes())
 msg=subprocess.check_output(['./raster',str(path),str(out)],text=True);print(msg.strip(),flush=True);pairs=pathlib.Path(str(out)+'.overlap')
 n=int(msg.split('overlapping_hits=')[1]);steps.append({'iteration':k,'overlapping_pixels':n})
 if n==0:break
 if k==3:raise ValueError('UV overlap remains; review HOLD')
 bad=np.unique(np.loadtxt(pairs,dtype=np.int64));assert len(bad)>0 and used+len(bad)<=capacity
 steps[-1]['isolated_exact_triangle_ids']=bad.tolist()
 records=[]
 for t in bad:
  x0=(4+(used%cols)*tile)/W;y0=(4+(used//cols)*tile)/H
  coords=[(x0,y0),(x0+6/W,y0),(x0,y0+6/H)]
  for q in range(3):records.append((int(F[t,q]),0,charts+used,coords[q]));idx[t,q]=len(rec)+len(records)-1
  used+=1
 rec=np.concatenate([rec,np.array(records,dtype=dt)])
assert n==0
keep,inv=np.unique(idx,return_inverse=True);idx=inv.reshape(-1,3).astype('<u4');rec=rec[keep];assert np.array_equal(rec['xref'][idx],F)
u=rec['uv'][idx];area=np.abs(np.cross(u[:,1]-u[:,0],u[:,2]-u[:,0]));assert np.all(area>0)
pathlib.Path('head_nonoverlap.buv').write_bytes(b'BUV1'+struct.pack('<6If',W,H,charts+used,len(rec),idx.size,1,0.)+rec.tobytes()+idx.tobytes())
pathlib.Path('uv_overlap_repair_receipt.json').write_text(json.dumps({'status':'HOLD_UV_REVIEW','initial_geometry_unchanged':True,'original_triangles':len(F),'source_triangle_order_exact':True,'isolated_conflict_faces':used,'reserved_atlas_strip':.08,'steps':steps,'actual_overlap_pixels_final':0,'minimum_uv_area_after':float(area.min()),'visual_approval':False},indent=2))
print('UV_OVERLAP_REPAIRED',used,len(rec),float(area.min()))


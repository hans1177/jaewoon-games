import unittest
import numpy as np
from arap_landmarks import solve,prepare
def grid():
 v=np.array([(x/4,y/4,0.) for y in range(5) for x in range(5)],dtype=np.float64)
 f=[]
 for y in range(4):
  for x in range(4):
   a=y*5+x;f.extend(((a,a+1,a+6),(a,a+6,a+5)))
 f=np.array(f,dtype=np.int64);uv=v[:,:2].copy();j=np.zeros((len(v),4),np.uint8);w=np.zeros((len(v),4),np.float32);w[:,0]=1
 return v,f,uv,j,w
class TestARAP(unittest.TestCase):
 def test_actual_core_grid(self):
  v,f,uv,j,w=grid();p,r=solve(v,f,uv,j,w,{12:np.array([.5,.5,.12])})
  self.assertEqual(r["components"][0]["mode"],"actual_libigl_arap");self.assertTrue(r["locked_positions_exact"])
  self.assertTrue(np.array_equal(p[12],[.5,.5,.12]));self.assertGreater(r["min_rest_normal_cosine"],0)
 def test_locked_boundary_reject(self):
  v,f,uv,j,w=grid()
  with self.assertRaisesRegex(ValueError,"boundary-moving"):solve(v,f,uv,j,w,{0:np.array([0.,0.,.1])})
 def test_missing_component_reject(self):
  v,f,uv,j,w=grid();tet=np.array([[2.,2,0],[3,2,0],[2,3,0],[2,2,1.]])
  v=np.vstack((v,tet));f=np.vstack((f,np.array([[25,27,26],[25,26,28],[26,27,28],[27,25,28]])))
  uv=np.vstack((uv,np.zeros((4,2))));j=np.vstack((j,np.zeros((4,4),j.dtype)));w=np.vstack((w,np.tile([1,0,0,0],(4,1))))
  with self.assertRaisesRegex(ValueError,"missing connected-component handles"):solve(v,f,uv,j,w,{12:np.array([.5,.5,.12])})
 def test_inversion_reject(self):
  v=np.array([[0.,0,0],[1,0,0],[0,1,0],[0,0,1]])
  f=np.array([[0,2,1],[0,1,3],[1,2,3],[2,0,3]]);uv=v[:,:2].copy();j=np.zeros((4,4),np.uint8);w=np.tile([1.,0,0,0],(4,1))
  handle={i:v[i].copy() for i in range(4)};handle[3]=np.array([0.,0.,-1])
  with self.assertRaisesRegex(ValueError,"face inversion"):solve(v,f,uv,j,w,handle)
 def test_skin_seam_reject(self):
  v,f,uv,j,w=grid();v=np.vstack((v,v[0]));j=np.vstack((j,[1,0,0,0]));w=np.vstack((w,[1,0,0,0]));uv=np.vstack((uv,[0,0]))
  with self.assertRaisesRegex(ValueError,"seam skin"):solve(v,f,uv,j,w,{12:np.array([.5,.5,.12])})
if __name__=="__main__":unittest.main()


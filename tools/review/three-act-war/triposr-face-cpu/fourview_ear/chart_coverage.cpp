// Conservative bilinear footprint chart ownership. Real triangle geometry, no source texture synthesis.
#include <vector>
#include <fstream>
#include <cmath>
#include <cstdint>
#include <algorithm>
#include <iostream>
#include <cstring>
using namespace std;
template<class T> void rd(ifstream&f,vector<T>&v){if(!f.read((char*)v.data(),v.size()*sizeof(T)))throw runtime_error("truncated");}
template<class T> void wr(ofstream&f,vector<T>&v){f.write((char*)v.data(),v.size()*sizeof(T));}
int main(int argc,char**argv){
 if(argc!=3)return 2;ifstream in(argv[1],ios::binary);char magic[4];in.read(magic,4);if(memcmp(magic,"COV1",4))return 3;
 uint32_t W,H,nv,nf;in.read((char*)&W,4);in.read((char*)&H,4);in.read((char*)&nv,4);in.read((char*)&nf,4);
 if(!W||!H||W>4096||H>4096||nv>1000000||nf>1000000)return 4;
 vector<float>xy(nv*2);vector<uint32_t>f(nf*3),chart(nf);rd(in,xy);rd(in,f);rd(in,chart);
 const float radius2=2.0002f;const size_t n=size_t(W)*H; vector<int32_t>id(n,-1);vector<float>bw(n*2),dist(n,1e10);size_t conflict=0,covered_faces=0,center_faces=0;vector<pair<uint32_t,uint32_t>> conflicts;
 for(uint32_t i=0;i<nf;i++){
 uint32_t a=f[3*i],b=f[3*i+1],c=f[3*i+2];float x[3]={xy[2*a],xy[2*b],xy[2*c]},y[3]={xy[2*a+1],xy[2*b+1],xy[2*c+1]};
 float ux=x[1]-x[0],uy=y[1]-y[0],vx=x[2]-x[0],vy=y[2]-y[0],det=ux*vy-uy*vx;
 int l=max(0,int(floor(min({x[0],x[1],x[2]})-1.5f))),r=min((int)W-1,int(ceil(max({x[0],x[1],x[2]})+1.5f))),t=max(0,int(floor(min({y[0],y[1],y[2]})-1.5f))),bot=min((int)H-1,int(ceil(max({y[0],y[1],y[2]})+1.5f)));
 bool covered=false,center=false;
 for(int yy=t;yy<=bot;yy++)for(int xx=l;xx<=r;xx++){
  const float px=xx+.5f,py=yy+.5f,dx=px-x[0],dy=py-y[0];float p=0,q=0,d=1e10;
  if(abs(det)>1e-15f){p=(dx*vy-dy*vx)/det;q=(ux*dy-uy*dx)/det;if(min({p,q,1-p-q})>=-1e-6f){d=0;center=true;}}
  if(d>0){for(int k=0;k<3;k++){int z=(k+1)%3;float ex=x[z]-x[k],ey=y[z]-y[k],den=ex*ex+ey*ey;float a=den>0?clamp(((px-x[k])*ex+(py-y[k])*ey)/den,0.f,1.f):0.f;float lx=px-(x[k]+a*ex),ly=py-(y[k]+a*ey),dd=lx*lx+ly*ly;if(dd<d){d=dd;float w[3]={0,0,0};w[k]=1-a;w[z]=a;p=w[1];q=w[2];}}}
  // Exact triangle vs bilinear support square (half extents 1 texel), via SAT.
  if(d>radius2)continue;
  bool intersects=!(max({x[0],x[1],x[2]})<px-1||min({x[0],x[1],x[2]})>px+1||max({y[0],y[1],y[2]})<py-1||min({y[0],y[1],y[2]})>py+1);
  for(int k=0;k<3&&intersects;k++){int z=(k+1)%3;float nx=y[k]-y[z],ny=x[z]-x[k];float p0=nx*x[0]+ny*y[0],p1=nx*x[1]+ny*y[1],p2=nx*x[2]+ny*y[2];float cp=nx*px+ny*py,rr=abs(nx)+abs(ny);if(max({p0,p1,p2})<cp-rr||min({p0,p1,p2})>cp+rr)intersects=false;}
  if(!intersects)continue;covered=true;size_t k=size_t(yy)*W+xx;
  if(id[k]>=0&&chart[id[k]]!=chart[i]){conflict++;conflicts.emplace_back(i,(uint32_t)id[k]);continue;}
  if(d<dist[k]){dist[k]=d;id[k]=i;bw[2*k]=p;bw[2*k+1]=q;}
 }
 covered_faces+=covered;center_faces+=center;
 }
 ofstream cp(string(argv[2])+".conflicts");for(auto p:conflicts)cp<<p.first<<" "<<p.second<<"\n";
 ofstream out(argv[2],ios::binary);wr(out,id);wr(out,bw);wr(out,dist);
 cout<<"COVERAGE "<<W<<"x"<<H<<" conservative_faces="<<covered_faces<<" center_faces="<<center_faces<<" interchart_filter_conflicts="<<conflict<<"\n";
 return out?0:5;}


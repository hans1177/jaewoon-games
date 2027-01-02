#include <vector>
#include <fstream>
#include <cmath>
#include <cstdint>
#include <algorithm>
#include <limits>
#include <iostream>
#include <stdexcept>
#include <cstring>
using namespace std;
template<typename T> void readv(ifstream& f,vector<T>& v){if(!f.read((char*)v.data(),v.size()*sizeof(T)))throw runtime_error("truncated");}
template<typename T> void writev(ofstream& f,vector<T>& v){f.write((char*)v.data(),v.size()*sizeof(T));}
int main(int argc,char**argv){
 if(argc!=3)return 2;ifstream in(argv[1],ios::binary);char magic[4];in.read(magic,4);if(memcmp(magic,"RAS1",4))return 3;
 uint32_t W,H,nv,nf;in.read((char*)&W,4);in.read((char*)&H,4);in.read((char*)&nv,4);in.read((char*)&nf,4);if(!W||!H||W>4096||H>4096||nv>1000000||nf>1000000)return 4;
 vector<float> xy(nv*2),z(nv);vector<uint32_t> f(nf*3);readv(in,xy);readv(in,z);readv(in,f);
 size_t NN=size_t(W)*H;vector<int32_t> id(NN,-1);vector<float> depth(NN,-1e10),w(NN*2);size_t overlap=0; vector<pair<uint32_t,uint32_t>> overlap_pairs; bool want_pairs=string(argv[1]).find("atlas")!=string::npos;
 for(uint32_t i=0;i<nf;i++){uint32_t a=f[3*i],b=f[3*i+1],c=f[3*i+2];if(max({a,b,c})>=nv)return 5;
 float x=xy[2*a], y=xy[2*a+1],u=xy[2*b]-x,v=xy[2*b+1]-y,s=xy[2*c]-x,t=xy[2*c+1]-y;float det=u*t-v*s;if(abs(det)<1e-10)continue;
 int l=max(0,(int)floor(min({x,x+u,x+s}))),r=min((int)W-1,(int)ceil(max({x,x+u,x+s}))),top=max(0,(int)floor(min({y,y+v,y+t}))),bot=min((int)H-1,(int)ceil(max({y,y+v,y+t})));
 for(int yy=top;yy<=bot;yy++)for(int xx=l;xx<=r;xx++){float dx=xx+.5-x,dy=yy+.5-y;float p=(dx*t-dy*s)/det,q=(u*dy-v*dx)/det,h=1-p-q;if(min({p,q,h})<-1e-5)continue;float zz=h*z[a]+p*z[b]+q*z[c];size_t k=size_t(yy)*W+xx;
 if(id[k]>=0&&min({p,q,h})>1e-4&&min({w[2*k],w[2*k+1],1-w[2*k]-w[2*k+1]})>1e-4){overlap++; if(want_pairs)overlap_pairs.emplace_back(i,(uint32_t)id[k]);}
 if(zz>depth[k]){id[k]=i;depth[k]=zz;w[2*k]=p;w[2*k+1]=q;}
 }}
 if(want_pairs){ofstream pairout(string(argv[2])+".overlap"); for(auto p:overlap_pairs)pairout<<p.first<<" "<<p.second<<"\n";}
 ofstream out(argv[2],ios::binary);writev(out,id);writev(out,w);writev(out,depth);cout<<"RASTER_OK "<<W<<"x"<<H<<" overlapping_hits="<<overlap<<"\n";
 return out?0:6;}


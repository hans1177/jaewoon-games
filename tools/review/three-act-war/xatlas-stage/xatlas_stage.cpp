#include "xatlas.h"
#include <cstdint>
#include <cstring>
#include <fstream>
#include <iostream>
#include <limits>
#include <vector>
#include <cmath>
#include <stdexcept>
static_assert(sizeof(float)==4 && sizeof(uint32_t)==4);
template<class T> void readv(std::istream& f,std::vector<T>& v){if(!f.read(reinterpret_cast<char*>(v.data()),v.size()*sizeof(T)))throw std::runtime_error("truncated input");}
template<class T> void writev(std::ostream& f,const std::vector<T>& v){f.write(reinterpret_cast<const char*>(v.data()),v.size()*sizeof(T));}
template<class T> void write1(std::ostream& f,T v){f.write(reinterpret_cast<const char*>(&v),sizeof(T));}
int main(int argc,char**argv){
 if(argc!=3){std::cerr<<"usage: xatlas_stage input.uvat output.xat\n";return 2;}
 try {
  std::ifstream in(argv[1],std::ios::binary);char magic[4];in.read(magic,4);
  if(!in||std::memcmp(magic,"UVAT",4)!=0)throw std::runtime_error("bad input header");
  uint32_t nv,nf;in.read(reinterpret_cast<char*>(&nv),4);in.read(reinterpret_cast<char*>(&nf),4);
  if(!in||nv==0||nf==0||nv>10000000||nf>10000000)throw std::runtime_error("invalid counts");
  std::vector<float> pos(size_t(nv)*3),nor(size_t(nv)*3);
  std::vector<uint32_t> indices(size_t(nf)*3),materials(nf);
  readv(in,pos);readv(in,nor);readv(in,indices);readv(in,materials);
  if(in.peek()!=EOF)throw std::runtime_error("unexpected trailing input");
  for(float v:pos)if(!std::isfinite(v))throw std::runtime_error("nonfinite position");
  for(float v:nor)if(!std::isfinite(v))throw std::runtime_error("nonfinite normal");
  for(auto i:indices)if(i>=nv)throw std::runtime_error("invalid index");
  xatlas::Atlas *atlas=xatlas::Create();
  xatlas::MeshDecl d;d.vertexCount=nv;d.vertexPositionData=pos.data();d.vertexPositionStride=12;d.vertexNormalData=nor.data();d.vertexNormalStride=12;d.indexData=indices.data();d.indexCount=static_cast<uint32_t>(indices.size());d.indexFormat=xatlas::IndexFormat::UInt32;d.faceCount=nf;d.faceMaterialData=materials.data();
  auto err=xatlas::AddMesh(atlas,d,1);
  if(err!=xatlas::AddMeshError::Success){xatlas::Destroy(atlas);throw std::runtime_error("xatlas AddMesh failed");}
  xatlas::ChartOptions ch; xatlas::PackOptions p;p.resolution=1024;p.padding=4;p.bilinear=true;p.blockAlign=true;p.createImage=true;p.bruteForce=false;
  xatlas::Generate(atlas,ch,p);
  if(atlas->atlasCount!=1||atlas->meshCount!=1||atlas->width==0||atlas->height==0){xatlas::Destroy(atlas);throw std::runtime_error("expected a single valid atlas");}
  const auto&m=atlas->meshes[0];if(m.indexCount!=indices.size())throw std::runtime_error("triangle count changed");
  std::ofstream out(argv[2],std::ios::binary);out.write("XAT1",4);
  for(uint32_t v:{atlas->width,atlas->height,atlas->chartCount,m.vertexCount,m.indexCount,atlas->atlasCount})write1(out,v);
  write1(out,atlas->utilization[0]);
  for(uint32_t i=0;i<m.vertexCount;i++){
   const auto&v=m.vertexArray[i];if(v.xref>=nv||v.atlasIndex!=0||v.chartIndex<0||!std::isfinite(v.uv[0])||!std::isfinite(v.uv[1]))throw std::runtime_error("invalid xatlas remap");
   write1(out,v.xref);write1(out,v.atlasIndex);write1(out,v.chartIndex);write1(out,v.uv[0]/atlas->width);write1(out,v.uv[1]/atlas->height);
  }
  out.write(reinterpret_cast<const char*>(m.indexArray),m.indexCount*4ull);
  out.write(reinterpret_cast<const char*>(atlas->image),size_t(atlas->width)*atlas->height*4);
  if(!out)throw std::runtime_error("output write failed");
  std::cout<<"XATLAS_OK width="<<atlas->width<<" height="<<atlas->height<<" charts="<<atlas->chartCount<<" vertices="<<m.vertexCount<<" indices="<<m.indexCount<<" utilization="<<atlas->utilization[0]<<"\n";
  xatlas::Destroy(atlas);return 0;
 }catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}
}

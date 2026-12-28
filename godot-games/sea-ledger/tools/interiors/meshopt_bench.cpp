#include "meshoptimizer.h"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <cstring>
#include <vector>
#include <cassert>
using V=std::array<float,16>;
using T=std::array<V,3>;
template<class X>void write(std::ofstream& f,const X& x){f.write((const char*)&x,sizeof(X));}
int main(int argc,char**argv){
std::cout<<"name,triangles,vertices_original,vertices_optimized,bytes_original,bytes_optimized,acmr_indexed,acmr_reorder,fetch_indexed,fetch_reorder,lossless_ms,simplify_triangles,simplify_error,simplify_ms,exact_triangles\n";
for(int k=1;k<argc;k++){
 std::string path=argv[k]; std::ifstream f(path,std::ios::binary); uint32_t n; f.read((char*)&n,4);assert(n%3==0&&n>0);
 std::vector<V> source(n);f.read((char*)source.data(),n*sizeof(V));assert(f);
 auto start=std::chrono::steady_clock::now();
 std::vector<unsigned> remap(n),idx(n),cache(n);auto nv=meshopt_generateVertexRemap(remap.data(),nullptr,n,source.data(),n,sizeof(V));
 std::vector<V> unique(nv),optimized(nv);meshopt_remapVertexBuffer(unique.data(),source.data(),n,sizeof(V),remap.data());meshopt_remapIndexBuffer(idx.data(),nullptr,n,remap.data());
 auto pre=meshopt_analyzeVertexCache(idx.data(),n,nv,16,0,0);
 auto fetchpre=meshopt_analyzeVertexFetch(idx.data(),n,nv,sizeof(V));
 meshopt_optimizeVertexCache(cache.data(),idx.data(),n,nv);
 auto nopt=meshopt_optimizeVertexFetch(optimized.data(),cache.data(),n,unique.data(),nv,sizeof(V)); assert(nopt==nv);
 auto post=meshopt_analyzeVertexCache(cache.data(),n,nv,16,0,0);auto fetchpost=meshopt_analyzeVertexFetch(cache.data(),n,nv,sizeof(V));
 auto elapsed=std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-start).count();
 // Exact oriented triangles with full attributes, including UV and tangent handedness.
 std::vector<T> a(n/3),b(n/3);
 for(unsigned i=0;i<n/3;i++){for(int j=0;j<3;j++){a[i][j]=source[i*3+j];b[i][j]=optimized[cache[i*3+j]];} }
 auto order=[](const T& x,const T& y){return memcmp(x.data(),y.data(),sizeof(T))<0;};
 std::sort(a.begin(),a.end(),order);std::sort(b.begin(),b.end(),order);assert(memcmp(a.data(),b.data(),a.size()*sizeof(T))==0);
 std::ofstream out(path.substr(0,path.size()-4)+".opt",std::ios::binary);uint32_t count=nv;write(out,count);write(out,n);out.write((char*)optimized.data(),nv*sizeof(V));out.write((char*)cache.data(),n*4);out.close();
 // Optional trial only: lock all open borders, retain position/normal/tangent/color/UV weights and tight relative error.
 std::vector<unsigned> simp(n);float error=0;float weights[13]={1,1,1,.5,.5,.5,1,1,1,1,1,2,2};
 auto ss=std::chrono::steady_clock::now();
 auto sc=meshopt_simplifyWithAttributes(simp.data(),idx.data(),n,unique[0].data(),nv,sizeof(V),unique[0].data()+3,sizeof(V),weights,13,nullptr,(n/6)*3,.001f,meshopt_SimplifyLockBorder,&error);
 auto se=std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-ss).count();
 std::cout<<path<<","<<n/3<<","<<n<<","<<nv<<","<<n*sizeof(V)<<","<<nv*sizeof(V)+n*4<<","<<pre.acmr<<","<<post.acmr<<","<<fetchpre.overfetch<<","<<fetchpost.overfetch<<","<<elapsed<<","<<sc/3<<","<<error<<","<<se<<",PASS\n";
}
}

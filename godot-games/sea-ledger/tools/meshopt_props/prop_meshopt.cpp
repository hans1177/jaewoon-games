#include "meshoptimizer.h"
#include <cstdint>
#include <vector>
extern "C" {
// Caller retains all source bytes; this routine only changes index topology and vertex ordering.
size_t prop_opt(const unsigned* in,size_t ni,const unsigned char* vertices,size_t nv,size_t stride,unsigned* out,unsigned char* data,float* metrics){
 if(!ni||!nv||ni%3||stride>256||!stride||stride%4)return 0;
 for(size_t i=0;i<ni;i++)if(in[i]>=nv)return 0;
 std::vector<unsigned> remap(nv),idx(ni),cache(ni);
 size_t n=meshopt_generateVertexRemap(remap.data(),in,ni,vertices,nv,stride);
 std::vector<unsigned char> unique(n*stride);
 meshopt_remapVertexBuffer(unique.data(),vertices,nv,stride,remap.data());
 meshopt_remapIndexBuffer(idx.data(),in,ni,remap.data());
 metrics[0]=meshopt_analyzeVertexCache(in,ni,nv,16,0,0).acmr;
 metrics[1]=meshopt_analyzeVertexFetch(in,ni,nv,stride).overfetch;
 // Individual remap-only and cache-only metrics for a fair combination comparison.
 metrics[4]=meshopt_analyzeVertexCache(idx.data(),ni,n,16,0,0).acmr;
 metrics[5]=meshopt_analyzeVertexFetch(idx.data(),ni,n,stride).overfetch;
 std::vector<unsigned> cache_only(ni);
 meshopt_optimizeVertexCache(cache_only.data(),in,ni,nv);
 metrics[6]=meshopt_analyzeVertexCache(cache_only.data(),ni,nv,16,0,0).acmr;
 metrics[7]=meshopt_analyzeVertexFetch(cache_only.data(),ni,nv,stride).overfetch;
 meshopt_optimizeVertexCache(cache.data(),idx.data(),ni,n);
 size_t final_n=meshopt_optimizeVertexFetch(data,cache.data(),ni,unique.data(),n,stride);
 metrics[2]=meshopt_analyzeVertexCache(cache.data(),ni,final_n,16,0,0).acmr;
 metrics[3]=meshopt_analyzeVertexFetch(cache.data(),ni,final_n,stride).overfetch;
 for(size_t i=0;i<ni;i++)out[i]=cache[i];
 return final_n;
}
}

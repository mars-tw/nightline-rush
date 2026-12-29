// SPDX-License-Identifier: AGPL-3.0-only
// Two-band accessibility bake. Source axes: X across, Y up, front at -Z.
// nvcc -O3 -std=c++17 -arch=native -o bake visibility.cu
#include <cuda_runtime.h>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>
#include <algorithm>
#include <chrono>
#include <string>
#define CHECK(call) do{cudaError_t e=(call);if(e!=cudaSuccess){fprintf(stderr,"CUDA %d: %s\n",__LINE__,cudaGetErrorString(e));return 4;}}while(0)
constexpr int NX=128, NY=96, NZ=256, N=NX*NY*NZ, B=N/8, RAYS=4096;
constexpr float CELL=.023f;
__device__ __forceinline__ bool occupied(const uint32_t* grid,int i){
 return (grid[i>>5]>>(i&31))&1u;
}
__global__ void integrate(const uint32_t* __restrict__ grid,const int* indices,const float3* rays,uchar2* values){
 const int key=indices[blockIdx.x];
 const float x=(key%NX)+.5f,y=((key/NX)%NY)+.5f,z=(key/(NX*NY))+.5f;
 float ambient=0.f,sky=0.f;
 for(int k=threadIdx.x;k<RAYS;k+=blockDim.x){
  float3 r=rays[k];
  float loss=0.f;
  // Skip the voxelised shell itself. Trace up to 55 cm. Smooth distance response avoids hard seams.
  for(int step=0;step<32;++step){
   float t=1.65f+step*.715f;
   int xx=int(floorf(x+r.x*t)), yy=int(floorf(y+r.y*t)), zz=int(floorf(z+r.z*t));
   if(xx<0||xx>=NX||yy<0||yy>=NY||zz<0||zz>=NZ)break;
   bool ground=yy<3;
   if(ground||occupied(grid,(zz*NY+yy)*NX+xx)){
    const float u=1.f-(t-1.65f)/22.88f;
    loss=u*u*(3.f-2.f*u)*(ground?.6f:1.f);
    break;
   }
  }
  ambient+=1.f-loss;
  sky+=(1.f-loss)*fmaxf(r.y,0.f);
 }
 for(int i=16;i>0;i/=2){
  ambient+=__shfl_down_sync(0xffffffff,ambient,i);
  sky+=__shfl_down_sync(0xffffffff,sky,i);
 }
 __shared__ float2 partial[8];
 if(threadIdx.x%32==0)partial[threadIdx.x/32]=make_float2(ambient,sky);
 __syncthreads();
 if(threadIdx.x==0){
  float a=0,s=0;
  for(auto v:partial){a+=v.x;s+=v.y;}
  values[blockIdx.x]=make_uchar2((unsigned char)min(255,__float2int_rn(a*(255.f/RAYS))),
                                (unsigned char)min(255,__float2int_rn(s*(1020.f/RAYS))));
 }
}
int main(int argc,char**argv){
 if(argc!=3)return 2;
 cudaDeviceProp prop{}; CHECK(cudaGetDeviceProperties(&prop,0));
 printf("GPU %s SM %d.%d\n",prop.name,prop.major,prop.minor); fflush(stdout);
 FILE* in=fopen(argv[1],"rb");FILE* out=fopen(argv[2],"wb");if(!in||!out)return 3;
 std::vector<float3> sphere(RAYS);
 for(int i=0;i<RAYS;++i){
  double y=1.-(i+.5)*2./RAYS, r=sqrt(1.-y*y),phi=i*2.399963229728653;
  sphere[i]=make_float3(r*cos(phi),y,r*sin(phi));
 }
 float3* rays; uint32_t* grid; int* indices; uchar2* scores;
 CHECK(cudaMalloc(&rays,sizeof(float3)*RAYS));
 CHECK(cudaMalloc(&grid,B)); CHECK(cudaMalloc(&indices,N*sizeof(int)));CHECK(cudaMalloc(&scores,N*sizeof(uchar2)));
 CHECK(cudaMemcpy(rays,sphere.data(),sizeof(float3)*RAYS,cudaMemcpyHostToDevice));
 std::vector<uint8_t> blob(2*B); int jobs=0;int64_t total=0;
 auto t=std::chrono::steady_clock::now();
 while(true){
  size_t count=fread(blob.data(),1,2*B,in);
  if(!count)break;
  if(count!=2*B)return 6;
  std::vector<int> ids;
  for(int i=0;i<B;i++)if(blob[B+i])for(int j=0;j<8;j++)if((blob[B+i]>>j)&1)ids.push_back(i*8+j);
  if(ids.empty())return 7;
  CHECK(cudaMemcpy(grid,blob.data(),B,cudaMemcpyHostToDevice));
  CHECK(cudaMemcpy(indices,ids.data(),ids.size()*sizeof(int),cudaMemcpyHostToDevice));
  integrate<<<ids.size(),256>>>(grid,indices,rays,scores);
  CHECK(cudaGetLastError());
  std::vector<uchar2> values(ids.size());
  CHECK(cudaMemcpy(values.data(),scores,values.size()*sizeof(uchar2),cudaMemcpyDeviceToHost));
  if(fwrite(values.data(),sizeof(uchar2),values.size(),out)!=values.size())return 8;
  total+=ids.size();jobs++;
  if(jobs%10==0){printf("baked %d %lld\n",jobs,(long long)total);fflush(stdout);}
 }
 fclose(in);fclose(out);
 printf("DONE %d cells %lld rays %lld seconds %.3f\n",jobs,(long long)total,(long long)total*RAYS,
  std::chrono::duration<double>(std::chrono::steady_clock::now()-t).count());
 return 0;
}

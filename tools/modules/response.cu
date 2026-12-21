// SPDX-License-Identifier: AGPL-3.0-only
// NVIDIA CUDA, offline split-sum dielectric clear coat and finite-area contact shadow.
// RG = scale/bias, B = tread shadow, A = load-dependent contact half length (mm).
#include <cuda_runtime.h>
#include <cmath>
#include <cstdio>
#define CHECK(expr) do{cudaError_t err=expr;if(err!=cudaSuccess){fprintf(stderr,"%s\n",cudaGetErrorString(err));return 2;}}while(0)
constexpr int N=128,SAMPLES=8192;
__device__ float masking(float x,float a2) {
 return 2.f*x/fmaxf(1.e-6f,x+sqrtf(a2+(1.f-a2)*x*x));
}
__device__ unsigned char byte01(float n){return __float2int_rn(255.f*__saturatef(n));}
__global__ void integrate(uchar4* data) {
 const int i=blockIdx.x*blockDim.x+threadIdx.x;
 if (i>=N*N)return;
 float v=(float(i%N)+.5f)/N, r=(float(i/N)+.5f)/N;
 float vx=sqrtf(1.f-v*v),aa=r*r*r*r;
 float A=0.f,B=0.f,C=0.f;
 for(unsigned k=0;k<SAMPLES;k++){
  float phi=(k+.5f)*6.28318530718f/SAMPLES;
  float q=__brev(k)*2.3283064365386963e-10f;
  float h=sqrtf((1.f-q)/(1.f+(aa-1.f)*q)),w=sqrtf(fmaxf(0,1.f-h*h));
  float s,c;__sincosf(phi,&s,&c);
  float voh=fmaxf(0,vx*w*c+v*h),l=2.f*voh*h-v;
  if(l>0){
   float G=masking(v,aa)*masking(l,aa)*voh/fmaxf(.00001f,h*v);
   float e=1.f-voh,F=e*e*e*e*e; A+=(1.f-F)*G;B+=F*G;
  }
  // Integrate an area emitter above a rounded 266 mm tyre, 710 mm unladen diameter.
  float blur=sqrtf(q);
  float x=fabsf(v*.32f+.048f*c*blur),z=fabsf(r*.38f+.053f*s*blur);
  float edge=fmaxf(x-.102f,0.f);
  float gap=fmaxf(0.f,.344f-sqrtf(fmaxf(0.f,.355f*.355f-z*z-7.f*edge*edge)));
  C+=expf(-29.f*gap-450.f*edge*edge);
 }
 float crush=.005f+.013f*v;
 float len=sqrtf(crush*(.710f-crush));
 data[i]=make_uchar4(byte01(A/SAMPLES),byte01(B/SAMPLES),byte01(C/SAMPLES),__float2int_rn(len*1000.f));
}
int main(){
 cudaDeviceProp p;CHECK(cudaGetDeviceProperties(&p,0));
 uchar4* output;CHECK(cudaMalloc(&output,N*N*sizeof(uchar4)));
 integrate<<<N*N/128,128>>>(output); CHECK(cudaGetLastError());
 uchar4 cpu[N*N];CHECK(cudaMemcpy(cpu,output,sizeof(cpu),cudaMemcpyDeviceToHost));
 if(cpu[N-1].x<245||cpu[0].z<220||cpu[N*N-1].z>8||cpu[N-1].w<=cpu[0].w)return 3;
 FILE* f=fopen("out/response.bin","wb");if(!f)return 4;
 fwrite(cpu,1,sizeof(cpu),f);fclose(f);
 printf("DEVICE %s samples %d contact %d..%d mm\n",p.name,N*N*SAMPLES,cpu[0].w,cpu[N-1].w);
}

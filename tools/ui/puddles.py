# 水窪遮罩：512×512 灰階、四邊無縫。白是積水，邊緣窄，形狀不規則，有大有小
import numpy as np,cv2
from PIL import Image
N=512;rng=np.random.default_rng(24)
def noise(lo,hi,p=1.6):       # 用頻率合成，天生四邊接得起來
    f=np.fft.fftfreq(N)*N;fx,fy=np.meshgrid(f,f);r=np.hypot(fx,fy*1.0);a=np.where((r>=lo)&(r<=hi),1/np.maximum(r,1)**p,0)
    z=np.fft.ifft2(a*np.exp(2j*np.pi*rng.random((N,N)))).real;return (z-z.mean())/z.std()
def warp(z,dx,dy):
    y,x=np.mgrid[0:N,0:N].astype(np.float32);return cv2.remap(np.tile(z,(3,3)).astype(np.float32),(x+dx+N).astype(np.float32),(y+dy+N).astype(np.float32),cv2.INTER_CUBIC)
big=noise(2,9,1.1);mid=noise(6,26,1.2);dx,dy=noise(3,14)*13,noise(3,14)*13
h=warp(big+.55*mid,dx,dy)+.10*noise(24,90,1.)
t=np.quantile(h,.80);m=np.clip((h-t)/.09+.5,0,1)
hard=(np.tile(m,(3,3))>.5).astype(np.uint8);n,l,s,_=cv2.connectedComponentsWithStats(hard)
small=np.isin(l,np.where(s[:,4]<70)[0]);m=np.where(small[N:2*N,N:2*N],0,m)      # 太碎的點拿掉
m=m*m*(3-2*m);Image.fromarray((m*255+.5).astype(np.uint8),'L').save('app/art/terrain/puddles.png')
print('積水面積 %.1f%%'%(m.mean()*100),'左右接縫差',np.abs(m[:,0]-m[:,-1]).max().round(3),'一般相鄰差',np.abs(np.diff(m,axis=1)).max().round(3))

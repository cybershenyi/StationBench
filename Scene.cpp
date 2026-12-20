#include <cstring>
#include <vector>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <algorithm>
using namespace std;
using Bytes=vector<uint8_t>;
struct Color{double r,g,b;};
static Color mix(Color a,Color b,double f){
 f=clamp(f,0.,1.);return {a.r+(b.r-a.r)*f,a.g+(b.g-a.g)*f,a.b+(b.b-a.b)*f};
}
static double noise(unsigned n){
 n ^= n>>16;n*=0x7feb352dU;n^=n>>15;n*=0x846ca68bU;n^=n>>16;return double(n)/4294967295.-.5;
}
static double ridge(double x,unsigned seed){
 double y=0;
 for(double a=.23;a>.0004;a*=.52){
  int k=floor(x);double f=x-k;
  y+=a*((1-f)*noise(seed+k)+f*noise(seed+k+1));x*=2.09;seed+=1200;
 }return y;
}
static void be(Bytes& b,unsigned n,int count=4){while(count--) b.push_back(n>>(8*count));}
static void ascii(Bytes& b,const char*s){while(*s)b.push_back(*s++);}
extern "C" int scene(const char* dst,int w){
 int h=w*2/3,n=w*h;
 Bytes data(n*16),comp(n*3),meta;
 const char* names[]={"Valley","Sierra","Horizon","Solstice"};
 for(int i=0;i<w;++i){
  double x=double(i)/w;
  double z[]={.87-.23*abs(x-.48)+ridge(x*4,1),.70-.25*abs(x-.6)+ridge(x*5,77),.55+ridge(x*6,55)};
  for(int j=0;j<h;j++){
   int k=j*w+i;
   double y=double(j)/h,dx=(x-.68)*1.5,dy=y-.36,d=sqrt(dx*dx+dy*dy);
   Color sky=mix({28,26,80},{182,91,157},y*2.5);
   sky=mix(sky,{255,153,94},(y-.26)*3.3);
   sky=mix(sky,{255,185,94},.72*exp(-8*d*d));
   if(d<.154)sky=mix({255,248,192},{255,185,102},(y-.24)*3.8);
   else if(noise(k)>.4994&&y<.28)sky={255,233,193};
   Color c[]={mix({32,21,56},{10,16,36},(y-.66)*3),mix({115,56,122},{227,111,115},(y-.55)*3),
              mix({219,103,117},{255,187,122},(y-.39)*4),sky};
   bool seen=false;
   for(int l=0;l<4;l++){
    int p=(4*l)*n+k;
    double grain=noise(k+l*n)*10;
    bool on=l==3||y>z[l];
    data[p+3*n]=on?255:0;
    double v[]={c[l].r,c[l].g,c[l].b};
    for(int q=0;q<3;q++){
     data[p+q*n]=on?clamp(v[q]+grain,0.,255.):0;
     if(on&&!seen)comp[k+q*n]=data[p+q*n];
    }
    seen|=on;
   }
  }
 }
 // PSD 1.0, uncompressed 8-bit RGB. Four layer records and a merged preview.
 be(meta,4,2);
 for(int l=0;l<4;l++){
  be(meta,0);be(meta,0);be(meta,h);be(meta,w);be(meta,4,2);
  for(int ch=0;ch<4;ch++){be(meta,ch==3?65535:ch,2);be(meta,n+2);}
  ascii(meta,"8BIMnorm");be(meta,0xff000800);
  Bytes extra(8);extra.push_back(strlen(names[l]));ascii(extra,names[l]);while(extra.size()%4)extra.push_back(0);
  be(meta,extra.size());meta.insert(meta.end(),extra.begin(),extra.end());
 }
 unsigned size=meta.size()+16*(n+2);
 Bytes header;ascii(header,"8BPS");be(header,1,2);header.resize(12);be(header,3,2);be(header,h);be(header,w);
 be(header,8,2);be(header,3,2);be(header,0);be(header,0);be(header,size+8);be(header,size);
 FILE*f=fopen(dst,"wb");if(!f)return 1;
 fwrite(header.data(),1,header.size(),f);fwrite(meta.data(),1,meta.size(),f);
 for(int q=0;q<16;q++){fwrite("\0\0",1,2,f);fwrite(data.data()+q*n,1,n,f);}
 fwrite("\0\0\0\0\0\0",1,6,f);fwrite(comp.data(),1,comp.size(),f);
 int e=ferror(f);return fclose(f)||e;
}
#ifdef SAMPLE
int main(){return scene("trial/Summit.psd",1536);}
#endif

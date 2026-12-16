#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef struct{float x,y,z;}V; 
static inline V v(float x,float y,float z){V a={x,y,z};return a;}
static inline V sub(V a,V b){return v(a.x-b.x,a.y-b.y,a.z-b.z);} static inline V add(V a,V b){return v(a.x+b.x,a.y+b.y,a.z+b.z);} static inline V mul(V a,float s){return v(a.x*s,a.y*s,a.z*s);}
static inline float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;} static inline float len(V a){return sqrtf(dot(a,a));} static inline V nrm(V a){return mul(a,1/len(a));}
static inline float mn(float a,float b){return a<b?a:b;} static inline float mx(float a,float b){return a>b?a:b;} static inline float cl(float a,float l,float h){return a<l?l:a>h?h:a;}
static inline float smin(float a,float b,float k){float h=mx(k-fabsf(a-b),0)/k;return mn(a,b)-h*h*k*.25f;}
static inline float smax(float a,float b,float k){return -smin(-a,-b,k);}
static inline float ell(V p,V c,V r){p=sub(p,c);V q=v(p.x/r.x,p.y/r.y,p.z/r.z),w=v(q.x/r.x,q.y/r.y,q.z/r.z);float k0=len(q),k1=len(w);return k1<1e-6f?-mn(r.x,mn(r.y,r.z)):k0*(k0-1)/k1;}
static inline float cone(V p,V a,V b,float r1,float r2){V ba=sub(b,a),pa=sub(p,a);float h=cl(dot(pa,ba)/dot(ba,ba),0,1);h=h; return len(sub(pa,mul(ba,h)))-(r1+(r2-r1)*h);}
static float F,M,D; static int mat;
static inline float g(float x,float s){x/=s;return expf(-x*x);}
static float map(V p){
  float f=F,m=M; V q=p; q.x=fabsf(p.x);
  // head
  float hd=ell(q,v(0,167.5f,.6f),v(7.3f+.5f*f,9.8f,9.1f)); hd=smin(hd,ell(q,v(0,160.5f,2.6f),v(4.9f+1.1f*f,6.6f,6.4f+.4f*f)),4);
  float neck=cone(q,v(0,158,-1),v(0,145,-2),4.5f+1.1f*m+1.1f*f,5.2f+1.6f*m+1.4f*f);
  // torso
  float t=ell(q,v(0,128,-.5f),v(15.5f+2.2f*m+2.2f*f,21,10.2f+1.2f*m+2.6f*f));
  t=smin(t,cone(q,v(3,145,-2),v(16.5f+2.5f*m+f,141,-1.5f),5.2f+1.f*m+f,5.f+m+f),6);
  t=smin(t,cone(q,v(2,151,-2.5f),v(12,144.5f,-2.5f),3.f+1.4f*m+f,3.f+1.4f*m+f),6);
  t=smin(t,ell(q,v(0,111,.3f+3.6f*f),v(12.6f+1.f*m+6.2f*f,18,8.6f+.5f*m+7.2f*f)),8);
  t=smin(t,ell(q,v(0,97,-.8f),v(15.4f+3.2f*f,11.5f,10.2f+2.6f*f)),8);
  t=smin(t,ell(q,v(7.4f+.8f*m,133.5f-1.5f*f,5.2f+1.6f*f),v(9.2f+1.2f*m+.4f*f,7.2f+.4f*m+.4f*f,4.6f+1.5f*m+1.f*f)),3.4f);
  t=smin(t,ell(q,v(11.5f+1.5f*m,124,-4),v(5+3.2f*m+f,14,5+1.4f*m)),5);
  if(D>0&&p.z>0){ float ab=g(p.y-114,13)*g(p.x,9); float gr=.6f*g(p.x,1.1f)*g(p.y-118,18)+.45f*g(q.x-6.4f,1.5f)*g(p.y-113,11);
    for(int i=0;i<3;i++) gr+=.42f*g(p.y-(123-7.2f*i)-.05f*q.x*q.x*.3f,1.1f)*g(p.x,5.f); t+=D*gr; t-=D*.35f*ab; }
  t=smin(t,neck,5);
  float tr=t;
  // arms
  float sx=19.f+2.6f*m+1.4f*f, ex=sx+6.f+2.2f*f, wx=sx+9.f+2.6f*f;
  float a=ell(q,v(sx,138.5f,-1),v(4.5f+2.5f*m+1.f*f,6.8f+2.f*m+.5f*f,5.f+2.2f*m+1.f*f));
  float u=3.6f+1.1f*m+1.4f*f;
  a=smin(a,cone(q,v(sx+.5f,136,-1),v(ex,110,-1.5f),u,3.5f+.5f*m+.8f*f),4);
  a=smin(a,ell(q,v(sx+3.f+f,123.5f,1.2f),v(2.7f+2.4f*m+1.1f*f,8.5f,2.7f+2.8f*m+1.f*f)),3);
  a=smin(a,ell(q,v(sx+4.f+f,124,-3.4f),v(2.6f+2.3f*m+f,9.f,2.4f+2.3f*m+f)),3);
  a=smin(a,cone(q,v(ex,110,-1.5f),v(wx,86,2.5f),3.6f+.5f*m+.6f*f,2.4f+.3f*f),3);
  a=smin(a,ell(q,v(ex+.8f,103,-.4f),v(3.3f+1.4f*m+.6f*f,8.f,3.3f+1.5f*m+.5f*f)),3);
  a=smin(a,ell(q,v(wx+.6f,79.5f,3.5f),v(2.3f,6.f,4.2f)),2.5f); a=smin(a,ell(q,v(wx+.2f,73,4.2f),v(1.9f,5.f,3.4f)),2.5f);
  a=smin(a,cone(q,v(wx-.4f,82,6),v(wx-1.2f,75.5f,8),1.3f,1.f),1.2f);
  t=smin(t,a,3.2f);
  // legs
  float hx=8.8f+.9f*f,kx=10.f+1.2f*f,ax=10.8f+1.2f*f;
  float l=cone(q,v(hx,93,-.5f),v(kx,50,1),8.4f+1.2f*m+2.4f*f,5.f+.3f*m+.9f*f);
  l=smin(l,ell(q,v(hx+1.8f,72,2.6f),v(5.6f+1.5f*m+1.2f*f,17,5.4f+1.8f*m+f)),4);
  l=smin(l,ell(q,v(kx,50.5f,2.6f),v(4.3f+.6f*f,5.f,4.f)),3);
  l=smin(l,cone(q,v(kx,48,.5f),v(ax,10,-1.8f),4.6f+.5f*f,3.1f+.4f*f),3);
  l=smin(l,ell(q,v(kx+.9f,35.5f,-2.6f),v(4.5f+1.3f*m+.9f*f,11.5f,4.6f+1.5f*m+.8f*f)),3.5f);
  float bd=smin(t,l,5);
  // clothes
  float pel=smin(tr,l,6); float sh=smax(smax(pel-1.1f,66-p.y,1.2f),p.y-100.5f,1.f); 
  sh=mx(sh,-(cone(p,v(0,60,0),v(0,82,0),1.1f,.2f)));
  V s=sub(q,v(ax+.9f,0,0)); float shoe=ell(s,v(0,4.2f,-1.5f),v(4.5f,5.6f,6.2f)); shoe=smin(shoe,ell(s,v(.5f,3.f,6.5f),v(4.5f,3.9f,8.2f)),4); shoe=smin(shoe,cone(s,v(-.8f,8,-2),v(-.8f,11,-2),4.f,3.9f),2);
  shoe=smax(shoe,-p.y,.8f);
  float band=smax(hd-.55f,fabsf(p.y-170.3f+.12f*p.z)-1.9f,.6f);
  float d=smin(bd,hd,2.5f); mat=0; if(sh<d){d=sh;mat=1;} if(shoe<d){d=shoe;mat=2;} if(band<d){d=band;mat=2;} return d;
}
static V normal(V p){float e=.05f;float d=map(p);return nrm(v(map(v(p.x+e,p.y,p.z))-d,map(v(p.x,p.y+e,p.z))-d,map(v(p.x,p.y,p.z+e))-d));}
static float shadow(V p,V l){float r=1,t=1.2f;for(int i=0;i<36&&t<70;i++){float h=map(add(p,mul(l,t)));if(h<.02f)return 0;r=mn(r,9*h/t);t+=cl(h,.6f,5);}return r;}
int main(int c,char**a){F=atof(a[1]);M=atof(a[2]);int W=atoi(a[3]),H=W*2,S=atoi(a[4]);float yaw=atof(a[5])*3.14159265f/180;
  D=cl((.15f+M)*(1-1.7f*F),0,1);
  float cy=cosf(yaw),sy=sinf(yaw);unsigned char*o=calloc(W*H,4);
  // directions in view space -> body space
  #define R(q) v(cy*(q).x-sy*(q).z,(q).y,sy*(q).x+cy*(q).z)
  V key=nrm(v(-.55f,.75f,.75f)),fil=nrm(v(.8f,.15f,.6f)),rg=nrm(v(.9f,.25f,-.55f)),ro=nrm(v(-.95f,.1f,-.45f));
  V bk=R(key),bf=R(fil),bg=R(rg),bo=R(ro),vd=v(0,0,-1),bd=R(vd);
  float px=186.f/H;
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){float cr=0,cg=0,cb=0,al=0;
    for(int s=0;s<S*S;s++){float u=(x+(s%S+.5f)/S-W*.5f)*px,w=181.5f-(y+(s/S+.5f)/S)*px;V ro0=v(u,w,60);V o3=R(ro0);float t=0;int hit=0;
      for(int i=0;i<70&&t<125;i++){float d=map(add(o3,mul(bd,t)));if(d<.02f){hit=1;break;}t+=d*.85f;}
      if(!hit)continue; V p=add(o3,mul(bd,t)); map(p);int mm=mat;V n=normal(p);
      float ao=0,sc=1;for(int i=1;i<=5;i++){float h=.5f*i*i*.55f+.3f;ao+=(h-map(add(p,mul(n,h))))*sc;sc*=.62f;}ao=cl(1-.13f*ao,0,1);
      float kd=mx(dot(n,bk),0);if(kd>0)kd*=.25f+.75f*shadow(p,bk);float fd=mx(dot(n,bf),0);V vw=mul(bd,-1);float nv=mx(dot(n,vw),0),fr=powf(1-nv,2.5f);
      V hv=nrm(add(bk,vw));float sp=powf(mx(dot(n,hv),0),38);
      float gl=mx(dot(n,bg),0)*.9f+fr*mx(dot(n,bg)+.35f,0)*.7f,ol=mx(dot(n,bo),0)*.8f+fr*mx(dot(n,bo)+.35f,0)*.6f;
      float lr=.20f+1.02f*kd+.20f*fd,lg=lr+.01f,lb=lr+.03f; lr*=ao;lg*=ao;lb*=ao;
      float A[3][3]={{.80f,.82f,.81f},{1.f,.31f,.03f},{.20f,1.f,.06f}};float em=mm==1?.34f:mm==2?.2f:0;
      float r=A[mm][0]*(lr+em),gg=A[mm][1]*(lg+em),b=A[mm][2]*(lb+em);
      r+=.16f*gl*.35f+.55f*ol*.45f;gg+=.95f*gl*.35f+.26f*ol*.45f;b+=.12f*gl*.35f+.05f*ol*.45f; float q=sp*(mm==1?.08f:.2f)*ao;r+=q;gg+=q;b+=q;
      cr+=r;cg+=gg;cb+=b;al+=1;}
    if(al>0){unsigned char*z=o+(y*W+x)*4;float q[3]={cr/al,cg/al,cb/al};for(int i=0;i<3;i++){float e=q[i];e=e*(1+.12f*e)/(1+.22f*e);z[i]=(unsigned char)(255*powf(cl(e,0,1),1/2.2f)+.5f);}z[3]=(unsigned char)(255*al/(S*S)+.5f);}}
  fwrite(o,4,W*H,stdout);return 0;}

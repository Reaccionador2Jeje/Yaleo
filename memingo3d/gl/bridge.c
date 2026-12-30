// Linux ABI bridge. One JSON array of OpenGL calls per swap, no game state.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <stdint.h>
#include <signal.h>
#include <errno.h>

typedef struct json_object J;
extern J *json_tokener_parse(const char*), *json_object_array_get_idx(J*,size_t);
extern size_t json_object_array_length(J*);
extern int json_object_get_type(J*),json_object_put(J*);
extern const char *json_object_get_string(J*);
extern double json_object_get_double(J*);
extern int SDL_Init(unsigned), SDL_GL_SetAttribute(int,int),SDL_PollEvent(void*);
extern void *SDL_CreateWindow(const char*,int,int,int,int,unsigned),*SDL_GL_CreateContext(void*);
extern const char *SDL_GetError(void);
extern void SDL_GL_SwapWindow(void*),SDL_SetWindowTitle(void*,const char*),SDL_Quit(void);
extern const uint8_t *SDL_GetKeyboardState(int*);
extern void glEnable(unsigned),glDisable(unsigned),glBegin(unsigned),glEnd(void),
 glPushMatrix(void),glPopMatrix(void),glLoadIdentity(void),glMatrixMode(unsigned),
 glTranslatef(float,float,float),glRotatef(float,float,float,float),glScalef(float,float,float),
 glTexCoord2f(float,float),glVertex3f(float,float,float),glNormal3f(float,float,float),
 glColor4f(float,float,float,float),glClearColor(float,float,float,float),glClear(unsigned),
 glFrustum(double,double,double,double,double,double),glMultMatrixf(const float*),
 glLightfv(unsigned,unsigned,const float*),glNewList(unsigned,unsigned),glEndList(void),
 glCallList(unsigned),glBindTexture(unsigned,unsigned),glTexParameteri(unsigned,unsigned,int),
 glTexImage2D(unsigned,int,int,int,int,int,unsigned,unsigned,const void*),
 glBlendFunc(unsigned,unsigned),glPolygonMode(unsigned,unsigned),glDepthFunc(unsigned),
 glReadPixels(int,int,int,int,unsigned,unsigned,void*);
extern unsigned glGetError(void);
extern const char *glGetString(unsigned);

#define at(a,i) json_object_array_get_idx(a,i)
#define N(i) json_object_get_double(at(row,i))
#define op(x) (!strcmp(name,x))
static void *window;
static int execute(J *row){
 if(json_object_get_type(row)!=5 || !at(row,0))return 0;
 const char *name=json_object_get_string(at(row,0));
 if(op("enable"))glEnable(N(1));
 else if(op("disable"))glDisable(N(1));
 else if(op("depth"))glDepthFunc(N(1));
 else if(op("clear")){glClearColor(N(1),N(2),N(3),1);glClear(0x4100);}
 else if(op("matrix"))glMatrixMode(N(1));
 else if(op("identity"))glLoadIdentity();
 else if(op("frustum"))glFrustum(N(1),N(2),N(3),N(4),N(5),N(6));
 else if(op("multiply")){float m[16];for(int i=0;i<16;i++)m[i]=N(i+1);glMultMatrixf(m);}
 else if(op("push"))glPushMatrix();
 else if(op("pop"))glPopMatrix();
 else if(op("translate"))glTranslatef(N(1),N(2),N(3));
 else if(op("rotate"))glRotatef(N(1),N(2),N(3),N(4));
 else if(op("scale"))glScalef(N(1),N(2),N(3));
 else if(op("begin"))glBegin(N(1));
 else if(op("end"))glEnd();
 else if(op("normal"))glNormal3f(N(1),N(2),N(3));
 else if(op("vertex")){glTexCoord2f(N(4),N(5));glVertex3f(N(1),N(2),N(3));}
 else if(op("color"))glColor4f(N(1),N(2),N(3),N(4));
 else if(op("hex")){unsigned rgb=0;const char *p=json_object_get_string(at(row,1));if(!p||sscanf(p,"#%6x",&rgb)!=1)return 0;glColor4f((rgb>>16)/255.f,((rgb>>8)&255)/255.f,(rgb&255)/255.f,1);}
 else if(op("light")){float v[]={N(2),N(3),N(4),N(5)};glLightfv(0x4000,N(1),v);}
 else if(op("list"))glNewList(N(1),0x1300);
 else if(op("finish"))glEndList();
 else if(op("call"))glCallList(N(1));
 else if(op("polygon"))glPolygonMode(0x0408,N(1));
 else if(op("blend"))glBlendFunc(N(1),N(2));
 else if(op("bind"))glBindTexture(0xde1,N(1));
 else if(op("image")){
   int w=N(1),h=N(2);
   if(w<1||h<1||w>256||h>256||json_object_array_length(row)!=(size_t)(3+w*h))return 0;
   uint8_t data[65536];
   for(int i=0;i<w*h;i++)data[i]=N(i+3);
   if(w%4)return 0;
   glTexImage2D(0xde1,0,0x1909,w,h,0,0x1909,0x1401,data);
   glTexParameteri(0xde1,0x2801,0x2601);
   glTexParameteri(0xde1,0x2800,0x2601);
 }
 else if(op("title")&&at(row,1))SDL_SetWindowTitle(window,json_object_get_string(at(row,1)));
 else return 0;
 return 1;
}
static int frame(J *batch,FILE *out){
 if(json_object_get_type(batch)!=5)return 0;
 for(size_t i=0;i<json_object_array_length(batch);i++)if(!execute(at(batch,i)))return 0;
 if(getenv("YALEO_CAPTURE")){
   static unsigned char image[960*600*3];
   glReadPixels(0,0,960,600,0x1907,0x1401,image);
   FILE *f=fopen(getenv("YALEO_CAPTURE"),"wb");
   if(!f)return 0;
   fprintf(f,"P6\n960 600\n255\n");
   for(int i=599;i>=0;i--)fwrite(image+i*2880,1,2880,f);
   fclose(f);
 }
 unsigned error=glGetError();
 if(error){fprintf(stderr,"GL error %x\n",error);return 0;}
 if(json_object_array_length(batch)) SDL_GL_SwapWindow(window);
 uint64_t event[16];int quit=0;
 while(SDL_PollEvent(event)){unsigned type;memcpy(&type,event,4);if(type==0x100)quit=1;}
 int size;const uint8_t *keys=SDL_GetKeyboardState(&size);
 fprintf(out,"{\"quit\":%d,\"keys\":[",quit);
 for(int i=0;i<100;i++)fprintf(out,"%s%d",i?",":"",i<size?keys[i]:0);
 return fprintf(out,"]}\n")>0 && fflush(out)==0;
}
int main(void){
 if(SDL_Init(32))goto fail;
 SDL_GL_SetAttribute(17,2);SDL_GL_SetAttribute(18,1);SDL_GL_SetAttribute(6,16);
 window=SDL_CreateWindow("Yaleo",0x2fff0000,0x2fff0000,960,600,6);
 if(!window||!SDL_GL_CreateContext(window))goto fail;
 fprintf(stderr,"OpenGL %s | %s\n",glGetString(0x1f02),glGetString(0x1f01));
 // SDL probes GL_MAJOR_VERSION even on 2.1 contexts. Clear its startup error.
 while(glGetError()){}
 // Announce the context only after successful initialization.
 FILE *ready=fopen("ready","w");
 if(!ready)return 1;
 fclose(ready);
 char *line=NULL;size_t cap=0;int status=0;
 unsigned long step=0;
 while(1){
   while(access("pending",F_OK)!=0)usleep(1000);
   unlink("pending");
   FILE *in=fopen("input","r");
   if(!in) return 1;
   ssize_t len=getline(&line,&cap,in);
   fclose(in);
   if(len<0||!strcmp(line,"stop\n"))break;
   J *batch=json_tokener_parse(line);
   FILE *out=fopen("next","w");
   if(!out)return 1;
   fprintf(out,"%lu\n",++step);
   int ok=batch&&frame(batch,out);
   fclose(out);
   if(batch)json_object_put(batch);
   if(!ok||rename("next","events")){fprintf(stderr,"Invalid GL batch\n");status=1;break;}
 }
 free(line);SDL_Quit();return status;
fail:fprintf(stderr,"%s\n",SDL_GetError());return 1;
}

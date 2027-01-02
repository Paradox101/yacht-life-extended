/* yacht-wardrobe: lets yl_wardrobe.luau open the game's own clothes menu aboard the yacht. That menu is a service of the
   story script: made ready, and then opened with a place, a way to look and who it is for. It can only be spoken to when
   the story script has just been running, so the answer comes a moment later.
   Event "yacht_wardrobe" {"q":"ready"}, {"q":"prepare"}, {"q":"release"} or
   {"q":"open <y|x> <z> <heading> <character> <y|x> <z>"}: numbers in hex, the last two are where the camera stands, seen
   from the person. Answer "yacht_wardrobe_says" {"q":"<what>","r":"<cell>" or "no","s":<state>}, state: 0 not there,
   1 free, 2 in use.
   Only one plugin can look in on the story script. When Immersive Camping is there, its besitz.asi does; it knows the
   same questions, and they are passed on to it. When this plugin does, it also tells yacht-mirror.asi: event
   "yacht_story" asks for the story script's next turn, and "yacht_story_turn" comes during it.
   Adapted from besitz.cpp in Immersive Camping by Zlizz3R (MIT, see licenses/Immersive-Camping.txt).
   For game version 1.0.2.1 only.
   Build: cl /nologo /O2 /MT /LD /I..\slaapplek-src yacht-wardrobe.c /Fe:yacht-wardrobe.asi */
#define WIN32_LEAN_AND_MEAN
#define _CRT_SECURE_NO_WARNINGS
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "vise.h"
#define SV(s) ((vise_str_view_t){s,sizeof(s)-1})
#define U64(a) (*(uint64_t*)(a))
#define U32(a) (*(uint32_t*)(a))
#define STORY 0x5B5EEFFEu   /* the story script, and the part of it with the service */
#define LIBRARY 0x08D17348u
#define RUN 0x03DE1F10u     /* runs a function of a script: (machine, place, how many, cells, answer, ?) */
#define ENTER 0x00644B10u   /* around it, as the game does when it calls a script itself */
#define LEAVE 0x00644920u
#define KIND 0xEDF78u
#define KIND_HASH 0x3EDA3A7ABD0045D0ull
#define PREPARE 0x65CCB5u
#define OPEN 0x167C57u
#define RELEASE 0x167CD6u
typedef struct { uint32_t at,pad; uint64_t program; } place_t;
typedef uint64_t run_t(uint64_t,place_t*,uint32_t,uint64_t*,uint64_t*,uint32_t);
static const vise_host_api_v1 *host;
static uint64_t base;
static run_t *run;                    /* the game's own; NULL when besitz.asi has the place */
static vise_handle_t hook,sub,passed,turns;
static struct { char what[12]; uint64_t in[6]; int n; } job;
static volatile LONG asked;           /* 1: there is a job */
static volatile LONG wanted;          /* 1: yacht-mirror.asi waits for a turn */
static ULONGLONG waiting;             /* passed on, no answer yet: since when */

static int state(uint64_t service){
    if(!service)return 0;
    __try { return U64(service+0x68)||U64(service+0x130)?2:1; } __except(EXCEPTION_EXECUTE_HANDLER) { return 0; }
}
static void say(const char *what,int ok,uint64_t r,int s){
    char out[96];
    if(ok)sprintf(out,"{\"q\":\"%s\",\"r\":\"%llX\",\"s\":%d}",what,(unsigned long long)r,s);
    else sprintf(out,"{\"q\":\"%s\",\"r\":\"no\",\"s\":%d}",what,s);
    host->emit_event(host->ctx,SV("yacht_wardrobe_says"),(vise_str_view_t){out,strlen(out)},VISE_EVENT_EMIT_DEFERRED);
}
/* 0: this is not the story script, or it is in the middle of something. */
static int find(uint64_t vm,uint64_t *program,uint64_t *service){
    __try {
        uint64_t own=U64(vm+0x20),parts,statics;
        if(!own||U32(own+0x10)!=STORY||U32(vm+0x60))return 0;
        parts=U64(own+0x148);statics=U64(vm+0x18);
        for(uint32_t i=0,n=U32(own+0x144);i<n&&i<64;i++){
            uint64_t e=parts+24ull*i,kind,holder,s;
            if(U32(e+8)!=LIBRARY)continue;
            *program=U64(e);*service=0;
            kind=U64(*program+0x30)+KIND;
            if(U32(*program+0x10)!=LIBRARY||U64(kind+0x10)!=KIND_HASH)return 1;
            holder=U64(statics+U32(e+12)+0x5540);
            s=holder?U64(holder+0x88):0;
            if(s&&U64(s)==kind)*service=s;
            return 1;
        }
    } __except(EXCEPTION_EXECUTE_HANDLER) {}
    return 0;
}
static int script(uint64_t vm,uint64_t program,uint32_t at,uint32_t n,uint64_t *cells,uint64_t *answer){
    __try {
        place_t where={at,0,program};
        uint64_t scope[8]={0};
        uint8_t was=*(uint8_t*)(vm+0x10);
        ((void(*)(void*,uint32_t))(base+ENTER))(scope,2);
        *(uint8_t*)(vm+0x10)=1;
        run(vm,&where,n,cells,answer,1);
        *(uint8_t*)(vm+0x10)=was;
        ((void(*)(void*))(base+LEAVE))(scope);
        return 1;
    } __except(EXCEPTION_EXECUTE_HANDLER) { return 0; }
}
static void work(uint64_t vm){
    uint64_t program=0,service=0,answer=0;
    int ok=0;
    if(!find(vm,&program,&service))return; /* another script's turn */
    if(service){
        uint64_t c[9]={service,1};
        if(!strcmp(job.what,"ready")){answer=service;ok=1;}
        else if(!strcmp(job.what,"prepare"))ok=script(vm,program,PREPARE,2,c,&answer);
        else if(!strcmp(job.what,"release"))ok=script(vm,program,RELEASE,1,c,&answer);
        else if(!strcmp(job.what,"open")&&job.n==6){
            c[1]=2;
            memcpy(c+2,job.in,sizeof job.in);
            ok=script(vm,program,OPEN,9,c,&answer);
        }
    }
    say(job.what,ok,answer,state(service));
    InterlockedExchange(&asked,0);
}
static uint64_t on_run(uint64_t vm,place_t *where,uint32_t n,uint64_t *cells,uint64_t *answer,uint32_t m){
    static __declspec(thread) int inside;
    uint64_t r=run(vm,where,n,cells,answer,m);
    if((asked||wanted)&&!inside){
        uint64_t program,service;
        inside=1;
        if(asked)work(vm);
        if(wanted&&find(vm,&program,&service)&&InterlockedExchange(&wanted,0))
            host->emit_event(host->ctx,SV("yacht_story_turn"),SV("{}"),VISE_EVENT_EMIT_NONE);
        inside=0;
    }
    return r;
}
/* The text after "key":" up to the next quote. */
static int text(vise_str_view_t p,const char *key,char *out,size_t max){
    char in[256],*q,*e;
    if(!p.data||p.len>=sizeof in)return 0;
    memcpy(in,p.data,p.len);in[p.len]=0;
    if((q=strstr(in,key))==NULL)return 0;
    q+=strlen(key);
    if((e=strchr(q,'"'))==NULL||(size_t)(e-q)>=max)return 0;
    memcpy(out,q,e-q);out[e-q]=0;
    return 1;
}
static void VISE_CALL ask(void *u,vise_str_view_t name,vise_str_view_t payload){
    char q[200],*next=NULL,*w;
    (void)u;(void)name;
    if(!text(payload,"\"q\":\"",q,sizeof q))return;
    if(!run){
        waiting=GetTickCount64();
        host->emit_event(host->ctx,SV("camp_life:wardrobe"),payload,VISE_EVENT_EMIT_NONE);
        return;
    }
    if(asked||(w=strtok_s(q," ",&next))==NULL||strlen(w)>=sizeof job.what)return;
    memset(&job,0,sizeof job);
    strcpy(job.what,w);
    while(job.n<6&&(w=strtok_s(NULL," ",&next))!=NULL)job.in[job.n++]=strtoull(w,NULL,16);
    InterlockedExchange(&asked,1);
}
static void VISE_CALL want(void *u,vise_str_view_t name,vise_str_view_t payload){(void)u;(void)name;(void)payload;InterlockedExchange(&wanted,1);}
/* What besitz.asi answered. It says nothing of the state, but "ready" gives the service itself. */
static void VISE_CALL heard(void *u,vise_str_view_t name,vise_str_view_t payload){
    char q[16],r[24];
    uint64_t v;
    (void)u;(void)name;
    if(!waiting||GetTickCount64()-waiting>3000||!text(payload,"\"q\":\"",q,sizeof q)||!text(payload,"\"r\":\"",r,sizeof r))return;
    waiting=0;
    if(!strcmp(r,"no")){say(q,0,0,0);return;}
    v=strtoull(r,NULL,16);
    say(q,1,v,strcmp(q,"ready")?0:state(v));
}
VISE_PLUGIN_ENTRY(const vise_host_api_v1 *api,vise_plugin_info_v1 *info){
    vise_target_image_info_v1 im={sizeof im};
    vise_hook_desc_v1 h={sizeof h};
    vise_status_t st;
    if(!info||!vise_host_compatible(api))return VISE_ERR_ABI_MISMATCH;
    *info=(vise_plugin_info_v1){sizeof(*info),VISE_ABI_MAJOR,VISE_ABI_MINOR,SV("yacht-wardrobe"),SV("1.1.0"),SV("Paradox101")};
    if((st=api->target_image(api->ctx,&im))!=VISE_OK)return st;
    if(im.build.len!=7||memcmp(im.build.data,"1.0.2.1",7))return VISE_ERR_NOT_SUPPORTED;
    host=api;base=im.base_address;
    h.target_rva=RUN;h.detour=(void*)on_run;h.original=(void**)&run;
    if((st=api->register_hook(api->ctx,&h,&hook))!=VISE_OK){
        run=NULL;hook.id=0;
        if(st!=VISE_ERR_ALREADY_REGISTERED)return st;
        if((st=api->subscribe_event(api->ctx,SV("camp_life:wardrobe_says"),heard,NULL,&passed))!=VISE_OK)return st;
    } else if(api->subscribe_event(api->ctx,SV("yacht_story"),want,NULL,&turns)!=VISE_OK)turns.id=0;
    return api->subscribe_event(api->ctx,SV("yacht_wardrobe"),ask,NULL,&sub);
}
VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *api){
    if(vise_handle_valid(sub))api->unsubscribe_event(api->ctx,sub);
    if(vise_handle_valid(passed))api->unsubscribe_event(api->ctx,passed);
    if(vise_handle_valid(turns))api->unsubscribe_event(api->ctx,turns);
    if(vise_handle_valid(hook))api->unregister_hook(api->ctx,hook);
    sub.id=passed.id=turns.id=hook.id=0;
}

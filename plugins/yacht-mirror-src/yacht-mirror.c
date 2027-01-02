/* yacht-mirror: lets a script open the game's own barber menu (hair, beard, make-up) where you stand. That menu is a
   service of the story script, and a function of a script can only be called while that script is there.
   Event "yacht_mirror" {"q":"..."}, answer "yacht_mirror_says" {"q":"<what>","r":"<answer>","s":"<hex>"}:
     look                                is it there? r ok or why not, s how many controllers
     open <person> <character> <y|x> <z|x>   the person as 32 hex digits, the rest numbers in hex
     flags                               s the state of the session: 4 loading, 8 ready, 10 shown, 20 leaving; r none when it is over
     show / end                          the step that shows it / the end of it
     free                                the person may be moved again; s 1 when the game wanted to and was stopped
   How it is done comes from Kerosene by ACDevkit and contributors (MIT): here_script.cpp, here_shop.cpp, sync_hook.cpp.
   For game version 1.0.2.1 only.
   Build: cl /nologo /O2 /MT /LD /I..\slaapplek-src yacht-mirror.c /Fe:yacht-mirror.asi */
#define WIN32_LEAN_AND_MEAN
#define _CRT_SECURE_NO_WARNINGS
#include <windows.h>
#include <intrin.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "vise.h"
#define SV(s) ((vise_str_view_t){s,sizeof(s)-1})
#define LIBRARY 0x08D17348u
#define RUN 0x3DE1F10u      /* runs a function of a script */
#define ENTER 0x644B10u     /* around it, as the game does when it calls a script itself */
#define LEAVE 0x644920u
#define RESOLVE 0x350170u   /* the game's own entity behind a handle */
#define PLACE 0x5557E0u     /* puts an entity where it was told to go */
#define OLD_HEAP 0xABCE1E8u
#define YOUNG_HEAP 0xABCE178u
#define KIND 0x2B93u
#define KIND_HASH 0x621F871517D46182ull
#define MIRROR 0x65B6u      /* what the mirror of a safe house belongs to */
#define MIRROR_HASH 0xE3584E8272D80787ull
#define TYPE_BITS 0x00FFFFFFFFFFFFFFull
typedef struct { uint32_t at,pad; uint64_t program; } place_t;
typedef struct { uint64_t thread,shared; } story_t;
static const vise_host_api_v1 *host;
static uint64_t base;
static vise_handle_t hook,sub,other,own;
static uint64_t (*place)(uint64_t,uint64_t,uint64_t,uint64_t);
static volatile uint64_t person;      /* who stays where they are */
static volatile LONG stopped;
static uint64_t ctl;                  /* the barber's controller */
static int broken;                    /* a call did not come back as it should: no more of them */
static char later[200];               /* a question that waits for the story script's turn */
static ULONGLONG since;
static uint64_t block[32768];

static int copy(uint64_t at,void *to,size_t n){
    SIZE_T got=0;
    return at>0xFFFF&&ReadProcessMemory(GetCurrentProcess(),(void*)at,to,n,&got)&&got==n;
}
static uint64_t u64(uint64_t at){uint64_t v=0;return copy(at,&v,8)?v:0;}
static uint32_t u32(uint64_t at){uint32_t v=0;return copy(at,&v,4)?v:0;}
static void note(const char *s){host->log(host->ctx,VISE_LOG_INFO,(vise_str_view_t){s,strlen(s)});}
static void say(const char *q,const char *r,uint64_t s){
    char out[160];
    sprintf(out,"{\"q\":\"%s\",\"r\":\"%s\",\"s\":\"%llX\"}",q,r,(unsigned long long)s);
    host->emit_event(host->ctx,SV("yacht_mirror_says"),(vise_str_view_t){out,strlen(out)},VISE_EVENT_EMIT_DEFERRED);
}
static uint64_t part(uint64_t root,uint32_t name){
    uint64_t table;uint32_t n;
    if(u32(root+0x10)==name)return root;
    table=u64(root+0x148);n=u32(root+0x144);
    if(!table||n>512)return 0;
    for(uint32_t i=0;i<n;i++){
        uint64_t e=table+24ull*i,p;
        if(u32(e+8)!=name)continue;
        p=u64(e);
        if(u32(p+0x10)==name)return p;
    }
    return 0;
}
/* The story script, when it is the one this thread has at hand. */
static story_t story(void){
    story_t none={0,0};
    uint64_t slots=__readgsqword(0x58);
    for(int i=0;slots&&i<128;i++){
        uint64_t b=u64(slots+8ull*i),thread,root,shared;
        if(!b||!(thread=u64(b+0x1478))||!(root=u64(thread+0x20)))continue;
        shared=part(root,LIBRARY);
        if(!shared||u32(shared+0x24)!=0x07AF8090u||u32(shared+0xF8)!=0x009D2547u)continue;
        if(part(root,0x17CA1D94u)&&part(root,0x0E8E47D1u))return (story_t){thread,shared};
    }
    return none;
}
static uint64_t type(uint64_t program,uint32_t index,uint64_t hash){
    uint64_t t=u64(program+0x30);
    if(!t||u32(program+0x28)<=index)return 0;
    t+=0x88ull*index;
    return u64(t+0x10)==hash&&u32(t+0x1C)==index&&u64(t+0x50)==program?t:0;
}
static uint64_t whole(uint64_t at){
    MEMORY_BASIC_INFORMATION m;
    return at&&VirtualQuery((void*)at,&m,sizeof m)?(uint64_t)m.AllocationBase:0;
}
/* The object of this type in the memory of the scripts, and how many there are. */
static uint64_t find(uint64_t want,int *count){
    uint64_t heaps[2]={whole(u64(base+OLD_HEAP)),whole(u64(base+YOUNG_HEAP))},found=0;
    size_t budget=64u<<20;
    *count=0;
    if(!want)return 0;
    if(heaps[1]==heaps[0])heaps[1]=0;
    for(int h=0;h<2;h++){
        uint64_t at=heaps[h];
        MEMORY_BASIC_INFORMATION m;
        while(at&&budget&&VirtualQuery((void*)at,&m,sizeof m)&&(uint64_t)m.AllocationBase==heaps[h]){
            uint64_t end=(uint64_t)m.BaseAddress+m.RegionSize;
            if(end<=at)break;
            if(m.State==MEM_COMMIT&&m.Protect==PAGE_READWRITE)while(at<end&&budget){
                size_t n=(size_t)min(end-at,sizeof block);
                SIZE_T got=0;
                n=min(n,budget);
                if(ReadProcessMemory(GetCurrentProcess(),(void*)at,block,n,&got))
                    for(size_t i=0;i<got/8;i++)if((block[i]&TYPE_BITS)==want){++*count;found=at+8*i;}
                at+=n;budget-=n;
            }
            at=end;
        }
    }
    return found;
}
static int call(story_t s,uint32_t at,uint32_t n,uint64_t *cells,uint32_t returns,uint64_t *answer){
    place_t where={at,0,s.shared};
    uint64_t scope[8]={0},none[4]={0};
    volatile uint8_t *state=(volatile uint8_t*)(s.thread+0x10);
    uint8_t was;
    int good;
    if(broken)return 0;
    __try {
        was=*state;
        ((void(*)(void*,uint32_t))(base+ENTER))(scope,2);
        *state=1;
        ((void(*)(uint64_t,place_t*,uint32_t,uint64_t*,uint64_t*,uint32_t))(base+RUN))(s.thread,&where,n,cells,answer?answer:none,returns);
        good=*state==2;
        *state=was;
        ((void(*)(void*))(base+LEAVE))(scope);
    } __except(EXCEPTION_EXECUTE_HANDLER) { good=0; }
    if(!good){char t[96];broken=1;sprintf(t,"[yacht-mirror] the script did not come back from %X: no more calls",at);note(t);}
    return good;
}
static uint64_t session(void){return ctl?u64(ctl+0x108):0;}
/* Afterwards the game sets you down at the chair of a barber's. Not this time. */
static uint64_t on_place(uint64_t c,uint64_t a,uint64_t b,uint64_t d){
    uint64_t e=person;
    if(e&&c&&(*(uint64_t*)(c+8)&~0xFull)==e){
        const float *to=(const float*)(c+0x70),*is=(const float*)(e+0x70);
        float x=to[0]-is[0],y=to[1]-is[1];
        if(*(uint32_t*)(c+0x7C)!=*(uint32_t*)(e+0x7C)||x*x+y*y>25){InterlockedExchange(&stopped,1);return 0;}
    }
    return place(c,a,b,d);
}
static uint64_t entity(const uint8_t *id){
    static const uint8_t first[16]={0x56,0x48,0x83,0xEC,0x20,0xE8,0x56,0x71,0x0E,0x00,0x48,0x85,0xC0,0x74,0x1E,0x48};
    uint8_t is[16];
    if(!copy(base+RESOLVE,is,16)||memcmp(is,first,16))return 0;
    __try { return ((uint64_t(*)(const void*))(base+RESOLVE))(id); } __except(EXCEPTION_EXECUTE_HANDLER) { return 0; }
}
static void open(story_t s,char *args){
    uint8_t id[16];
    char *next=NULL,*w=strtok_s(args," ",&next);
    uint64_t v[3],kind=8,spot,c[14];
    int n;
    float side=0.8575f;
    uint32_t bits;
    if(!w||strlen(w)!=32){say("open","bad question",0);return;}
    for(int i=0;i<16;i++){char t[3]={w[2*i],w[2*i+1],0};id[i]=(uint8_t)strtoul(t,NULL,16);}
    for(int i=0;i<3;i++){if((w=strtok_s(NULL," ",&next))==NULL){say("open","bad question",0);return;}v[i]=strtoull(w,NULL,16);}
    ctl=find(type(s.shared,KIND,KIND_HASH),&n);
    if(n!=1){ctl=0;say("open","no controller",n);return;}
    if(session()&&u32(session()+0x80)){say("open","already open",u32(session()+0x80));return;}
    spot=find(type(s.shared,MIRROR,MIRROR_HASH),&n);
    spot=n==1?u32(spot+0x6E8):0x3F5B84Fu;
    __try { *(uint64_t*)(ctl+0x170)=0;*(uint64_t*)(ctl+0x178)=kind; } __except(EXCEPTION_EXECUTE_HANDLER) { say("open","no memory",0);return; }
    memcpy(&bits,&side,4);
    c[0]=ctl;
    if(!call(s,0x8C1E2A,1,c,0,NULL)){say("open","record",0);return;}
    c[1]=spot;c[2]=c[3]=0;
    if(!call(s,0x697C01,4,c,1,NULL)){say("open","prepare",0);return;}
    c[1]=0;c[2]=kind;c[3]=0xC016C8B4u;c[4]=0;c[5]=v[1];c[6]=v[2];c[7]=c[8]=0;c[9]=v[0];
    c[10]=(uint64_t)bits<<32|0xB10;c[11]=0x7D6326AA6D4C87F4ull;c[12]=0;c[13]=u64(ctl+0xE8);
    if(!call(s,0x8C1CD9,14,c,1,NULL)){say("open","start",0);return;}
    stopped=0;
    person=place?entity(id):0;
    say("open",person?"ok":"ok, not held",n);
}
/* 0: the story script is not at hand. */
static int answer(const char *question){
    char q[208],*rest;
    story_t s;
    strcpy(q,question);
    if((rest=strchr(q,' '))!=NULL)*rest++=0;
    if(!strcmp(q,"flags")){
        uint64_t a=session();
        say(q,a?"ok":"none",a?u32(a+0x80):0);
        return 1;
    }
    if(!strcmp(q,"free")){person=0;say(q,"ok",InterlockedExchange(&stopped,0));return 1;}
    s=story();
    if(!s.shared)return 0;
    if(!strcmp(q,"look")){
        int n;
        ctl=find(type(s.shared,KIND,KIND_HASH),&n);
        if(n!=1)ctl=0;
        say(q,broken?"broken":n==1?"ok":"no controller",n);
    } else if(!strcmp(q,"open")&&rest)open(s,rest);
    else if(!strcmp(q,"show")||!strcmp(q,"end")){
        uint64_t c[1]={session()};
        say(q,c[0]&&call(s,q[0]=='s'?0x17C225:0x89FC5C,1,c,1,NULL)?"ok":"no",0);
    }
    return 1;
}
static void VISE_CALL ask(void *u,vise_str_view_t name,vise_str_view_t payload){
    char in[256],*q,*e;
    (void)u;(void)name;
    if(!payload.data||payload.len>=sizeof in)return;
    memcpy(in,payload.data,payload.len);in[payload.len]=0;
    if((q=strstr(in,"\"q\":\""))==NULL||(e=strchr(q+=5,'"'))==NULL||e-q>=(ptrdiff_t)sizeof later)return;
    *e=0;
    if(answer(q))return;
    /* Answered in the story script's own turn, when it is at hand: by Immersive Camping when that is there, else by
       yacht-wardrobe.asi. Only one of the two can look in on that script. */
    strcpy(later,q);since=GetTickCount64();
    host->emit_event(host->ctx,SV("camp_life:wardrobe"),SV("{\"q\":\"ready\"}"),VISE_EVENT_EMIT_NONE);
    host->emit_event(host->ctx,SV("yacht_story"),SV("{}"),VISE_EVENT_EMIT_NONE);
}
static void VISE_CALL turn(void *u,vise_str_view_t name,vise_str_view_t payload){
    char q[208];
    (void)u;(void)name;(void)payload;
    if(!later[0])return;
    strcpy(q,later);later[0]=0;
    if(GetTickCount64()-since>3000||answer(q))return;
    *strchr(strcat(q," "),' ')=0;
    say(q,"no story",0);
}
VISE_PLUGIN_ENTRY(const vise_host_api_v1 *api,vise_plugin_info_v1 *info){
    static const uint8_t first[16]={0x41,0x56,0x56,0x57,0x55,0x53,0x48,0x81,0xEC,0x40,0x02,0x00,0x00,0xC5,0x78,0x29};
    vise_target_image_info_v1 im={sizeof im};
    vise_hook_desc_v1 h={sizeof h};
    vise_status_t st;
    if(!info||!vise_host_compatible(api))return VISE_ERR_ABI_MISMATCH;
    *info=(vise_plugin_info_v1){sizeof(*info),VISE_ABI_MAJOR,VISE_ABI_MINOR,SV("yacht-mirror"),SV("0.2.0"),SV("Paradox101")};
    if((st=api->target_image(api->ctx,&im))!=VISE_OK)return st;
    if(im.build.len!=7||memcmp(im.build.data,"1.0.2.1",7))return VISE_ERR_NOT_SUPPORTED;
    host=api;base=im.base_address;
    h.target_rva=PLACE;h.detour=(void*)on_place;h.original=(void**)&place;h.expected=first;h.expected_len=sizeof first;
    if(api->register_hook(api->ctx,&h,&hook)!=VISE_OK){place=NULL;hook.id=0;note("[yacht-mirror] nothing holds you in place: you are put back instead");}
    if((st=api->subscribe_event(api->ctx,SV("camp_life:wardrobe_says"),turn,NULL,&other))!=VISE_OK)other.id=0;
    if(api->subscribe_event(api->ctx,SV("yacht_story_turn"),turn,NULL,&own)!=VISE_OK)own.id=0;
    return api->subscribe_event(api->ctx,SV("yacht_mirror"),ask,NULL,&sub);
}
VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *api){
    person=0;
    if(vise_handle_valid(sub))api->unsubscribe_event(api->ctx,sub);
    if(vise_handle_valid(other))api->unsubscribe_event(api->ctx,other);
    if(vise_handle_valid(own))api->unsubscribe_event(api->ctx,own);
    if(vise_handle_valid(hook))api->unregister_hook(api->ctx,hook);
    sub.id=other.id=own.id=hook.id=0;
}

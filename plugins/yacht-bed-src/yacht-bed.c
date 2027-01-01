/* yacht-bed: lets yl_bed.luau play the game's own bed scene aboard the yacht. The game has a command that makes a
   scene, but what is done with it afterwards are methods of an object, and those a script cannot call.
   Event "yacht_bed" {"q":"<what> <cells in hex>"} is answered at once by "yacht_bed_says" {"r":"<cell> <cell>"}, or
   {"r":"no"}. Only what is in the list below can be called. One scene at a time. No hooks, and nothing happens unasked.
   Adapted from besitz.cpp in Immersive Camping by Zlizz3R (MIT, see licenses/Immersive-Camping.txt).
   For game version 1.0.2.1 only.
   Build: cl /nologo /O2 /MT /LD /I..\slaapplek-src yacht-bed.c /Fe:yacht-bed.asi */
#define WIN32_LEAN_AND_MEAN
#define _CRT_SECURE_NO_WARNINGS
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "vise.h"
#define SV(s) ((vise_str_view_t){s,sizeof(s)-1})
typedef struct { uint64_t *args,*result; int32_t argc,resc; } ctx_t;
typedef struct { const char *what; uint64_t at; int cells; uint64_t fixed[3]; int nfixed; } way_t;
#define MAKE 0x04BF3120u /* ANIMSCENE::CREATE_ANIM_SCENE */
static const way_t ways[]={
    {"load",0x019AB850,0,{0},0},{"loaded",0x04BFD760,0,{0},1},{"place",0x04BFF370,4,{2},1}, /* y|x, z, ry|rx, rz */
    {"role",0x04BFFC30,3,{0},1},{"start",0x04BFE460,0,{0},0},{"running",0x04BFE6D0,0,{0},1},{"flag",0x04C00420,2,{0},1},
    {"number",0x04C00BA0,2,{0},1},{"signal",0x05BB5700,2,{0},1},{"stop",0x04BFE0E0,0,{1,1,1},3},
};
static const vise_host_api_v1 *host;
static vise_handle_t sub;
static uint64_t base,scene[4]; /* what the game's own object holds: its kind, its functions, the scene's number */
static int call(uint64_t at,ctx_t *c){
    __try { ((void(*)(ctx_t*))(base+at))(c); return 1; } __except(EXCEPTION_EXECUTE_HANDLER) { return 0; }
}
/* The game clears away an object no script holds, and the scene with it. So its number is kept here and taken off it. */
static int hold(uint64_t object){
    __try {
        uint64_t *o=(uint64_t*)object;
        if(!o||!o[2])return 0;
        scene[0]=o[0];scene[1]=o[1];scene[2]=o[2];o[2]=0;
        return 1;
    } __except(EXCEPTION_EXECUTE_HANDLER) { return 0; }
}
static void VISE_CALL ask(void *u,vise_str_view_t name,vise_str_view_t payload){
    (void)u;(void)name;
    char in[256],out[96]="{\"r\":\"no\"}",*q,*e,*next=NULL,*what,*w;
    uint64_t cells[12]={(uint64_t)scene},res[4]={0};
    int n=1,ok=0;
    if(payload.data&&payload.len<sizeof in){
        memcpy(in,payload.data,payload.len);in[payload.len]=0;
        if((q=strstr(in,"\"q\":\""))!=NULL){
            q+=5;
            if((e=strchr(q,'"'))!=NULL)*e=0;
            what=strtok_s(q," ",&next);
            while(what&&n<8&&(w=strtok_s(NULL," ",&next))!=NULL)cells[n++]=strtoull(w,NULL,16);
            if(what&&!strcmp(what,"make")){
                uint64_t a[5]={cells[1]};ctx_t c={a,res,5,1};
                ok=n==2&&call(MAKE,&c)&&hold(res[0]);
            }else if(what&&scene[2])for(size_t i=0;i<sizeof ways/sizeof *ways;i++){
                const way_t *k=ways+i;
                if(strcmp(what,k->what)||n!=k->cells+1)continue;
                for(int j=0;j<k->nfixed;j++)cells[n++]=k->fixed[j];
                ctx_t c={cells,res,n,2};
                ok=call(k->at,&c);
                break;
            }
        }
    }
    if(ok)sprintf(out,"{\"r\":\"%llX %llX\"}",(unsigned long long)res[0],(unsigned long long)res[1]);
    host->emit_event(host->ctx,SV("yacht_bed_says"),(vise_str_view_t){out,strlen(out)},VISE_EVENT_EMIT_NONE);
}
VISE_PLUGIN_ENTRY(const vise_host_api_v1 *api,vise_plugin_info_v1 *info){
    vise_target_image_info_v1 im={sizeof im};
    vise_status_t st;
    if(!info||!vise_host_compatible(api))return VISE_ERR_ABI_MISMATCH;
    *info=(vise_plugin_info_v1){sizeof(*info),VISE_ABI_MAJOR,VISE_ABI_MINOR,SV("yacht-bed"),SV("1.0.0"),SV("Paradox101")};
    if((st=api->target_image(api->ctx,&im))!=VISE_OK)return st;
    if(im.build.len!=7||memcmp(im.build.data,"1.0.2.1",7))return VISE_ERR_NOT_SUPPORTED;
    host=api;base=im.base_address;
    return api->subscribe_event(api->ctx,SV("yacht_bed"),ask,NULL,&sub);
}
VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *api){if(vise_handle_valid(sub))api->unsubscribe_event(api->ctx,sub);sub.id=0;}

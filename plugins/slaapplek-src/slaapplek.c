/* slaapplek: geeft het startscherm door welke Homestead-huizen van jou zijn.
   Leest alleen <spel>\data\homestead-owned.tsv en <spel>\mods\Homestead\listings.tsv, schrijft niets, geen hooks.
   Vraag: event "slaapplek_vraag". Antwoord: "slaapplek_huizen" {"huizen":["4c4e5260",...]}, met daarvoor
   "slaapplek_lijst" {"lijst":[{"id":"4c4e5260","x":1.0,"y":2.0,"z":3.0,"naam":"..."},...]}: alle huizen die Homestead kent.
   Bouwen: cl /nologo /O2 /MT /LD slaapplek.c /Fe:slaapplek.asi */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "vise.h"
#define SV(s) ((vise_str_view_t){s,sizeof(s)-1})
static const vise_host_api_v1 *host;
static vise_handle_t sub;
static wchar_t file[1024],lijst[1024];
static char b[65536],m[32768];
static DWORD lees(const wchar_t *naam){
    DWORD n=0;
    HANDLE h=CreateFileW(naam,GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,NULL,OPEN_EXISTING,0,NULL);
    if(h!=INVALID_HANDLE_VALUE){if(!ReadFile(h,b,sizeof b-1,&n,NULL))n=0;CloseHandle(h);}
    b[n]=0;
    return n;
}
/* listings.tsv: id, soort, hash, x, y, z, prijs, naam. Een regel die er anders uitziet telt niet mee. */
static size_t huizen(void){
    size_t len=(size_t)sprintf(m,"{\"lijst\":[");int count=0;
    if(lees(lijst)&&!strncmp(b,"# homestead listings 1",22))for(char *s=strchr(b,'\n');s&&*++s&&count<128;s=strchr(s,'\n')){
        char *v[8],*e=s+strcspn(s,"\r\n"),*p=s,*q;int k=0;double x[3];
        if(strspn(s,"0123456789abcdef")!=8||s[8]!='\t')continue;
        while(k<8){v[k++]=p;p=memchr(p,'\t',(size_t)(e-p));if(!p)break;p++;}
        if(k!=8||e==v[7]||e-v[7]>64)continue;
        for(k=0;k<3;k++){x[k]=strtod(v[3+k],&q);if(q==v[3+k]||*q!='\t'||!(x[k]>-20000&&x[k]<20000))break;}
        if(k<3)continue;
        for(q=v[7];q<e&&(unsigned char)*q>=32&&*q!='"'&&*q!='\\';q++);
        if(q<e)continue;
        len+=(size_t)sprintf(m+len,"%s{\"id\":\"%.8s\",\"x\":%.2f,\"y\":%.2f,\"z\":%.2f,\"naam\":\"%.*s\"}",count++?",":"",s,x[0],x[1],x[2],(int)(e-v[7]),v[7]);
    }
    len+=(size_t)sprintf(m+len,"]}");
    return count?len:0;
}
static void VISE_CALL ask(void *u,vise_str_view_t name,vise_str_view_t payload){
    (void)u;(void)name;(void)payload;
    int count=0;size_t len=huizen();
    if(len)host->emit_event(host->ctx,SV("slaapplek_lijst"),(vise_str_view_t){m,len},VISE_EVENT_EMIT_DEFERRED);
    lees(file);
    len=(size_t)sprintf(m,"{\"huizen\":[");
    if(!strncmp(b,"# homestead owned 1",19))for(char *s=strchr(b,'\n');s&&*++s&&count<64;s=strchr(s,'\n')){
        char *k=strchr(s,'\t'),*e=strchr(s,'\n');
        if(*s=='#'||!k||(e&&k>e)||strspn(k+1,"0123456789abcdef")!=8||k[9]!='\t')continue;
        len+=(size_t)sprintf(m+len,"%s\"%.8s\"",count++?",":"",k+1);
    }
    len+=(size_t)sprintf(m+len,"]}");
    host->emit_event(host->ctx,SV("slaapplek_huizen"),(vise_str_view_t){m,len},VISE_EVENT_EMIT_DEFERRED);
}
VISE_PLUGIN_ENTRY(const vise_host_api_v1 *api,vise_plugin_info_v1 *info){
    if(!info||!vise_host_compatible(api))return VISE_ERR_ABI_MISMATCH;
    *info=(vise_plugin_info_v1){sizeof(*info),VISE_ABI_MAJOR,VISE_ABI_MINOR,SV("slaapplek"),SV("1.1.0"),SV("lokaal")};
    host=api;
    HMODULE me=NULL;
    if(!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS|GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,(LPCWSTR)(void*)&ask,&me))return VISE_ERR_UNAVAILABLE;
    DWORD n=GetModuleFileNameW(me,file,900);
    if(!n||n>=900)return VISE_ERR_UNAVAILABLE;
    for(int i=0;i<3;i++){wchar_t *p=wcsrchr(file,L'\\');if(!p)return VISE_ERR_UNAVAILABLE;*p=0;} /* bestand, plugins, native */
    wcscpy(lijst,file);
    wcscat(lijst,L"\\mods\\Homestead\\listings.tsv");
    wcscat(file,L"\\data\\homestead-owned.tsv");
    return host->subscribe_event(host->ctx,SV("slaapplek_vraag"),ask,NULL,&sub);
}
VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *api){if(vise_handle_valid(sub))api->unsubscribe_event(api->ctx,sub);sub.id=0;}

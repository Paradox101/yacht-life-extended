@call "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul
@cd /d "%~dp0"
@cl /nologo /O2 /W3 /MT /LD /I..\slaapplek-src yacht-mirror.c /Fe:yacht-mirror.asi

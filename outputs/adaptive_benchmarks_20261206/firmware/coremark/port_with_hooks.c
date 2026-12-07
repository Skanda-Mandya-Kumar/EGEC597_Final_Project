extern void security_quiet(unsigned,unsigned);
extern void security_storm(unsigned,unsigned);
#include <stddef.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include "coremark.h"
#include "platform.h"
volatile ee_s32 seed1_volatile=0,seed2_volatile=0,seed3_volatile=0x66;
volatile ee_s32 seed4_volatile=ITERATIONS,seed5_volatile=0;
ee_u32 default_num_contexts=1;
static CORE_TICKS begin,end;
static unsigned list_crc,matrix_crc,state_crc;
void start_time(void){marker(1);begin=cycles();security_quiet(1,1024);security_storm(2,64);security_quiet(3,768);}
void stop_time(void){security_storm(4,96);security_quiet(5,1536);end=cycles();marker(2);}
CORE_TICKS get_time(void){return end-begin;}
secs_ret time_in_secs(CORE_TICKS ticks){return ticks/100000000u;}
void portable_init(core_portable *p,int *argc,char *argv[]){p->portable_id=1;}
void portable_fini(core_portable *p){p->portable_id=0;}
int ee_printf(const char *fmt,...){
 va_list ap,copy;va_start(ap,fmt);va_copy(copy,ap);
 if(strstr(fmt,"crclist")){(void)va_arg(copy,int);list_crc=va_arg(copy,int);}
 if(strstr(fmt,"crcmatrix")){(void)va_arg(copy,int);matrix_crc=va_arg(copy,int);}
 if(strstr(fmt,"crcstate")){(void)va_arg(copy,int);state_crc=va_arg(copy,int);}
 va_end(copy);char buf[256];int n=vsnprintf(buf,sizeof(buf),fmt,ap);va_end(ap);
 for(int i=0;i<n && i<255;i++)*(volatile unsigned*)0x10000004=(unsigned char)buf[i];return n;
}
extern int coremark_main(void);
int main(void){coremark_main();return list_crc==0xe714 && matrix_crc==0x1fd7 && state_crc==0x8e3a ? 0:1;}

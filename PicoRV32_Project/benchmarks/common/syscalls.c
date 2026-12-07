#include <stddef.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <errno.h>
extern char __heap_start[],__stack_top[];
static char *heap;
void *_sbrk(ptrdiff_t n) { if(!heap) heap=__heap_start; char *old=heap; if(heap+n>=__stack_top-32768){errno=ENOMEM;return (void*)-1;} heap+=n;return old; }
int _write(int fd,const void *p,size_t n) { const unsigned char *s=p;for(size_t i=0;i<n;i++)*(volatile unsigned*)0x10000004=s[i];return n; }
int _read(int fd,void *p,size_t n){return 0;}
int _close(int fd){return -1;}
int _fstat(int fd,struct stat *s){s->st_mode=S_IFCHR;return 0;}
int _isatty(int fd){return 1;}
off_t _lseek(int fd,off_t n,int w){return 0;}
int _getpid(void){return 1;}
int _kill(int p,int s){errno=EINVAL;return -1;}
void _exit(int status){*(volatile unsigned*)0x10000000=(unsigned)status;for(;;);}

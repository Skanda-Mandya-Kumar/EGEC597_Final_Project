extern void security_quiet(unsigned,unsigned);
extern void security_storm(unsigned,unsigned);
#include "support.h"
#include "platform.h"
void initialise_board(void){}
void start_trigger(void){marker(1);security_quiet(1,1024);security_storm(2,64);security_quiet(3,768);}
void stop_trigger(void){security_storm(4,96);security_quiet(5,1536);marker(2);}
int main(void){initialise_board();initialise_benchmark();start_trigger();int value=benchmark();stop_trigger();return verify_benchmark(value)==1 ? 0:1;}

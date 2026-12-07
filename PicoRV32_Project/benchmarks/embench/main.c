#include "support.h"
#include "platform.h"
void initialise_board(void){}
void start_trigger(void){marker(1);}
void stop_trigger(void){marker(2);}
int main(void){initialise_board();initialise_benchmark();start_trigger();int value=benchmark();stop_trigger();return verify_benchmark(value)==1 ? 0:1;}

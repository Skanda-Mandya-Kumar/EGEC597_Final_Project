/* Educational 10-round AES-like memory workload. NOT AES encryption. */
#include "platform.h"
#ifndef AES_BLOCKS
#define AES_BLOCKS 64
#endif
static volatile uint8_t table[256], blocks[AES_BLOCKS][16];
static void prepare(void){for(unsigned i=0;i<256;i++)table[i]=(uint8_t)((i*29+37)^((i<<3)|(i>>5)));for(unsigned b=0;b<AES_BLOCKS;b++)for(unsigned i=0;i<16;i++)blocks[b][i]=(uint8_t)(b*17+i*11);}
static uint32_t run(void){
 for(unsigned round=0;round<10;round++)for(unsigned b=0;b<AES_BLOCKS;b++){
  uint8_t t[16];
  for(unsigned i=0;i<16;i++)t[i]=table[(uint8_t)(blocks[b][(i+round)%16]^(round*13+i))];
  for(unsigned i=0;i<16;i++)blocks[b][i]=(uint8_t)(t[i]^t[(i+1)%16]^((t[(i+4)%16]<<1)|(t[(i+4)%16]>>7)));
 }
 uint32_t h=2166136261u;for(unsigned b=0;b<AES_BLOCKS;b++)for(unsigned i=0;i<16;i++)h=(h^blocks[b][i])*16777619u;return h;
}
int main(void){prepare();marker(1);uint32_t h=run();marker(2);*(volatile uint32_t*)0x1000000c=h;return h==AES_EXPECTED ? 0:1;}

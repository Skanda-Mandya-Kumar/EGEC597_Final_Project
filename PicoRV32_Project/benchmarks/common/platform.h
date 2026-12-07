#ifndef PLATFORM_H
#define PLATFORM_H
#include <stdint.h>
static inline uint32_t cycles(void) { uint32_t c; __asm__ volatile("rdcycle %0":"=r"(c));return c; }
static inline void marker(uint32_t v) { __asm__ volatile("":::"memory"); *(volatile uint32_t*)0x10000008=v; __asm__ volatile("":::"memory"); }
#endif

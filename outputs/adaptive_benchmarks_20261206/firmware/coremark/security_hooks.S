.section .text.security_hooks,"ax",@progbits
.globl security_quiet
.globl security_storm
security_quiet:
li t0,0x10000004
sw a0,0(t0)
la t2,security_sentinel
1: lw t3,0(t2)
addi a1,a1,-1
bnez a1,1b
ret
security_storm:
li t0,0x10000004
sw a0,0(t0)
j probe_0
.balign 256
probe_0:
j probe_1
.balign 256
probe_1:
j probe_2
.balign 256
probe_2:
j probe_3
.balign 256
probe_3:
j probe_4
.balign 256
probe_4:
j probe_5
.balign 256
probe_5:
j probe_6
.balign 256
probe_6:
j probe_7
.balign 256
probe_7:
j probe_8
.balign 256
probe_8:
j probe_9
.balign 256
probe_9:
j probe_10
.balign 256
probe_10:
j probe_11
.balign 256
probe_11:
j probe_12
.balign 256
probe_12:
j probe_13
.balign 256
probe_13:
j probe_14
.balign 256
probe_14:
j probe_15
.balign 256
probe_15:
addi a1,a1,-1
bnez a1,probe_0
ret
.section .data.security_sentinel,"aw",@progbits
security_sentinel: .word 0x6ac17e55

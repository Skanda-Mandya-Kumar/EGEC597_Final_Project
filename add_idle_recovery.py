from pathlib import Path
root=Path(__file__).resolve().parent
r=root/'PicoRV32_Project'/'rtl'
for f in [r/'soc_top.v',r/'nexys4ddr_uart_top.v',r/'nexys4ddr_aes_uart_top.v',r/'nexys4ddr_coremark_uart_top.v',r/'nexys4ddr_embench_uart_top.v']:
 t=f.read_text()
 if 'SEC_IDLE_CYCLES'not in t:
  t=t.replace('SEC_QUIET_WINDOWS=3','SEC_IDLE_CYCLES=50000000,SEC_QUIET_WINDOWS=3')
  if f.name=='soc_top.v':
   t=t.replace('.QUIET_WINDOWS(SEC_QUIET_WINDOWS)', '.QUIET_WINDOWS(SEC_QUIET_WINDOWS),.IDLE_CYCLES(SEC_IDLE_CYCLES)')
   t=t.replace('.event_valid(security_event && perf_started && !perf_frozen)', '.enable(perf_started && !perf_frozen),.activity(valid || flushing),.event_valid(security_event)')
  else:
   t=t.replace('.SEC_QUIET_WINDOWS(SEC_QUIET_WINDOWS)', '.SEC_QUIET_WINDOWS(SEC_QUIET_WINDOWS),.SEC_IDLE_CYCLES(SEC_IDLE_CYCLES)')
  f.write_text(t)
sim=root/'PicoRV32_Project'/'sim'
for name in ['tb_security_monitor.v','tb_security_fixed.v']:
 f=sim/name;t=f.read_text()
 if '.enable('not in t:
  t=t.replace('.clk(clk),.resetn(resetn),', '.clk(clk),.resetn(resetn),.enable(1\'b1),.activity('+('valid'if name=='tb_security_monitor.v'else'1\'b0')+'),')
  f.write_text(t)
print('Idle recovery parameters wired through SoC and all three UART workload tops.')

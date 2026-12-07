from pathlib import Path
root=Path(__file__).resolve().parent;r=root/'PicoRV32_Project'/'rtl'
for f in [r/'soc_top.v',r/'nexys4ddr_uart_top.v',r/'nexys4ddr_aes_uart_top.v',r/'nexys4ddr_coremark_uart_top.v',r/'nexys4ddr_embench_uart_top.v']:
 t=f.read_text()
 if 'SEC_MONITOR_ALWAYS_ON'not in t:
  t=t.replace('SEC_IDLE_CYCLES=50000000','SEC_MONITOR_ALWAYS_ON=1,SEC_IDLE_CYCLES=50000000')
  if f.name=='soc_top.v':
   t=t.replace('.enable(perf_started && !perf_frozen)', '.enable(SEC_MONITOR_ALWAYS_ON || (perf_started && !perf_frozen))')
  else:
   t=t.replace('.SEC_IDLE_CYCLES(SEC_IDLE_CYCLES)', '.SEC_IDLE_CYCLES(SEC_IDLE_CYCLES),.SEC_MONITOR_ALWAYS_ON(SEC_MONITOR_ALWAYS_ON)')
  f.write_text(t)
print('Runtime protection is always live by default; performance-counter marker behavior unchanged.')

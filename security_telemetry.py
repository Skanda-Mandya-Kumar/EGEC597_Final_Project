from pathlib import Path
root=Path(__file__).resolve().parent;r=root/'PicoRV32_Project'/'rtl'
f=r/'uart_metrics.v';t=f.read_text()
backup=root/'PicoRV32_Project'/'backups'/'before_security_20261109'/'uart_metrics.v'
if not backup.exists():backup.write_text(t)
t=t.replace('WORKLOAD_ID=1)(', 'WORKLOAD_ID=1,SECURITY_REPORT=0)(')
t=t.replace(' output wire tx);',' input wire [31:0] transitions,suspicious_windows,flushes,flush_writebacks,\n output wire tx);')
t=t.replace('reg [31:0] s_seq,s_frequency;', 'reg [31:0] s_seq,s_frequency,s_transitions,s_suspicious,s_flushes,s_flush_wb;')
t=t.replace('4:character="1";', '4:character=SECURITY_REPORT ? "2" : "1";')
a=t.index('   132:character=');b=t.index('  endcase',a)
lines=[]
fields=[('s_transitions',132),('s_suspicious',141),('s_flushes',150),('s_flush_wb',159)]
for name,start in fields:
 for j in range(8):
  fallback='hexchar(checksum[7:4])' if start+j==132 else 'hexchar(checksum[3:0])' if start+j==133 else "8'd13" if start+j==134 else "8'd10" if start+j==135 else "8'd0"
  lines.append(f'   {start+j}:character=SECURITY_REPORT ? hexchar({name} >> {(7-j)*4}) : {fallback};')
 lines.append(f'   {start+8}:character=8\'h2c;')
lines+=['   168:character=hexchar(checksum[7:4]);','   169:character=hexchar(checksum[3:0]);','   170:character=13;171:character=10;']
t=t[:a]+'\n'.join(lines)+'\n'+t[b:]
t=t.replace('s_seq<=0;s_frequency<=0;', 's_transitions<=0;s_suspicious<=0;s_flushes<=0;s_flush_wb<=0;\n   s_seq<=0;s_frequency<=0;')
t=t.replace('s_frequency<=CLOCK_HZ;', 's_transitions<=transitions;s_suspicious<=suspicious_windows;s_flushes<=flushes;s_flush_wb<=flush_writebacks;\n    s_frequency<=CLOCK_HZ;')
t=t.replace('if(position<=130)', 'if(position<=(SECURITY_REPORT ? 166 : 130))')
t=t.replace('if(position==135)', 'if(position==(SECURITY_REPORT ? 171 : 135))')
f.write_text(t)
f=r/'nexys4ddr_uart_top.v';t=f.read_text()
t=t.replace('wire [1:0] sec_level;', 'wire [31:0] sec_transitions,sec_suspicious,sec_flushes,sec_flush_wb;\n wire [1:0] sec_level;')
t=t.replace('.security_level(sec_level),', '.security_transitions(sec_transitions),.security_suspicious_windows(sec_suspicious),.security_flushes(sec_flushes),.security_flush_writebacks(sec_flush_wb),\n .security_level(sec_level),')
t=t.replace('uart_metrics #(.WORKLOAD_ID(WORKLOAD_ID))', 'uart_metrics #(.WORKLOAD_ID(WORKLOAD_ID),.SECURITY_REPORT(1))')
t=t.replace('.cycles(cycles),.hits(hits),', '.transitions(sec_transitions),.suspicious_windows(sec_suspicious),.flushes(sec_flushes),.flush_writebacks(sec_flush_wb),\n .cycles(cycles),.hits(hits),')
f.write_text(t)
f=root/'outputs'/'uart'/'capture_uart.py';t=f.read_text()
t=t.replace("'random_enabled','partition_enabled']", "'random_enabled','partition_enabled','security_transitions','suspicious_windows','partition_flushes','flush_writeback_lines']")
t=t.replace("if len(fields) != 11 or fields[0] != 'PICO1':", "extended=fields[0]=='PICO2'\n    if not ((fields[0]=='PICO1' and len(fields)==11) or (extended and len(fields)==15)):")
t=t.replace("raise ValueError('not a PICO1 frame')", "raise ValueError('not a PICO1/PICO2 frame')")
t=t.replace('widths = [8,2,2,16,16,16,16,16,16,8]', 'widths = [8,2,2,16,16,16,16,16,16,8]+([8]*4 if extended else [])')
t=t.replace('[int(f,16) for f in fields[1:]]', '[int(f,16) for f in fields[1:11]]\n    security=[int(f,16) for f in fields[11:]] if extended else [None]*4')
t=t.replace('bool(flags & 64),bool(flags & 128)]', 'bool(flags & 64),bool(flags & 128),*security]')
f.write_text(t)
for name in ['nexys4ddr_aes_uart_top.v','nexys4ddr_coremark_uart_top.v','nexys4ddr_embench_uart_top.v']:
 f=r/name;t=f.read_text().replace('parameter integer SECURITY_MODE=3)', '''parameter integer SECURITY_MODE=3,SETS=16,WAYS=4,LINE_BYTES=16,POLICY=0,MEMORY_LATENCY=10,
 DOMAIN_BIT=16,PARTITION_WAYS=WAYS/2,SEC_WINDOW=128,SEC_MISS_LIMIT=64,SEC_EVICT_LIMIT=16,SEC_QUIET_WINDOWS=3)''')
 t=t.replace('.SECURITY_MODE(SECURITY_MODE),', '''.SECURITY_MODE(SECURITY_MODE),.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY),
 .MEMORY_LATENCY(MEMORY_LATENCY),.DOMAIN_BIT(DOMAIN_BIT),.PARTITION_WAYS(PARTITION_WAYS),
 .SEC_WINDOW(SEC_WINDOW),.SEC_MISS_LIMIT(SEC_MISS_LIMIT),.SEC_EVICT_LIMIT(SEC_EVICT_LIMIT),.SEC_QUIET_WINDOWS(SEC_QUIET_WINDOWS),''')
 f.write_text(t)
# Preserve legacy build entry points now that soc_top depends on the monitor module.
for f in [root/'PicoRV32_Project'/'benchmarks'/'run.py',* (root/'PicoRV32_Project'/'scripts').glob('*.tcl')]:
 t=f.read_text()
 if 'soc_top.v' not in t or 'cache_security_monitor.v' in t:continue
 if f.suffix=='.py': t=t.replace("'soc_top.v'", "'cache_security_monitor.v','soc_top.v'")
 else:
  t=t.replace('[file join $root rtl soc_top.v]', '[file join $root rtl cache_security_monitor.v] [file join $root rtl soc_top.v]')
  t=t.replace('{picorv32.v soc_top.v ', '{picorv32.v cache_security_monitor.v soc_top.v ')
 f.write_text(t)
f=root/'PicoRV32_Project'/'scripts'/'integrate_cache.tcl';t=f.read_text().replace('foreach path [list ', 'foreach path [list [file join $root rtl cache_security_monitor.v] ');f.write_text(t)
print('Extended PICO2 telemetry and backward-compatible PC parser installed; legacy build lists updated.')

from pathlib import Path
import shutil
root=Path(__file__).resolve().parent;p=root/'PicoRV32_Project';r=p/'rtl'
out=root/'outputs'/'experiments_20261109';out.mkdir(parents=True,exist_ok=True)
backup=p/'backups'/'before_repeated_experiments_20261109';backup.mkdir(parents=True,exist_ok=True)
names=['backing_memory.v','soc_top.v','uart_metrics.v','nexys4ddr_uart_top.v',
       'nexys4ddr_aes_uart_top.v','nexys4ddr_coremark_uart_top.v','nexys4ddr_embench_uart_top.v']
for name in names:
 if not (backup/name).exists():shutil.copy2(r/name,backup/name)
t=(backup/'backing_memory.v').read_text()
t=t.replace('LATENCY=10, BOOT=0,','LATENCY=10, BOOT=0, RESTORE_ON_RESET=0,')
t=t.replace(' assign ready=resetn && valid && elapsed==EFFECTIVE_LATENCY-1;', ''' function integer address_bits;
 input integer n;
 begin address_bits=0;while(n>1)begin address_bits=address_bits+1;n=(n+1)/2;end
 if(address_bits==0)address_bits=1;end
 endfunction
 localparam INDEX_BITS=address_bits(WORDS);
 reg [INDEX_BITS-1:0] restore_index;
 reg restoring,restore_phase;
 wire [31:0] restore_word;
 generate if(RESTORE_ON_RESET) begin:initial_image
  (* rom_style="block" *) reg [31:0] image[0:WORDS-1];
  reg [31:0] rom_data;
  integer j;
  // synthesis translate_off
  reg [4095:0] override_path;
  // synthesis translate_on
  initial begin
   if(INIT_FILE!="") $readmemh(INIT_FILE,image);
   else begin
    for(j=0;j<WORDS;j=j+1)image[j]=j;
    if(BOOT)begin
     image[0]=32'h00500093;image[1]=32'h00700113;image[2]=32'h002081b3;image[3]=32'h10302023;
     image[4]=32'h10002203;image[5]=32'h100002b7;image[6]=32'h0042a023;image[7]=32'h0000006f;
    end
   end
   // synthesis translate_off
   if($value$plusargs("FIRMWARE=%s",override_path))$readmemh(override_path,image);
   // synthesis translate_on
  end
  // Synchronous ROM read preserves block-ROM inference.
  always @(posedge clk) if(restoring)rom_data<=image[restore_index];
  assign restore_word=rom_data;
 end else begin:no_restore
  assign restore_word=0;
 end endgenerate
 always @(posedge clk) begin
  if(!resetn)begin restoring<=RESTORE_ON_RESET;restore_index<=0;restore_phase<=0;end
  else if(restoring)begin
   if(!restore_phase)restore_phase<=1;
   else begin
    restore_phase<=0;
    if(restore_index==WORDS-1)restoring<=0;
    else restore_index<=restore_index+1;
   end
  end
 end
 assign ready=resetn && !restoring && valid && elapsed==EFFECTIVE_LATENCY-1;''')
t=t.replace('if(valid && elapsed==0)', 'if(valid && !restoring && elapsed==0)')
t=t.replace('always @(posedge clk)if(ready)begin', '''always @(posedge clk)begin
  if(RESTORE_ON_RESET && resetn && restoring && restore_phase)memory[restore_index]<=restore_word;
  else if(ready)begin''')
t=t.replace(' end\n always @(posedge clk)begin\n  if(!resetn || !valid || ready)', '  end\n end\n always @(posedge clk)begin\n  if(!resetn || restoring || !valid || ready)')
(r/'backing_memory.v').write_text(t)
t=(backup/'soc_top.v').read_text().replace('parameter integer SECURITY_MODE=0,', 'parameter integer RESTORE_MEMORY=0, SECURITY_MODE=0,')
t=t.replace('.WORDS(MEMORY_BYTES/4),', '.WORDS(MEMORY_BYTES/4),.RESTORE_ON_RESET(RESTORE_MEMORY),')
(r/'soc_top.v').write_text(t)
t=(backup/'uart_metrics.v').read_text().replace('SECURITY_REPORT=0)(', 'SECURITY_REPORT=0,MODE_ID=0)(')
t=t.replace(' output wire tx);',' input wire [31:0] run_id,\n output wire tx);')
t=t.replace('s_flush_wb;', 's_flush_wb,s_run_id;')
t=t.replace('SECURITY_REPORT ? "2" : "1"', 'SECURITY_REPORT==2 ? "3" : (SECURITY_REPORT ? "2" : "1")')
a=t.index('   168:character=');b=t.index('  endcase',a)
extra=['   168:character=SECURITY_REPORT==2 ? hexchar(MODE_ID >> 4) : hexchar(checksum[7:4]);',
       '   169:character=SECURITY_REPORT==2 ? hexchar(MODE_ID) : hexchar(checksum[3:0]);',
       "   170:character=SECURITY_REPORT==2 ? 8'h2c : 8'd13;",
       '   171:character=SECURITY_REPORT==2 ? hexchar(s_run_id >> 28) : 8\'d10;']
extra += [f'   {171+i}:character=hexchar(s_run_id >> {(7-i)*4});' for i in range(1,8)]
extra += ["   179:character=8'h2c;",'   180:character=hexchar(checksum[7:4]);','   181:character=hexchar(checksum[3:0]);','   182:character=13;183:character=10;']
t=t[:a]+'\n'.join(extra)+'\n'+t[b:]
t=t.replace('s_transitions<=0;', 's_run_id<=0;s_transitions<=0;')
t=t.replace('s_transitions<=transitions;', 's_run_id<=run_id;s_transitions<=transitions;')
t=t.replace('(SECURITY_REPORT ? 166 : 130)', '(SECURITY_REPORT==2 ? 178 : (SECURITY_REPORT ? 166 : 130))')
t=t.replace('(SECURITY_REPORT ? 171 : 135)', '(SECURITY_REPORT==2 ? 183 : (SECURITY_REPORT ? 171 : 135))')
(r/'uart_metrics.v').write_text(t)
t=(backup/'nexys4ddr_uart_top.v').read_text()
t=t.replace('parameter FIRMWARE_FILE=""','parameter integer AUTO_REPEAT=0,REPEAT_HOLD_CYCLES=100000000,\n parameter FIRMWARE_FILE=""')
t=t.replace('wire trap,done,started,frozen;', '''wire trap,done,started,frozen;
 wire cpu_resetn;wire [31:0] run_id;
 benchmark_repeat #(.ENABLE(AUTO_REPEAT),.HOLD_CYCLES(REPEAT_HOLD_CYCLES)) repeat_controller(
 .clk(clk),.resetn(resetn),.done(done),.trap(trap),.cpu_resetn(cpu_resetn),.run_id(run_id));''')
t=t.replace('.SECURITY_MODE(SECURITY_MODE),', '.RESTORE_MEMORY(AUTO_REPEAT),.SECURITY_MODE(SECURITY_MODE),')
t=t.replace('.clk(clk),.resetn(resetn),.trap(trap)', '.clk(clk),.resetn(cpu_resetn),.trap(trap)')
t=t.replace('status={sec_partition,', 'status= !cpu_resetn ? 8\'h00 : {sec_partition,')
t=t.replace('.SECURITY_REPORT(1)', '.SECURITY_REPORT(2),.MODE_ID(SECURITY_MODE)')
t=t.replace('reporter(.clk(clk),', 'reporter(.run_id(run_id),.clk(clk),')
for name in ['sec_transitions','sec_suspicious','sec_flushes','sec_flush_wb']:
 # Only reporter inputs; leave SoC outputs intact.
 mapping={'sec_transitions':'transitions','sec_suspicious':'suspicious_windows','sec_flushes':'flushes','sec_flush_wb':'flush_writebacks'}
 t=t.replace(f'.{mapping[name]}({name})', f'.{mapping[name]}(cpu_resetn ? {name} : 32\'d0)')
for name in ['cycles','hits','misses','evictions','writebacks','stalls']:
 t=t.replace(f'.{name}({name})', f'.{name}(cpu_resetn ? {name} : 64\'d0)')
(r/'nexys4ddr_uart_top.v').write_text(t)
for name in names[4:]:
 t=(backup/name).read_text().replace('SEC_QUIET_WINDOWS=3)', 'SEC_QUIET_WINDOWS=3,AUTO_REPEAT=0,REPEAT_HOLD_CYCLES=100000000)')
 t=t.replace('.SECURITY_MODE(SECURITY_MODE),', '.AUTO_REPEAT(AUTO_REPEAT),.REPEAT_HOLD_CYCLES(REPEAT_HOLD_CYCLES),.SECURITY_MODE(SECURITY_MODE),')
 (r/name).write_text(t)
capture=root/'outputs'/'uart'/'capture_uart.py';shutil.copy2(capture,backup/'capture_uart.py.bak')
t=capture.read_text().replace("'flush_writeback_lines']", "'flush_writeback_lines','security_mode','run_id']")
t=t.replace("extended=fields[0]=='PICO2'", "v3=fields[0]=='PICO3'\n    extended=fields[0] in ('PICO2','PICO3')")
t=t.replace('(extended and len(fields)==15)', "(fields[0]=='PICO2' and len(fields)==15) or (v3 and len(fields)==17)")
t=t.replace('not a PICO1/PICO2 frame', 'not a PICO1/PICO2/PICO3 frame')
t=t.replace('([8]*4 if extended else [])', '([8]*4 if extended else [])+([2,8] if v3 else [])')
t=t.replace('for f in fields[11:]]', 'for f in fields[11:15]]')
t=t.replace('bool(flags & 128),*security]', 'bool(flags & 128),*security,*([int(f,16) for f in fields[15:17]] if v3 else [None,None])]')
capture.write_text(t)
for f in [root/'outputs'/'uart'/'setup_uart.tcl',root/'outputs'/'security'/'setup_security.tcl']:
 t=f.read_text().replace('foreach name {cache_security_monitor ', 'foreach name {benchmark_repeat cache_security_monitor ');f.write_text(t)
print('Automatic repeats, pristine-memory restore, and mode/run IDs in PICO3 installed.')

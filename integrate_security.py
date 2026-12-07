from pathlib import Path
import shutil
root=Path(__file__).resolve().parent
p=root/'PicoRV32_Project';r=p/'rtl';out=root/'outputs'/'security'
out.mkdir(parents=True,exist_ok=True)
backup=p/'backups'/'before_security_20261109';backup.mkdir(parents=True,exist_ok=True)
names=['soc_top.v','nexys4ddr_uart_top.v','nexys4ddr_aes_uart_top.v','nexys4ddr_coremark_uart_top.v','nexys4ddr_embench_uart_top.v']
for name in names:
 if not (backup/name).exists():shutil.copy2(r/name,backup/name)
t=(backup/'soc_top.v').read_text()
t=t.replace('parameter FIRMWARE_FILE=""','''parameter integer SECURITY_MODE=0, DOMAIN_BIT=16, PARTITION_WAYS=WAYS/2,
 parameter integer SEC_WINDOW=128, SEC_MISS_LIMIT=64, SEC_EVICT_LIMIT=16, SEC_QUIET_WINDOWS=3,
 parameter FIRMWARE_FILE=""''')
t=t.replace('output reg perf_started,perf_frozen);','''output reg perf_started,perf_frozen,
 output wire [1:0] security_level,output wire security_random,
 output reg security_partition,output wire security_partition_requested,
 output wire [31:0] security_transitions,security_suspicious_windows,
 output reg [31:0] security_flushes,security_flush_writebacks);''')
t=t.replace('RESPONSE=5;','RESPONSE=5, SEC_FLUSH=6;')
t=t.replace('reg [15:0] rng;','''reg [15:0] rng;
 reg req_partition,req_random,req_domain;
 reg security_event,security_miss,security_evict;
 reg flushing,flush_target;
 integer flush_index,lo_way,hi_way,way_count;
 cache_security_monitor #(.MODE(SECURITY_MODE),.WINDOW(SEC_WINDOW),
 .MISS_LIMIT(SEC_MISS_LIMIT),.EVICT_LIMIT(SEC_EVICT_LIMIT),.QUIET_WINDOWS(SEC_QUIET_WINDOWS)) monitor(
 .clk(clk),.resetn(resetn),.event_valid(security_event),.event_miss(security_miss),.event_evict(security_evict),
 .level(security_level),.random_enable(security_random),.partition_enable(security_partition_requested),
 .transitions(security_transitions),.suspicious_windows(security_suspicious_windows));''')
t=t.replace('state<=IDLE; rdata<=0;', '''security_partition<=0;flushing<=0;flush_target<=0;flush_index<=0;
   security_flushes<=0;security_flush_writebacks<=0;
   req_partition<=0;req_random<=0;req_domain<=0;
   security_event<=0;security_miss<=0;security_evict<=0;
   state<=IDLE; rdata<=0;''')
t=t.replace("rng<={rng[14:0]", "security_event<=0;security_miss<=0;security_evict<=0;\n   rng<={rng[14:0]")
t=t.replace('IDLE: if(valid) begin','''IDLE: if(security_partition_requested!=security_partition) begin
     flush_target<=security_partition_requested;flush_index<=0;flushing<=1;
     security_flushes<=security_flushes+1;state<=SEC_FLUSH;
    end else if(valid) begin
     req_partition<=security_partition;req_random<=security_random;
     req_domain<=addr[DOMAIN_BIT];''')
t=t.replace('hit_way=-1; victim=0;','''lo_way=0;hi_way=WAYS;
     if(req_partition) begin
      if(req_domain) lo_way=PARTITION_WAYS;else hi_way=PARTITION_WAYS;
     end
     way_count=hi_way-lo_way;
     hit_way=-1; victim=lo_way;
     security_event<=1;''')
t=t.replace('if(present[(req_set)*WAYS+(w)] && tags', 'if(w>=lo_way && w<hi_way && present[(req_set)*WAYS+(w)] && tags')
a=t.index('      if(POLICY==0) begin');b=t.index('      selected<=victim;',a)
t=t[:a]+'''      security_miss<=1;
      if(req_random || POLICY==2) victim=lo_way+(rng%way_count);
      else if(POLICY==0) begin
       for(w=0;w<WAYS;w=w+1)
        if(w>=lo_way && w<hi_way && rank[req_set*WAYS+w]>rank[req_set*WAYS+victim]) victim=w;
      end else begin
       victim=fifo[req_set];
       if(victim<lo_way || victim>=hi_way) victim=lo_way;
      end
      for(w=WAYS-1;w>=0;w=w-1)
       if(w>=lo_way && w<hi_way && !present[req_set*WAYS+w]) victim=w;
'''+t[b:]
t=t.replace('evictions<=evictions+1; full_set_replacements', 'security_evict<=1;evictions<=evictions+1; full_set_replacements')
t=t.replace('if(transfer==WORDS-1) begin transfer<=0; state<=REFILL; end', '''if(transfer==WORDS-1) begin
      transfer<=0;
      if(flushing) begin
       present[flush_index]<=0;dirty[flush_index]<=0;
       flush_index<=flush_index+1;state<=SEC_FLUSH;
      end else state<=REFILL;
     end''')
t=t.replace('fifo[req_set]<=(selected+1)%WAYS;', '''if(req_partition && !req_domain && selected==PARTITION_WAYS-1) fifo[req_set]<=0;
      else if(selected==WAYS-1) fifo[req_set]<=req_partition ? PARTITION_WAYS : 0;
      else fifo[req_set]<=selected+1;''')
t=t.replace('    RESPONSE: state<=IDLE;', '''    SEC_FLUSH: begin
     if(flush_index==SETS*WAYS) begin
      security_partition<=flush_target;flushing<=0;state<=IDLE;
     end else if(present[flush_index] && dirty[flush_index]) begin
      req_set<=flush_index/WAYS;selected<=flush_index%WAYS;transfer<=0;
      security_flush_writebacks<=security_flush_writebacks+1;
      writebacks<=writebacks+1;state<=EVICT;
     end else begin
      present[flush_index]<=0;dirty[flush_index]<=0;flush_index<=flush_index+1;
     end
    end
    RESPONSE: state<=IDLE;''')
t=t.replace(' initial begin\n  if (SETS', ''' initial begin
  if(SECURITY_MODE!=0 && (WAYS<2 || PARTITION_WAYS<1 || PARTITION_WAYS>=WAYS || DOMAIN_BIT<0 || DOMAIN_BIT>31)) begin
   $display("FAIL: invalid security partition parameters");$finish;
  end
  if (SETS''')
(r/'soc_top.v').write_text(t)
t=(backup/'nexys4ddr_uart_top.v').read_text().replace('parameter FIRMWARE_FILE=""','''parameter integer SECURITY_MODE=3,DOMAIN_BIT=16,PARTITION_WAYS=WAYS/2,
 parameter integer SEC_WINDOW=128,SEC_MISS_LIMIT=64,SEC_EVICT_LIMIT=16,SEC_QUIET_WINDOWS=3,
 parameter FIRMWARE_FILE=""''')
t=t.replace('.MEMORY_LATENCY(MEMORY_LATENCY),','.SECURITY_MODE(SECURITY_MODE),.DOMAIN_BIT(DOMAIN_BIT),.PARTITION_WAYS(PARTITION_WAYS),\n .SEC_WINDOW(SEC_WINDOW),.SEC_MISS_LIMIT(SEC_MISS_LIMIT),.SEC_EVICT_LIMIT(SEC_EVICT_LIMIT),.SEC_QUIET_WINDOWS(SEC_QUIET_WINDOWS),\n .MEMORY_LATENCY(MEMORY_LATENCY),')
# Retain existing UART frame compatibility; LED high nibble now shows actual defenses.
t=t.replace('wire trap,done,started,frozen;','wire trap,done,started,frozen;\n wire [1:0] sec_level;wire sec_random,sec_partition,sec_requested;')
t=t.replace('.perf_hits(hits),','.security_level(sec_level),.security_random(sec_random),.security_partition(sec_partition),.security_partition_requested(sec_requested),\n .perf_hits(hits),')
t=t.replace('assign LED[7:4]=WORKLOAD_ID;','assign LED[7:4]={sec_partition,sec_random,sec_level};')
(r/'nexys4ddr_uart_top.v').write_text(t)
for name in names[2:]:
 t=(backup/name).read_text().replace('(\n input wire',' #(parameter integer SECURITY_MODE=3)(\n input wire')
 t=t.replace('nexys4ddr_uart_top #(', 'nexys4ddr_uart_top #(.SECURITY_MODE(SECURITY_MODE),')
 (r/name).write_text(t)
setup=root/'outputs'/'uart'/'setup_uart.tcl'
t=setup.read_text().replace('foreach name {soc_top ', 'foreach name {cache_security_monitor soc_top ')
setup.write_text(t)
shutil.copy2(setup,out/'setup_security.tcl')
print('Integrated security monitor, safe partition transitions, and workload parameters.')

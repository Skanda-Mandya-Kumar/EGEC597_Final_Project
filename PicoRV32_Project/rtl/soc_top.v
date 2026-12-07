`timescale 1ns/1ps
module soc_top #(
 parameter integer SETS=16, WAYS=4, LINE_BYTES=16, POLICY=0, MEMORY_LATENCY=10, MEMORY_BYTES=16384,
 parameter integer EXTERNAL_MASTER=0, RESTORE_MEMORY=0, SECURITY_MODE=0, DOMAIN_BIT=16, PARTITION_WAYS=WAYS/2,
 parameter integer SEC_WINDOW=128, SEC_MISS_LIMIT=64, SEC_EVICT_LIMIT=16, SEC_MONITOR_ALWAYS_ON=1,SEC_IDLE_CYCLES=50000000,SEC_QUIET_WINDOWS=3,
 parameter FIRMWARE_FILE=""
)(input wire clk,resetn,output wire trap,output reg [31:0] result,output reg done,
 output wire [63:0] perf_hits,perf_misses,perf_evictions,perf_writebacks,perf_stalls,
 output reg [63:0] perf_cycles,
 output reg perf_started,perf_frozen,
 output wire [1:0] security_level,output wire security_random,
 output reg security_partition,output wire security_partition_requested,
 output wire [31:0] security_transitions,security_suspicious_windows,
 output reg [31:0] security_flushes,security_flush_writebacks,
 input wire ext_valid,ext_instr,input wire [31:0] ext_addr,ext_wdata,
 input wire [3:0] ext_wstrb,output wire ext_ready,output wire [31:0] ext_rdata);
 wire v,ins,cr,rv,rr;
 wire [31:0] a,wd,rd,ra,rwd,rrd;
 wire [3:0] ws,rws;
 wire cacheable=a<MEMORY_BYTES;
 reg io_ready;
 reg [31:0] workload_checksum;
 reg [63:0] evictions, clean_evictions, full_set_replacements, refill_lines;
 reg [63:0] accesses,hits,misses,writebacks,stall_cycles,instruction_accesses,data_accesses;
 assign ext_ready=EXTERNAL_MASTER ? (cacheable ? cr : io_ready) : 1'b0;
 assign ext_rdata=cacheable ? rd : result;
 wire cpu_v,cpu_ins,cpu_trap;
 wire [31:0] cpu_a,cpu_wd;wire [3:0] cpu_ws;
 assign v=EXTERNAL_MASTER ? ext_valid : cpu_v;
 assign ins=EXTERNAL_MASTER ? ext_instr : cpu_ins;
 assign a=EXTERNAL_MASTER ? ext_addr : cpu_a;
 assign wd=EXTERNAL_MASTER ? ext_wdata : cpu_wd;
 assign ws=EXTERNAL_MASTER ? ext_wstrb : cpu_ws;
 assign trap=EXTERNAL_MASTER ? 1'b0 : cpu_trap;
 picorv32 #(.PROGADDR_RESET(0)) cpu(
  .clk(clk),.resetn(resetn && !EXTERNAL_MASTER),.trap(cpu_trap),.mem_valid(cpu_v),.mem_instr(cpu_ins),
  .mem_addr(cpu_a),.mem_wdata(cpu_wd),.mem_wstrb(cpu_ws),
  .mem_ready(cacheable ? cr : io_ready),.mem_rdata(cacheable ? rd : result),
  .pcpi_wr(1'b0),.pcpi_rd(32'b0),.pcpi_wait(1'b0),.pcpi_ready(1'b0),.irq(32'b0));

 // Cache controller is implemented directly inside this SoC module.
 // No separate cache instance or project is needed.
 wire valid = v && cacheable;
 wire instr = ins;
 wire [31:0] addr = a, wdata = wd;
 wire [3:0] wstrb = ws;
 wire ready, ram_valid;
 wire [31:0] ram_addr, ram_wdata;
 wire [3:0] ram_wstrb;
 wire ram_ready = rr;
 wire [31:0] ram_rdata = rrd;
 reg [31:0] rdata;
 assign cr = ready;
 assign rd = rdata;
 assign rv = ram_valid;
 assign ra = ram_addr;
 assign rwd = ram_wdata;
 assign rws = ram_wstrb;
 function integer cache_clog2;
  input integer value;
  integer n;
  begin
   cache_clog2=0;
   for(n=value-1;n>0;n=n>>1)cache_clog2=cache_clog2+1;
   if(cache_clog2==0)cache_clog2=1;
  end
 endfunction
 localparam WORDS=LINE_BYTES/4;
 localparam SET_BITS=cache_clog2(SETS),WAY_BITS=cache_clog2(WAYS),WORD_BITS=cache_clog2(WORDS);
 localparam FLUSH_BITS=cache_clog2(SETS*WAYS+1);
 localparam IDLE=0, LOOKUP=1, EVICT=2, REFILL=3, APPLY=4, RESPONSE=5, SEC_FLUSH=6;
 reg [2:0] state;
 reg [31:0] data [0:SETS*WAYS*WORDS-1];
 reg [31:0] tags [0:SETS*WAYS-1];
 reg present [0:SETS*WAYS-1], dirty [0:SETS*WAYS-1];
 // LRU ranks: zero is most recent; highest rank is victim.
 reg [WAY_BITS-1:0] rank [0:SETS*WAYS-1];
 reg [WAY_BITS-1:0] fifo [0:SETS-1],fifo_high [0:SETS-1];
 // POLICY: 0 LRU, 1 FIFO, 2 Random, 3 LIFO (last inserted, not last accessed).
 reg [WAY_BITS-1:0] lifo [0:SETS-1],lifo_high [0:SETS-1];
 reg [SET_BITS-1:0] req_set;
 reg [WORD_BITS-1:0] req_word,transfer;
 reg [WAY_BITS-1:0] selected;
 reg [31:0] req_tag, req_data;
 reg [3:0] req_strb;
 reg [15:0] rng;
 reg req_partition,req_random,req_domain;
 reg security_event,security_miss,security_evict;
 reg flushing,flush_target;
 reg [FLUSH_BITS-1:0] flush_index;
 integer lo_way,hi_way;
 cache_security_monitor #(.MODE(SECURITY_MODE),.WINDOW(SEC_WINDOW),
 .MISS_LIMIT(SEC_MISS_LIMIT),.EVICT_LIMIT(SEC_EVICT_LIMIT),.QUIET_WINDOWS(SEC_QUIET_WINDOWS),.IDLE_CYCLES(SEC_IDLE_CYCLES)) monitor(
 .clk(clk),.resetn(resetn),.enable(SEC_MONITOR_ALWAYS_ON || (perf_started && !perf_frozen)),.activity(valid || flushing),.event_valid(security_event),.event_miss(security_miss),.event_evict(security_evict),
 .level(security_level),.random_enable(security_random),.partition_enable(security_partition_requested),
 .transitions(security_transitions),.suspicious_windows(security_suspicious_windows));
 integer s,w,b,hit_way,victim;
 reg [WAY_BITS-1:0] old_rank;
 assign ready = resetn && state==RESPONSE;
 assign ram_valid = resetn && (state==EVICT || state==REFILL);
 assign ram_addr = state==EVICT ?
   ((tags[(req_set)*WAYS+(selected)]*SETS+req_set)*LINE_BYTES+transfer*4) :
   ((req_tag*SETS+req_set)*LINE_BYTES+transfer*4);
 assign ram_wdata = data[((req_set)*WAYS+(selected))*WORDS+(transfer)];
 assign ram_wstrb = state==EVICT ? 4'b1111 : 4'b0000;
 // synthesis translate_off
 initial begin
  if(SECURITY_MODE!=0 && (WAYS<2 || PARTITION_WAYS<1 || PARTITION_WAYS>=WAYS || DOMAIN_BIT<cache_clog2(LINE_BYTES) || DOMAIN_BIT>31)) begin
   $display("FAIL: invalid security partition parameters");$finish;
  end
  if (SETS<1 || (SETS & (SETS-1))!=0 || WAYS<1 ||
      LINE_BYTES<4 || (LINE_BYTES & (LINE_BYTES-1))!=0 || POLICY<0 || POLICY>3)
    begin $display("FAIL: invalid parameter"); $display("Invalid cache parameters: sets/line bytes must be powers of two"); $finish; end
 end
 // synthesis translate_on
 always @(posedge clk) begin
  if (!resetn) begin
   security_partition<=0;flushing<=0;flush_target<=0;flush_index<=0;
   security_flushes<=0;security_flush_writebacks<=0;
   req_partition<=0;req_random<=0;req_domain<=0;
   security_event<=0;security_miss<=0;security_evict<=0;
   state<=IDLE; rdata<=0; rng<=16'hace1;
   req_set<=0; req_word<=0; selected<=0; transfer<=0;
   req_tag<=0; req_data<=0; req_strb<=0;
   evictions<=0; clean_evictions<=0; full_set_replacements<=0; refill_lines<=0;
   accesses<=0; hits<=0; misses<=0; writebacks<=0; stall_cycles<=0;
   instruction_accesses<=0; data_accesses<=0;
   for(s=0;s<SETS;s=s+1) begin
    fifo[s]<=0;fifo_high[s]<=PARTITION_WAYS;lifo[s]<=0;lifo_high[s]<=PARTITION_WAYS;
    for(w=0;w<WAYS;w=w+1) begin
     present[(s)*WAYS+(w)]<=0; dirty[(s)*WAYS+(w)]<=0; tags[(s)*WAYS+(w)]<=0; rank[(s)*WAYS+(w)]<=w;
    end
   end
  end else begin
   security_event<=0;security_miss<=0;security_evict<=0;
   rng<={rng[14:0],rng[15]^rng[13]^rng[12]^rng[10]};
   if(valid && !ready) stall_cycles<=stall_cycles+1;
   case(state)
    IDLE: if(security_partition_requested!=security_partition) begin
     flush_target<=security_partition_requested;flush_index<=0;flushing<=1;
     security_flushes<=security_flushes+1;state<=SEC_FLUSH;
    end else if(valid) begin
     req_partition<=security_partition;req_random<=security_random;
     req_domain<=addr[DOMAIN_BIT];
     req_set<=(addr/LINE_BYTES)%SETS;
     req_word<=(addr/4)%WORDS;
     req_tag<=addr/(LINE_BYTES*SETS);
     req_data<=wdata; req_strb<=wstrb;
     accesses<=accesses+1;
     if(instr) instruction_accesses<=instruction_accesses+1;
     else data_accesses<=data_accesses+1;
     state<=LOOKUP;
    end
    LOOKUP: begin
     lo_way=0;hi_way=WAYS;
     if(req_partition) begin
      if(req_domain) lo_way=PARTITION_WAYS;else hi_way=PARTITION_WAYS;
     end
     hit_way=-1; victim=lo_way;
     security_event<=1;
     for(w=0;w<WAYS;w=w+1)
      if(w>=lo_way && w<hi_way && present[(req_set)*WAYS+(w)] && tags[(req_set)*WAYS+(w)]==req_tag) hit_way=w;
     if(hit_way>=0) begin
      hits<=hits+1; selected<=hit_way; state<=APPLY;
     end else begin
      misses<=misses+1; refill_lines<=refill_lines+1;
      security_miss<=1;
      if(req_random || POLICY==2) begin
       // All divisors are elaboration constants: no variable-divider datapath.
       if(!req_partition) victim=rng%WAYS;
       else if(req_domain) victim=PARTITION_WAYS+(rng%(WAYS-PARTITION_WAYS));
       else victim=rng%PARTITION_WAYS;
      end
      else if(POLICY==0) begin
       for(w=0;w<WAYS;w=w+1)
        if(w>=lo_way && w<hi_way && rank[req_set*WAYS+w]>rank[req_set*WAYS+victim]) victim=w;
      end else if(POLICY==3) begin
       victim=(req_partition && req_domain) ? lifo_high[req_set] : lifo[req_set];
       if(victim<lo_way || victim>=hi_way)victim=lo_way;
      end else begin
       victim=(req_partition && req_domain) ? fifo_high[req_set] : fifo[req_set];
       if(victim<lo_way || victim>=hi_way) victim=lo_way;
      end
      for(w=WAYS-1;w>=0;w=w-1)
       if(w>=lo_way && w<hi_way && !present[req_set*WAYS+w]) victim=w;
      selected<=victim; transfer<=0;
      if(present[req_set*WAYS+victim]) begin
       security_evict<=1;evictions<=evictions+1; full_set_replacements<=full_set_replacements+1;
       if(!dirty[req_set*WAYS+victim]) clean_evictions<=clean_evictions+1;
      end
      if(present[(req_set)*WAYS+(victim)] && dirty[(req_set)*WAYS+(victim)]) begin
       writebacks<=writebacks+1; state<=EVICT;
      end else state<=REFILL;
     end
    end
    EVICT: if(ram_ready) begin
     if(transfer==WORDS-1) begin
      transfer<=0;
      if(flushing) begin
       present[flush_index]<=0;dirty[flush_index]<=0;
       flush_index<=flush_index+1;state<=SEC_FLUSH;
      end else state<=REFILL;
     end
     else transfer<=transfer+1;
    end
    REFILL: if(ram_ready) begin
     data[((req_set)*WAYS+(selected))*WORDS+(transfer)]<=ram_rdata;
     if(transfer==WORDS-1) begin
      tags[(req_set)*WAYS+(selected)]<=req_tag; present[(req_set)*WAYS+(selected)]<=1;
      dirty[(req_set)*WAYS+(selected)]<=0; transfer<=0;
      if(req_partition && req_domain)lifo_high[req_set]<=selected;
      else lifo[req_set]<=selected;
      if(req_partition && req_domain) begin
       if(selected==WAYS-1) fifo_high[req_set]<=PARTITION_WAYS;
       else fifo_high[req_set]<=selected+1;
      end else if((req_partition && selected==PARTITION_WAYS-1) || selected==WAYS-1) fifo[req_set]<=0;
      else fifo[req_set]<=selected+1; state<=APPLY;
     end else transfer<=transfer+1;
    end
    APPLY: begin
     rdata<=data[((req_set)*WAYS+(selected))*WORDS+(req_word)];
     for(b=0;b<4;b=b+1)
      if(req_strb[b]) data[((req_set)*WAYS+(selected))*WORDS+(req_word)][b*8+:8]<=req_data[b*8+:8];
     if(|req_strb) dirty[(req_set)*WAYS+(selected)]<=1;
     old_rank=rank[(req_set)*WAYS+(selected)];
     for(w=0;w<WAYS;w=w+1)
      if((!req_partition || (req_domain ? w>=PARTITION_WAYS : w<PARTITION_WAYS)) && rank[(req_set)*WAYS+(w)]<old_rank) rank[(req_set)*WAYS+(w)]<=rank[(req_set)*WAYS+(w)]+1;
     rank[(req_set)*WAYS+(selected)]<=0;
     state<=RESPONSE;
    end
    SEC_FLUSH: begin
     if(flush_index<SETS*WAYS) begin
      rank[flush_index]<=flush_index%WAYS;
      fifo[flush_index/WAYS]<=0;fifo_high[flush_index/WAYS]<=PARTITION_WAYS;
      lifo[flush_index/WAYS]<=0;lifo_high[flush_index/WAYS]<=PARTITION_WAYS;
     end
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
    RESPONSE: state<=IDLE;
    default: state<=IDLE;
   endcase
  end
 end

 backing_memory #(.WORDS(MEMORY_BYTES/4),.RESTORE_ON_RESET(RESTORE_MEMORY),.INIT_FILE(FIRMWARE_FILE),.BOOT(1),.LATENCY(MEMORY_LATENCY)) ram(
  .clk(clk),.resetn(resetn),.valid(rv),.addr(ra),.wdata(rwd),.wstrb(rws),.ready(rr),.rdata(rrd));
 // Peripheral writes bypass cache; never allocate an MMIO line.
 always @(posedge clk) begin
  if(!resetn) begin io_ready<=0; result<=0; done<=0; workload_checksum<=0; end
  else begin
   io_ready<=0;
   if(v && !cacheable && !io_ready && (a==32'h10000000 || a==32'h10000004 || a==32'h10000008 || a==32'h1000000c)) begin
    io_ready<=1;
    if(ws==4'b1111 && a==32'h10000000) begin result<=wd; done<=1; end
    if(ws==4'b1111 && a==32'h1000000c) workload_checksum<=wd;
   end
  end
 end
// Measure the firmware marker interval, excluding startup and validation.
 reg [63:0] base_hits,base_misses,base_evictions,base_writebacks,base_stalls;
 reg [63:0] end_hits,end_misses,end_evictions,end_writebacks,end_stalls;
 assign perf_hits=perf_frozen ? end_hits : (perf_started ? hits-base_hits : 64'd0);
 assign perf_misses=perf_frozen ? end_misses : (perf_started ? misses-base_misses : 64'd0);
 assign perf_evictions=perf_frozen ? end_evictions : (perf_started ? evictions-base_evictions : 64'd0);
 assign perf_writebacks=perf_frozen ? end_writebacks : (perf_started ? writebacks-base_writebacks : 64'd0);
 assign perf_stalls=perf_frozen ? end_stalls : (perf_started ? stall_cycles-base_stalls : 64'd0);
 always @(posedge clk) begin
  if(!resetn) begin
   perf_started<=0;perf_frozen<=0;perf_cycles<=0;
   base_hits<=0;base_misses<=0;base_evictions<=0;base_writebacks<=0;base_stalls<=0;
   end_hits<=0;end_misses<=0;end_evictions<=0;end_writebacks<=0;end_stalls<=0;
  end else begin
   if(perf_started && !perf_frozen) perf_cycles<=perf_cycles+1;
   if(v && !cacheable && io_ready && ws==4'b1111 && a==32'h10000008) begin
    if(wd==1) begin
     perf_started<=1;perf_frozen<=0;perf_cycles<=0;
     base_hits<=hits;base_misses<=misses;base_evictions<=evictions;
     base_writebacks<=writebacks;base_stalls<=stall_cycles;
    end
    if(wd==2 && perf_started && !perf_frozen) begin
     perf_frozen<=1;
     end_hits<=hits-base_hits;end_misses<=misses-base_misses;
     end_evictions<=evictions-base_evictions;
     end_writebacks<=writebacks-base_writebacks;end_stalls<=stall_cycles-base_stalls;
    end
   end
  end
 end
endmodule


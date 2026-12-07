`timescale 1ns/1ps
module tb_workloads #(
 parameter SETS=16,WAYS=4,LINE_BYTES=16,POLICY=0,MEMORY_LATENCY=10,CLOCK_NS=10,
 parameter MEMORY_BYTES=524288
);
 reg clk=0,resetn=0; wire trap,done;wire [31:0] result;
 soc_top #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY),
 .MEMORY_LATENCY(MEMORY_LATENCY),.MEMORY_BYTES(MEMORY_BYTES)) dut(
 .clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result));
 always #(CLOCK_NS/2.0) clk=~clk;
 integer file_metrics,file_bus,file_console,file_registers;
 reg [4095:0] path_name;
 integer trace_enabled=0;
 reg measuring=0,started=0,stopped=0;
 reg [63:0] cycles=0,begin_cycle,end_cycle,begin_instr,end_instr;
 reg [63:0] hits=0,misses=0,fetch_hits=0,fetch_misses=0,data_hits=0,data_misses=0;
 reg [63:0] compulsory=0,conflict=0,capacity=0;
 reg [63:0] evictions=0,dirty_evictions=0,clean_evictions=0;
 reg [63:0] refill_lines=0,writeback_lines=0,read_words=0,write_words=0,stalls=0;
 reg [63:0] cpu_reads=0,cpu_writes=0,fetches=0,response_sum=0,response_min=64'hffffffffffffffff,response_max=0;
 reg [63:0] refill_wait=0,evict_wait=0,lookup_cycles=0,apply_cycles=0;
 reg [63:0] request_cycles=0;
 reg request_active=0;
 // Simulation-only 3C classification: seen bitmap + equal-capacity fully associative LRU.
 reg seen[0:MEMORY_BYTES/LINE_BYTES-1];
 reg fa_valid[0:SETS*WAYS-1];
 integer fa_tag[0:SETS*WAYS-1],fa_age[0:SETS*WAYS-1];
 integer fa_slot[0:MEMORY_BYTES/LINE_BYTES-1];
 integer seq=0,j,line_id,actual_way,fa_way,fa_victim,actual_victim;
 integer timeout_cycles=500000000;
 integer registers_index;
 function integer replacement_way;
  input integer set_id;
  integer n,v;
  begin
   v=0;
   if(POLICY==0) begin
    for(n=0;n<WAYS;n=n+1)if(dut.rank[set_id*WAYS+n]>dut.rank[set_id*WAYS+v])v=n;
   end else if(POLICY==1)v=dut.fifo[set_id];else v=dut.rng%WAYS;
   for(n=WAYS-1;n>=0;n=n-1)if(!dut.present[set_id*WAYS+n])v=n;
   replacement_way=v;
  end
 endfunction
 initial begin
  if(!$value$plusargs("OUTDIR=%s",path_name))begin $display("FAIL: OUTDIR required");$finish;end
  file_metrics=$fopen({path_name,"/metrics.csv"},"w");
  file_console=$fopen({path_name,"/firmware_console.txt"},"w");
  file_registers=$fopen({path_name,"/registers.csv"},"w");
  if(file_metrics==0 || file_console==0 || file_registers==0)begin $display("FAIL: output directory missing");$finish;end
  if($value$plusargs("TRACE=%d",trace_enabled) && trace_enabled)begin
   file_bus=$fopen({path_name,"/memory_transactions.csv"},"w");
   if(file_bus==0)begin $display("FAIL: cannot open trace");$finish;end
   $fdisplay(file_bus,"cycle,measured,instruction,address_hex,write_strobes_hex,wdata_hex,rdata_hex,response_cycles");
  end
  if($value$plusargs("TIMEOUT=%d",timeout_cycles))begin end
  for(j=0;j<MEMORY_BYTES/LINE_BYTES;j=j+1)begin seen[j]=0;fa_slot[j]=-1;end
  for(j=0;j<SETS*WAYS;j=j+1)begin fa_valid[j]=0;fa_tag[j]=0;fa_age[j]=0;end
  repeat(10)@(negedge clk);resetn=1;
 end
 // Sample after all RTL nonblocking updates, avoiding delta-cycle races.
 // Cache decisions and bus handshakes are observed on the rising edge pre-update.
 always @(posedge clk)if(resetn)begin
  cycles=cycles+1;
  if(dut.state==1)begin
   line_id=(dut.req_tag*SETS)+dut.req_set;
   actual_way=-1;
   for(j=0;j<WAYS;j=j+1)
    if(dut.present[dut.req_set*WAYS+j] && dut.tags[dut.req_set*WAYS+j]==dut.req_tag)actual_way=j;
   fa_way=fa_slot[line_id];fa_victim=0;
   if(fa_way<0)begin
    for(j=0;j<SETS*WAYS;j=j+1)
     if(fa_age[j]<fa_age[fa_victim])fa_victim=j;
    for(j=SETS*WAYS-1;j>=0;j=j-1)if(!fa_valid[j])fa_victim=j;
   end
   if(measuring)begin
    if(actual_way>=0)begin hits=hits+1;if(dut.ins)fetch_hits=fetch_hits+1;else data_hits=data_hits+1;end
    else begin
     misses=misses+1;refill_lines=refill_lines+1;
     if(dut.ins)fetch_misses=fetch_misses+1;else data_misses=data_misses+1;
     if(!seen[line_id])compulsory=compulsory+1;
     else if(fa_way>=0)conflict=conflict+1;else capacity=capacity+1;
     actual_victim=replacement_way(dut.req_set);
     if(dut.present[dut.req_set*WAYS+actual_victim])begin
      evictions=evictions+1;
      if(dut.dirty[dut.req_set*WAYS+actual_victim])begin dirty_evictions=dirty_evictions+1;writeback_lines=writeback_lines+1;end
      else clean_evictions=clean_evictions+1;
     end
    end
   end
   seen[line_id]=1;seq=seq+1;
   if(fa_way<0)begin
    fa_way=fa_victim;
    if(fa_valid[fa_way])fa_slot[fa_tag[fa_way]]=-1;
    fa_valid[fa_way]=1;fa_tag[fa_way]=line_id;fa_slot[line_id]=fa_way;
   end
   fa_age[fa_way]=seq;
  end
  if(measuring)begin
   if(dut.valid && !dut.ready)stalls=stalls+1;
   if(dut.state==1)lookup_cycles=lookup_cycles+1;
   if(dut.state==4)apply_cycles=apply_cycles+1;
   if(dut.state==2)evict_wait=evict_wait+1;
   if(dut.state==3)refill_wait=refill_wait+1;
   if(dut.rv && dut.rr)begin if(|dut.rws)write_words=write_words+1;else read_words=read_words+1;end
  end
  if(dut.v)begin
   if(!request_active)begin request_active=1;request_cycles=0;end
   request_cycles=request_cycles+1;
   if(dut.cacheable ? dut.cr : dut.io_ready)begin
    if(trace_enabled)$fdisplay(file_bus,"%0d,%0d,%0d,%08h,%01h,%08h,%08h,%0d",cycles,measuring,dut.ins,dut.a,dut.ws,dut.wd,dut.cacheable ? dut.rd : result,request_cycles);
    if(dut.cacheable && measuring)begin
     if(dut.ins)fetches=fetches+1;else if(|dut.ws)cpu_writes=cpu_writes+1;else cpu_reads=cpu_reads+1;
     response_sum=response_sum+request_cycles;
     if(request_cycles<response_min)response_min=request_cycles;
     if(request_cycles>response_max)response_max=request_cycles;
    end
    if(dut.a==32'h10000004 && |dut.ws)$fwrite(file_console,"%c",dut.wd[7:0]);
    if(dut.a==32'h10000008 && dut.ws==15)begin
     if(dut.wd==1)begin
      if(started)begin $display("FAIL: duplicate start marker");$finish;end
      started=1;measuring=1;begin_cycle=cycles;begin_instr=dut.cpu.count_instr;
     end
     if(dut.wd==2)begin
      if(!started || stopped)begin $display("FAIL: invalid stop marker");$finish;end
      measuring=0;stopped=1;end_cycle=cycles;end_instr=dut.cpu.count_instr;
     end
    end
    request_active=0;
   end
  end
 end
 task metric;
  input [511:0] name;
  input [63:0] value;
  begin $fdisplay(file_metrics,"%0s,%0d",name,value);end
 endtask
 always @(negedge clk)if(resetn)begin
  if(trap)begin $display("FAIL: CPU trap pc=%08h",dut.cpu.reg_pc);$finish;end
  if(cycles>=timeout_cycles)begin $display("FAIL: timeout");$finish;end
  if(done && dut.state==0)begin
   if(result!=0 || !started || !stopped)begin $display("FAIL: workload validation result=%0d started=%0d stopped=%0d",result,started,stopped);$finish;end
   if(misses!=compulsory+conflict+capacity || evictions!=clean_evictions+dirty_evictions || hits+misses!=fetch_hits+fetch_misses+data_hits+data_misses)begin $display("FAIL: metric invariant");$finish;end
   $fdisplay(file_metrics,"metric,value");
   metric("validation_pass",1);metric("sets",SETS);metric("ways",WAYS);metric("line_bytes",LINE_BYTES);
   metric("capacity_bytes",SETS*WAYS*LINE_BYTES);metric("policy",POLICY);metric("memory_latency_cycles",MEMORY_LATENCY);
   metric("clock_period_ns",CLOCK_NS);metric("measured_cycles",end_cycle-begin_cycle);
   metric("native_instruction_count",end_instr-begin_instr);metric("total_cycles_to_validation",cycles);
   metric("accesses",hits+misses);metric("hits",hits);metric("misses",misses);
   metric("instruction_hits",fetch_hits);metric("instruction_misses",fetch_misses);
   metric("data_hits",data_hits);metric("data_misses",data_misses);
   metric("compulsory_misses",compulsory);metric("reference_conflict_misses",conflict);metric("reference_capacity_misses",capacity);
   metric("evictions",evictions);metric("full_set_replacements",evictions);metric("dirty_evictions",dirty_evictions);metric("clean_evictions",clean_evictions);
   metric("logical_refill_bursts",refill_lines);metric("logical_writeback_bursts",writeback_lines);metric("physical_axi_bursts",0);
   metric("backing_read_words",read_words);metric("backing_write_words",write_words);
   metric("backing_read_bytes",read_words*4);metric("backing_write_bytes",write_words*4);
   metric("cache_stall_cycles",stalls);metric("refill_state_cycles",refill_wait);metric("eviction_state_cycles",evict_wait);
   metric("lookup_state_cycles",lookup_cycles);metric("apply_state_cycles",apply_cycles);
   metric("instruction_fetches_completed",fetches);metric("cpu_data_reads",cpu_reads);metric("cpu_data_writes",cpu_writes);
   metric("response_cycle_sum",response_sum);metric("response_cycle_min",response_min);metric("response_cycle_max",response_max);
   metric("aes_like_checksum",dut.workload_checksum);
   $fdisplay(file_metrics,"hit_rate,%0f",1.0*hits/(hits+misses));
   $fdisplay(file_metrics,"miss_rate,%0f",1.0*misses/(hits+misses));
   $fdisplay(file_metrics,"native_counter_cpi,%0f",1.0*(end_cycle-begin_cycle)/(end_instr-begin_instr));
   $fdisplay(file_metrics,"native_counter_ipc,%0f",1.0*(end_instr-begin_instr)/(end_cycle-begin_cycle));
   $fdisplay(file_metrics,"elapsed_ns,%0f",1.0*(end_cycle-begin_cycle)*CLOCK_NS);
   $fdisplay(file_metrics,"mean_response_cycles,%0f",1.0*response_sum/(fetches+cpu_reads+cpu_writes));
   $fdisplay(file_registers,"register,value_hex");$fdisplay(file_registers,"x0,00000000");
   for(registers_index=1;registers_index<32;registers_index=registers_index+1)$fdisplay(file_registers,"x%0d,%08h",registers_index,dut.cpu.cpuregs[registers_index]);
   $fclose(file_metrics);$fclose(file_console);$fclose(file_registers);if(trace_enabled)$fclose(file_bus);
   $display("PASS: workload validated and metrics exported");$finish;
  end
 end
endmodule

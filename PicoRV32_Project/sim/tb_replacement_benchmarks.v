`timescale 1ns/1ps
module replacement_benchmark #(parameter integer POLICY=0);
 reg clk=0,resetn=0;always #10 clk=~clk;
 wire trap,done;wire [31:0] result;wire [63:0] hits,misses,evictions,writebacks,stalls,cycles;
 soc_top #(.MEMORY_BYTES(131072),.SETS(16),.WAYS(4),.LINE_BYTES(16),.MEMORY_LATENCY(10),.SECURITY_MODE(0),.POLICY(POLICY)) dut(
  .clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result),.perf_hits(hits),.perf_misses(misses),
  .perf_evictions(evictions),.perf_writebacks(writebacks),.perf_stalls(stalls),.perf_cycles(cycles));
 reg seen[0:8191];integer i,line_index,f;reg [63:0] elapsed=0;
 reg [63:0] ba,bi,bd,bc,bf,br,bni,bnc;
 reg [63:0] ea,ei,ed,ec,ef,er,eni,enc;
 reg [63:0] first_misses=0,repeat_misses=0,ram_reads=0,ram_writes=0;
 reg [63:0] instruction_reads=0,data_reads=0,data_writes=0,store_bytes=0;
 initial begin for(i=0;i<8192;i=i+1)seen[i]=0;repeat(5)@(negedge clk);resetn=1;end
 always @(posedge clk)if(resetn)begin
  elapsed=elapsed+1;
  if(dut.security_event)begin
   line_index=dut.req_tag*16+dut.req_set;
   if(dut.perf_started && !dut.perf_frozen && dut.security_miss)begin
    if(seen[line_index])repeat_misses=repeat_misses+1;else first_misses=first_misses+1;
   end
   seen[line_index]=1;
  end
  if(dut.perf_started && !dut.perf_frozen)begin
   if(dut.rv && dut.rr)begin
    if(dut.rws==0)ram_reads=ram_reads+1;else ram_writes=ram_writes+1;
   end
   if(dut.v && dut.cacheable && dut.cr)begin
    if(dut.ins)instruction_reads=instruction_reads+1;
    else if(dut.ws==0)data_reads=data_reads+1;
    else begin
     data_writes=data_writes+1;store_bytes=store_bytes+dut.ws[0]+dut.ws[1]+dut.ws[2]+dut.ws[3];
    end
   end
  end
  if(dut.v && !dut.cacheable && dut.io_ready && dut.ws==15 && dut.a==32'h10000008)begin
   if(dut.wd==1)begin
    ba=dut.accesses;bi=dut.instruction_accesses;bd=dut.data_accesses;bc=dut.clean_evictions;
    bf=dut.full_set_replacements;br=dut.refill_lines;bni=dut.cpu.count_instr;bnc=dut.cpu.count_cycle;
   end
   if(dut.wd==2)begin
    ea=dut.accesses-ba;ei=dut.instruction_accesses-bi;ed=dut.data_accesses-bd;ec=dut.clean_evictions-bc;
    ef=dut.full_set_replacements-bf;er=dut.refill_lines-br;eni=dut.cpu.count_instr-bni;enc=dut.cpu.count_cycle-bnc;
   end
  end
  if(trap)$fatal(1,"CPU trap policy=%0d PC=%h",POLICY,dut.cpu.reg_pc);
  if(elapsed%1000000==0)begin $display("PROGRESS policy=%0d cycles=%0d pc=%h",POLICY,elapsed,dut.cpu.reg_pc);$fflush;end
  if(done)begin
   if(result!==0 || !dut.perf_frozen)$fatal(1,"benchmark validation failed");
   if(hits+misses!=ea || ei+ed!=ea || er!=misses || ec+writebacks!=evictions || ef!=evictions)$fatal(1,"cache counter reconciliation failed");
   if(first_misses+repeat_misses!=misses || instruction_reads!=ei || data_reads+data_writes!=ed)$fatal(1,"access counter reconciliation failed");
   if(ram_reads!=4*er || ram_writes!=4*writebacks || enc!=cycles)$fatal(1,"memory/CPU cycle reconciliation failed");
   f=$fopen("metrics.csv","w");
   $fdisplay(f,"policy_id,cycles,hits,misses,accesses,evictions,clean_evictions,dirty_evictions,writebacks,stalls,refill_lines,full_set_replacements,instruction_accesses,data_accesses,instruction_fetches,data_reads,data_writes,store_bytes,ram_read_words,ram_write_words,first_reference_misses,repeated_reference_misses,native_instructions,native_cpu_cycles,checksum_hex");
   $fdisplay(f,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%08h",POLICY,cycles,hits,misses,ea,evictions,ec,writebacks,writebacks,stalls,er,ef,ei,ed,instruction_reads,data_reads,data_writes,store_bytes,ram_reads,ram_writes,first_misses,repeat_misses,eni,enc,dut.workload_checksum);
   $fclose(f);$display("PASS policy=%0d cycles=%0d hits=%0d misses=%0d",POLICY,cycles,hits,misses);$finish;
  end
  if(elapsed>40000000)$fatal(1,"benchmark timeout");
 end
endmodule
module tb_replacement_0;replacement_benchmark #(.POLICY(0)) test();endmodule
module tb_replacement_1;replacement_benchmark #(.POLICY(1)) test();endmodule
module tb_replacement_2;replacement_benchmark #(.POLICY(2)) test();endmodule
module tb_replacement_3;replacement_benchmark #(.POLICY(3)) test();endmodule

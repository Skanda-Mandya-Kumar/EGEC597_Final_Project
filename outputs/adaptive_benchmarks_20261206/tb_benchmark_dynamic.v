`timescale 1ns/1ps
module benchmark_dynamic #(parameter MODE=3);
 reg clk=0,resetn=0;always #10 clk=~clk;
 wire trap,done;wire[31:0] result;
 soc_top #(.MEMORY_BYTES(131072),.SECURITY_MODE(MODE),.POLICY(MODE==2?2:0),.SEC_IDLE_CYCLES(4096)) dut(
  .clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result));
 integer cycle=0,phase=0,interval=0,requests=0,in_interval=0,old_level=0,old_partition=0,start_level=0;
 integer f,e,ms,summary,j;reg measuring=0,finished=0,saw_alert=0,saw_hardened=0;
 reg[63:0] bh=0,bm=0,be=0,bw=0,bs=0,bc=0;
 reg[31:0] bt=0,bf=0,bfw=0,initial_transitions=0,initial_flushes=0,initial_flush_wb=0;
 reg[63:0] mode_hits[0:2],mode_misses[0:2],mode_evictions[0:2],mode_stalls[0:2],mode_wb[0:2];
 integer used_mode;reg[63:0] ah=0,am=0,ae=0,aw=0,ast=0;
 task snapshot;
 begin
  interval=interval+1;
  $fdisplay(f,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",interval,phase,MODE,requests,
   dut.perf_cycles-bc,start_level,dut.security_level,dut.security_partition,dut.perf_hits-bh,dut.perf_misses-bm,
   dut.perf_evictions-be,dut.perf_writebacks-bw,dut.perf_stalls-bs,dut.security_transitions-bt,dut.security_flushes-bf,
   dut.perf_hits,dut.perf_misses,dut.security_flush_writebacks-bfw);
  bh=dut.perf_hits;bm=dut.perf_misses;be=dut.perf_evictions;bw=dut.perf_writebacks;bs=dut.perf_stalls;bc=dut.perf_cycles;
  bt=dut.security_transitions;bf=dut.security_flushes;bfw=dut.security_flush_writebacks;start_level=dut.security_level;in_interval=0;
 end endtask
 always @(posedge clk)if(resetn)begin
  cycle=cycle+1;
  if(dut.v && dut.io_ready && dut.ws==15 && dut.a==32'h10000004 && dut.wd>=1 && dut.wd<=5)phase=dut.wd;
  if(dut.security_event && dut.req_partition)
   if((dut.req_domain && dut.selected<2)||(!dut.req_domain && dut.selected>=2))$fatal(1,"way partition violation");
  if(trap)$fatal(1,"CPU trapped pc=%h",dut.cpu.reg_pc);
  if(cycle%2000000==0)begin $display("PROGRESS mode=%0d cycle=%0d phase=%0d",MODE,cycle,phase);$fflush;end
 end
 always @(negedge clk)if(resetn)begin
  if(dut.perf_started && !measuring)begin
   measuring=1;bh=0;bm=0;be=0;bw=0;bs=0;bc=0;bt=dut.security_transitions;bf=dut.security_flushes;bfw=dut.security_flush_writebacks;
   initial_transitions=bt;initial_flushes=bf;initial_flush_wb=bfw;
   ah=dut.hits;am=dut.misses;ae=dut.evictions;aw=dut.writebacks;ast=dut.stall_cycles;start_level=dut.security_level;
  end
  if(measuring && !finished)begin
   if(dut.security_level==1)saw_alert=1;
   if(dut.security_level==2)saw_hardened=1;
   if(dut.security_level!=old_level || dut.security_partition!=old_partition)begin
    $fdisplay(e,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",dut.perf_cycles,requests,phase,old_level,dut.security_level,old_partition,dut.security_partition,dut.security_transitions);
   end
   if(dut.cr && dut.v && dut.cacheable)begin
    used_mode=dut.req_partition?2:(dut.req_random?1:0);
    mode_hits[used_mode]=mode_hits[used_mode]+dut.hits-ah;mode_misses[used_mode]=mode_misses[used_mode]+dut.misses-am;
    mode_evictions[used_mode]=mode_evictions[used_mode]+dut.evictions-ae;mode_wb[used_mode]=mode_wb[used_mode]+dut.writebacks-aw;
    mode_stalls[used_mode]=mode_stalls[used_mode]+dut.stall_cycles-ast;
    ah=dut.hits;am=dut.misses;ae=dut.evictions;aw=dut.writebacks;ast=dut.stall_cycles;
    requests=requests+1;in_interval=in_interval+1;
    if(in_interval==128)snapshot;
   end
   if(dut.perf_frozen)begin
    if(in_interval>0 || dut.perf_cycles!=bc)snapshot;
    finished=1;
   end
  end
  old_level=dut.security_level;old_partition=dut.security_partition;
  if(done)begin
   if(result!==0 || !finished)$fatal(1,"benchmark result failed");
   if(MODE==3 && (!saw_alert || !saw_hardened || dut.security_level!=0 || dut.security_partition))$fatal(1,"missing adaptive escalation/recovery");
   $fdisplay(ms,"mode,hits,misses,evictions,writebacks,stalls");
   for(j=0;j<3;j=j+1)$fdisplay(ms,"%0d,%0d,%0d,%0d,%0d,%0d",j,mode_hits[j],mode_misses[j],mode_evictions[j],mode_wb[j],mode_stalls[j]);
   $fdisplay(summary,"cycles,hits,misses,accesses,evictions,writebacks,stalls,transitions,flushes,flush_writebacks");
   $fdisplay(summary,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",dut.perf_cycles,dut.perf_hits,dut.perf_misses,requests,dut.perf_evictions,dut.perf_writebacks,dut.perf_stalls,bt-initial_transitions,bf-initial_flushes,bfw-initial_flush_wb);
   $fclose(f);$fclose(e);$fclose(ms);$fclose(summary);$display("PASS benchmark mode=%0d hits=%0d misses=%0d",MODE,bh,bm);$finish;
  end
  if(cycle>40000000)$fatal(1,"timeout");
 end
 initial begin
  f=$fopen("intervals.csv","w");e=$fopen("transitions.csv","w");ms=$fopen("mode_stats.csv","w");summary=$fopen("summary.csv","w");
  $fdisplay(f,"interval,phase,config,request_end,elapsed_cycles,mode_start,mode_end,partition,hits,misses,evictions,writebacks,stalls,transitions,flushes,cumulative_hits,cumulative_misses,flush_writebacks");
  $fdisplay(e,"cycle,request,phase,old_level,new_level,old_partition,new_partition,transition_count");
  for(j=0;j<3;j=j+1)begin mode_hits[j]=0;mode_misses[j]=0;mode_evictions[j]=0;mode_wb[j]=0;mode_stalls[j]=0;end
  repeat(5)@(negedge clk);resetn=1;
 end
endmodule
module tb_benchmark_dynamic_0;benchmark_dynamic #(.MODE(0)) test();endmodule
module tb_benchmark_dynamic_1;benchmark_dynamic #(.MODE(1)) test();endmodule
module tb_benchmark_dynamic_2;benchmark_dynamic #(.MODE(2)) test();endmodule
module tb_benchmark_dynamic_3;benchmark_dynamic #(.MODE(3)) test();endmodule

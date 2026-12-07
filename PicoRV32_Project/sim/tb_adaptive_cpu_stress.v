`timescale 1ns/1ps
// Executes generated RV32I instructions on PicoRV32; no forced memory bus.
module tb_adaptive_cpu_stress;
 reg clk=0,resetn=0;
 always #10 clk=~clk;
 wire trap,done;wire[31:0]result;
 soc_top #(.MEMORY_BYTES(131072),.SECURITY_MODE(3),.SEC_IDLE_CYCLES(4096)) dut(
 .clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result));
 integer cycle=0,phase=0,states,windows,accesses,summary;
 integer old_level=-1,old_partition=-1,max_level=0;
 reg saw_alert=0,saw_hardened=0,saw_partition=0,saw_frozen_hardened=0;
 reg[63:0]old_hits=0,old_misses=0;
 always @(posedge clk)if(resetn)begin
  cycle=cycle+1;
  if(dut.v && dut.io_ready && dut.ws==15 && dut.a==32'h10000004)phase=dut.wd;
  if(dut.v && (dut.cacheable?dut.cr:dut.io_ready))begin
   $fdisplay(accesses,"%0d,%0d,%0d,%0d,%08h,%01h,%0d,%0d",cycle,phase,dut.ins,dut.cacheable,dut.a,dut.ws,dut.hits-old_hits,dut.misses-old_misses);
   old_hits=dut.hits;old_misses=dut.misses;
  end
  if(dut.security_event && dut.perf_started && !dut.perf_frozen && dut.monitor.requests==127)
   $fdisplay(windows,"%0d,%0d,128,%0d,%0d,%0d",cycle,phase,dut.monitor.misses+dut.security_miss,dut.monitor.evictions+dut.security_evict,dut.monitor.bad_window);
  #1;
  if(dut.security_level>max_level)max_level=dut.security_level;
  if(dut.security_level==1)saw_alert=1;
  if(dut.security_level==2)saw_hardened=1;
  if(dut.security_partition)saw_partition=1;
  if(phase==3 && dut.perf_frozen && dut.security_level==2)saw_frozen_hardened=1;
  if(cycle%32==0 || dut.security_level!=old_level || dut.security_partition!=old_partition)
   $fdisplay(states,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",cycle,phase,dut.security_level,dut.security_random,dut.security_partition_requested,
   dut.security_partition,dut.hits,dut.misses,dut.evictions,dut.writebacks,dut.stall_cycles,dut.security_transitions,dut.security_flushes);
  old_level=dut.security_level;old_partition=dut.security_partition;
  if(trap)$fatal(1,"real CPU trapped at pc=%h",dut.cpu.reg_pc);
  if(done)begin
   if(result!==0 || !saw_alert || !saw_hardened || !saw_partition || !saw_frozen_hardened || dut.security_level!=0 || dut.security_partition)
    $fatal(1,"CPU stress did not exercise and recover: result=%h max=%0d final=%0d",result,max_level,dut.security_level);
   $fdisplay(summary,"cycles,total_execution_cycles,hits,misses,evictions,writebacks,stalls,transitions,flushes,max_level,final_level");
   $fdisplay(summary,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",dut.perf_cycles,cycle,dut.perf_hits,dut.perf_misses,dut.perf_evictions,dut.perf_writebacks,dut.perf_stalls,dut.security_transitions,dut.security_flushes,max_level,dut.security_level);
   $fclose(states);$fclose(windows);$fclose(accesses);$fclose(summary);
   $display("PASS real PicoRV32 firmware: Normal -> Alert -> Hardened -> Alert -> Normal, recovery AFTER measurement stop, memory self-check passed");$finish;
  end
 end
 initial begin
  states=$fopen("states.csv","w");windows=$fopen("windows.csv","w");accesses=$fopen("accesses.csv","w");summary=$fopen("summary.csv","w");
  $fdisplay(states,"cycle,phase,level,random,partition_requested,partition_actual,hits,misses,evictions,writebacks,stalls,transitions,flushes");
  $fdisplay(windows,"cycle,phase,accesses,misses,evictions,suspicious");
  $fdisplay(accesses,"cycle,phase,instruction,cacheable,address_hex,write_mask_hex,hit,miss");
  repeat(5)@(negedge clk);resetn=1;
 end
 initial begin #100000000;$fatal(1,"CPU stress timeout");end
endmodule

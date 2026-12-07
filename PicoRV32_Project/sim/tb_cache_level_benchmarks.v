`timescale 1ns/1ps
module cache_level_case #(parameter integer CONFIG=0);
 reg clk=0,resetn=0;always #10 clk=~clk;
 wire trap,done;wire [31:0] result;wire [63:0] hits,misses,evictions,writebacks,stalls,cycles;
 integer f,elapsed=0,max_level=0;
 soc_top #(.MEMORY_BYTES(131072),.SETS(16),.WAYS(4),.LINE_BYTES(16),.MEMORY_LATENCY(10),
 .SECURITY_MODE(CONFIG),.POLICY(CONFIG==2?2:0),.SEC_MONITOR_ALWAYS_ON(1)) dut(
 .clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result),.perf_hits(hits),.perf_misses(misses),
 .perf_evictions(evictions),.perf_writebacks(writebacks),.perf_stalls(stalls),.perf_cycles(cycles));
 always @(posedge clk)if(resetn)begin
  elapsed=elapsed+1;
  if(dut.security_level>max_level)max_level=dut.security_level;
  if(trap)$fatal(1,"CPU trapped");
  if(done)begin
   if(result!==0 || !dut.perf_frozen)$fatal(1,"benchmark result/markers failed");
   f=$fopen("metrics.csv","w");
   $fdisplay(f,"config,cycles,hits,misses,evictions,writebacks,stalls,transitions,suspicious_windows,flushes,flush_writebacks,max_level,final_level,checksum_hex");
   $fdisplay(f,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%08h",CONFIG,cycles,hits,misses,evictions,writebacks,stalls,dut.security_transitions,dut.security_suspicious_windows,dut.security_flushes,dut.security_flush_writebacks,max_level,dut.security_level,dut.workload_checksum);
   $fclose(f);$display("PASS config=%0d cycles=%0d hits=%0d misses=%0d",CONFIG,cycles,hits,misses);$finish;
  end
  if(elapsed>30000000)$fatal(1,"benchmark timeout");
 end
 initial begin repeat(5)@(negedge clk);resetn=1;end
endmodule
module tb_levels_0;cache_level_case #(.CONFIG(0)) test();endmodule
module tb_levels_1;cache_level_case #(.CONFIG(1)) test();endmodule
module tb_levels_2;cache_level_case #(.CONFIG(2)) test();endmodule
module tb_levels_3;cache_level_case #(.CONFIG(3)) test();endmodule

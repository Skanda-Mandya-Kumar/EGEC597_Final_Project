`timescale 1ns/1ps
module tb_repeat_cpu;
 reg clk=0,resetn=0;
 always #5 clk=~clk;
 wire cpu_resetn,done,trap;wire [31:0] run_id,result;
 benchmark_repeat #(.ENABLE(1),.HOLD_CYCLES(12),.RESET_CYCLES(3)) repeat_control(
 .clk(clk),.resetn(resetn),.done(done),.trap(trap),.cpu_resetn(cpu_resetn),.run_id(run_id));
 soc_top #(.MEMORY_BYTES(512),.SETS(2),.RESTORE_MEMORY(1),.MEMORY_LATENCY(2)) dut(
 .clk(clk),.resetn(cpu_resetn),.done(done),.trap(trap),.result(result));
 integer count=0;reg [31:0] previous=32'hffffffff;
 always @(posedge clk) if(resetn && cpu_resetn && done && previous!=run_id)begin
  if(result!==12 || trap)$fatal(1,"repeat CPU result mismatch");
  previous=run_id;count=count+1;
  if(count==3)begin $display("PASS three distinct PicoRV32 executions with memory restoration and run IDs");$finish;end
 end
 initial begin repeat(5)@(negedge clk);resetn=1;end
 initial begin #500000;$fatal(1,"repeat CPU timeout");end
endmodule

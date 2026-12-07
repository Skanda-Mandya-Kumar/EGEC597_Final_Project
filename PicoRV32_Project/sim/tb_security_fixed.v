`timescale 1ns/1ps
module tb_security_fixed;
 reg clk=0,resetn=0;
 always #5 clk=~clk;
 wire [3:0] random_flags,partition_flags;
 genvar m;
 generate for(m=0;m<4;m=m+1) begin:modes
  cache_security_monitor #(.MODE(m)) dut(.clk(clk),.resetn(resetn),.enable(1'b1),.activity(1'b0),
  .event_valid(1'b0),.event_miss(1'b0),.event_evict(1'b0),
  .random_enable(random_flags[m]),.partition_enable(partition_flags[m]));
 end endgenerate
 initial begin
  repeat(3) @(negedge clk);resetn=1;
  repeat(20) @(negedge clk);
  if(random_flags!==4'b0010 || partition_flags!==4'b0100) $fatal(1,"fixed modes failed");
  $display("PASS baseline and both always-on defenses without traffic");$finish;
 end
endmodule

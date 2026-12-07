`timescale 1ns/1ps
module tb_cache_soc;
 reg clk=0,resetn=0; wire trap,done; wire [31:0] result;
 always #5 clk=~clk;
 cache_soc_top dut(.clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result));
 initial begin
  repeat(10) @(negedge clk); resetn=1;
  repeat(10000) begin
   @(negedge clk);
   if(trap) begin $display("FAIL: test stopped"); $display("CPU trapped"); $finish; end
   if(done) begin
    if(result!==12) begin $display("FAIL: test stopped"); $display("CPU result incorrect"); $finish; end
    $display("PASS: cached PicoRV32 result=%0d hits=%0d misses=%0d",result,dut.hits,dut.misses);
    $finish;
   end
  end
  begin $display("FAIL: test stopped"); $display("CPU timeout"); $finish; end
 end
endmodule

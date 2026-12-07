`timescale 1ns/1ps
module tb_repeat_memory;
 reg clk=0,resetn=0,valid=0;
 reg [31:0] addr=0,wdata=0;reg [3:0] ws=0;
 wire ready;wire [31:0] rd;
 always #5 clk=~clk;
 backing_memory #(.WORDS(16),.LATENCY(2),.RESTORE_ON_RESET(1)) dut(
 .clk(clk),.resetn(resetn),.valid(valid),.addr(addr),.wdata(wdata),.wstrb(ws),.ready(ready),.rdata(rd));
 task access;
 input write;input [31:0] expected;
 begin
  @(negedge clk);valid=1;addr=20;ws=write?15:0;wdata=32'h12345678;
  wait(ready);#1;if(!write && rd!==expected)$fatal(1,"restore/read mismatch %h",rd);
  @(posedge clk);#1;
  @(negedge clk);valid=0;repeat(2)@(negedge clk);
 end endtask
 initial begin
  repeat(3)@(negedge clk);resetn=1;
  access(0,5);access(1,0);access(0,32'h12345678);
  @(negedge clk);valid=1;addr=20;ws=4'b0101;wdata=32'haabbccdd;
  wait(ready);@(posedge clk);#1;@(negedge clk);valid=0;
  repeat(2)@(negedge clk);access(0,32'h12bb56dd);
  @(negedge clk);resetn=0;repeat(3)@(negedge clk);resetn=1;
  access(0,5);
  if(dut.memory[15]!==15)$fatal(1,"last word not restored");
  $display("PASS pristine memory restore, writes, reset, last-word boundary");$finish;
 end
 initial begin #100000;$fatal(1,"restore timeout");end
endmodule

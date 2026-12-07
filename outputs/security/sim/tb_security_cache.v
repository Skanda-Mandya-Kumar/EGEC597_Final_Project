`timescale 1ns/1ps
// Directed native-bus tests: bypass the CPU only in this testbench.
module tb_security_cache;
 reg clk=0,resetn=0,request=0;
 reg [31:0] address=0,wdata=0;
 reg [3:0] strobes=0;
 reg partition_request=0;
 reg random_choice=0;
 always #5 clk=~clk;
 wire [31:0] result;wire done,trap;
 soc_top #(.SETS(1),.WAYS(4),.MEMORY_BYTES(131072),.MEMORY_LATENCY(2),.SECURITY_MODE(3)) dut(
 .clk(clk),.resetn(resetn),.result(result),.done(done),.trap(trap));
 task transact;
 input [31:0] addr,write_data;
 input [3:0] mask;
 input check_read;
 input [31:0] expected;
 begin
  @(negedge clk);address=addr;wdata=write_data;strobes=mask;request=1;
  wait(dut.cr);#1;
  if(check_read && dut.rd!==expected) $fatal(1,"data mismatch at %h: got %h expected %h",addr,dut.rd,expected);
  if(dut.req_partition && ((addr[16] && dut.selected<2) || (!addr[16] && dut.selected>=2)))
   $fatal(1,"request escaped partition");
  @(negedge clk);request=0;
  repeat(2) @(negedge clk);
 end
 endtask
 task switch_partition;
 input enabled;
 begin
  @(negedge clk);partition_request=enabled;
  wait(dut.security_partition==enabled && dut.state==0);
  @(negedge clk);
 end
 endtask
 integer i;
 initial begin
  force dut.v=request;force dut.a=address;force dut.wd=wdata;force dut.ws=strobes;force dut.ins=1'b0;
  force dut.security_partition_requested=partition_request;
  force dut.security_random=random_choice;
  repeat(4) @(negedge clk);resetn=1;
  transact(32'h100,32'h12345678,15,0,0);
  transact(32'h10100,32'h89abcdef,15,0,0);
  switch_partition(1);
  if(dut.ram.memory[64]!==32'h12345678 || dut.ram.memory[16448]!==32'h89abcdef)
   $fatal(1,"enable flush lost dirty data");
  transact(32'h100,0,0,1,32'h12345678);
  transact(32'h10100,0,0,1,32'h89abcdef);
  random_choice=1;
  // Evict within both two-way domains; check hit AND miss paths obey bounds.
  for(i=0;i<6;i=i+1) begin
   transact(32'h200+i*16,32'ha0000000+i,15,0,0);
   transact(32'h10200+i*16,32'hb0000000+i,15,0,0);
  end
  switch_partition(0);
  for(i=0;i<6;i=i+1) begin
   transact(32'h200+i*16,0,0,1,32'ha0000000+i);
   transact(32'h10200+i*16,0,0,1,32'hb0000000+i);
  end
  if(dut.security_flushes!=2 || dut.security_flush_writebacks<2) $fatal(1,"flush accounting failed");
  $display("PASS cache partitions, dirty flush on enable/disable, eviction readback");$finish;
 end
 initial begin #500000;$fatal(1,"cache timeout");end
endmodule

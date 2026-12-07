`timescale 1ns/1ps
module tb_security_adaptive;
 reg clk=0,resetn=0,request=0;
 reg [31:0] address=0;
 always #5 clk=~clk;
 wire [31:0] result;wire done,trap;
 soc_top #(.SETS(1),.WAYS(4),.MEMORY_BYTES(131072),.MEMORY_LATENCY(2),.SECURITY_MODE(3),
 .SEC_WINDOW(4),.SEC_MISS_LIMIT(3),.SEC_EVICT_LIMIT(2),.SEC_QUIET_WINDOWS(2)) dut(
 .clk(clk),.resetn(resetn),.result(result),.done(done),.trap(trap));
 reg saw_alert=0,saw_hardened=0;
 always @(posedge clk) if(resetn) begin
  if(dut.security_level==1) saw_alert<=1;
  if(dut.security_level==2 && dut.security_partition) saw_hardened<=1;
 end
 task read_word;
 input [31:0] addr;
 begin
  @(negedge clk);address=addr;request=1;
  wait(dut.cr);#1;
  if(dut.rd!==(addr/4)) $fatal(1,"adaptive read mismatch");
  @(negedge clk);request=0;repeat(2) @(negedge clk);
 end
 endtask
 integer i;
 initial begin
  force dut.v=request;force dut.a=address;force dut.wd=32'b0;force dut.ws=4'b0;force dut.ins=1'b0;
  force dut.perf_started=1'b1;
  repeat(4) @(negedge clk);resetn=1;
  for(i=0;i<40;i=i+1) read_word(32'h1000+i*16);
  if(!saw_alert || !saw_hardened) $fatal(1,"adaptive escalation missing");
  for(i=0;i<40;i=i+1) read_word(32'h2000);
  if(dut.security_level!=0 || dut.security_partition || dut.security_flushes!=2)
   $fatal(1,"adaptive recovery missing");
  $display("PASS integrated pressure -> Alert -> Hardened -> Alert -> Normal with two safe flushes");$finish;
 end
 initial begin #500000;$fatal(1,"adaptive timeout");end
endmodule

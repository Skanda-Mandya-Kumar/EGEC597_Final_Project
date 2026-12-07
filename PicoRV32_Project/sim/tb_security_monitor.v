`timescale 1ns/1ps
module tb_security_monitor;
 reg clk=0,resetn=0,valid=0,miss=0,evict=0;
 always #5 clk=~clk;
 wire [1:0] level;
 wire random_on,partition_on;
 wire [31:0] transitions,bad;
 cache_security_monitor #(.WINDOW(4),.MISS_LIMIT(3),.EVICT_LIMIT(2),.QUIET_WINDOWS(2)) dut(
 .clk(clk),.resetn(resetn),.enable(1'b1),.activity(valid),.event_valid(valid),.event_miss(miss),.event_evict(evict),
 .level(level),.random_enable(random_on),.partition_enable(partition_on),
 .transitions(transitions),.suspicious_windows(bad));
 task window;
 input pressure;
 integer i;
 begin
  for(i=0;i<4;i=i+1) begin
   @(negedge clk);valid=1;miss=pressure;evict=pressure;
  end
  @(negedge clk);valid=0;miss=0;evict=0;
 end
 endtask
 initial begin
  repeat(3) @(negedge clk);resetn=1;
  window(1);
  if(level!=1 || !random_on || partition_on) $fatal(1,"Alert failed");
  window(1);
  if(level!=2 || !random_on || !partition_on) $fatal(1,"Hardened failed");
  window(0);if(level!=2) $fatal(1,"Cooldown too fast");
  window(0);if(level!=1 || partition_on) $fatal(1,"Hardened recovery failed");
  window(0);window(0);
  if(level!=0 || random_on || partition_on || transitions!=4 || bad!=2) $fatal(1,"Normal recovery failed");
  $display("PASS monitor escalation, hysteresis, recovery, counters");$finish;
 end
 initial begin #10000;$fatal(1,"timeout");end
endmodule

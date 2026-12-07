`timescale 1ns/1ps
module tb_monitor_boundaries;
 reg clk=0,resetn=0,enable=1,activity=0,valid=0,miss=0,evict=0;
 always #10 clk=~clk;
 wire[1:0]level;wire random_on,partition_on;
 cache_security_monitor #(.WINDOW(128),.MISS_LIMIT(64),.EVICT_LIMIT(16),.QUIET_WINDOWS(3),.IDLE_CYCLES(64)) dut(
 .clk(clk),.resetn(resetn),.enable(enable),.activity(activity),.event_valid(valid),.event_miss(miss),.event_evict(evict),
 .level(level),.random_enable(random_on),.partition_enable(partition_on));
 task window;
 input integer nm,ne;
 integer i;
 begin
  for(i=0;i<128;i=i+1)begin @(negedge clk);valid=1;activity=1;miss=i<nm;evict=i<ne;end
  @(negedge clk);valid=0;activity=0;miss=0;evict=0;
 end endtask
 initial begin
  repeat(4)@(negedge clk);resetn=1;
  window(63,16);if(level!=0)$fatal(1,"below miss limit triggered");
  window(64,15);if(level!=0)$fatal(1,"below eviction limit triggered");
  window(64,16);if(level!=1)$fatal(1,"exact threshold failed Alert");
  window(128,128);if(level!=2)$fatal(1,"persistent pressure failed Hardened");
  enable=0;repeat(150)@(negedge clk);if(level!=2)$fatal(1,"paused monitor changed state");
  enable=1;activity=1;repeat(150)@(negedge clk);if(level!=2)$fatal(1,"busy memory mistaken for idle");
  activity=0;repeat(65)@(negedge clk);if(level!=1)$fatal(1,"idle failed Hardened to Alert");
  repeat(65)@(negedge clk);if(level!=0)$fatal(1,"idle failed Alert to Normal");
  $display("PASS exact thresholds, paused monitoring, busy request guard, and idle recovery");$finish;
 end
 initial begin #100000;$fatal(1,"boundary timeout");end
endmodule

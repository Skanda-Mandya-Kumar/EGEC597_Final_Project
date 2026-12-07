`timescale 1ns/1ps
// Heuristic pressure detector, not an attack classifier. No division or extra RAM.
module cache_security_monitor #(
 parameter integer MODE=3, WINDOW=128, MISS_LIMIT=64, EVICT_LIMIT=16,
 parameter integer QUIET_WINDOWS=3, IDLE_CYCLES=0
)(input wire clk,resetn,enable,activity,event_valid,event_miss,event_evict,
 output reg [1:0] level,output wire random_enable,partition_enable,
 output reg [31:0] transitions,suspicious_windows);
 // MODE: 0 baseline, 1 always random, 2 always partitioned, 3 adaptive.
 function integer bits_for;
 input integer n;
 begin bits_for=0;while(n>0) begin bits_for=bits_for+1;n=n>>1;end
 if(bits_for==0)bits_for=1;end
 endfunction
 localparam COUNT_BITS=bits_for(WINDOW),QUIET_BITS=bits_for(QUIET_WINDOWS);
 reg [COUNT_BITS-1:0] requests,misses,evictions;
 reg [QUIET_BITS-1:0] quiet;
 localparam IDLE_BITS=bits_for(IDLE_CYCLES-1);
 reg [IDLE_BITS-1:0] idle_count;
 wire bad_window=(misses+event_miss>=MISS_LIMIT) &&
                 (evictions+event_evict>=EVICT_LIMIT);
 assign random_enable=(MODE==1) || (MODE==3 && level!=0);
 assign partition_enable=(MODE==2) || (MODE==3 && level==2);
 always @(posedge clk) begin
  if(!resetn) begin
   level<=0;requests<=0;misses<=0;evictions<=0;quiet<=0;
   transitions<=0;suspicious_windows<=0;idle_count<=0;
  end else if(enable && event_valid) begin
   idle_count<=0;
   if(requests==WINDOW-1) begin
    requests<=0;misses<=0;evictions<=0;
    if(bad_window) suspicious_windows<=suspicious_windows+1;
    if(MODE==3) begin
     if(bad_window) begin
      quiet<=0;
      if(level<2) begin level<=level+1;transitions<=transitions+1;end
     end else if(quiet==QUIET_WINDOWS-1) begin
      quiet<=0;
      if(level!=0) begin level<=level-1;transitions<=transitions+1;end
     end else quiet<=quiet+1;
    end
   end else begin
    requests<=requests+1;misses<=misses+event_miss;evictions<=evictions+event_evict;
   end
  end else if(enable) begin
   // An outstanding request or partition flush is activity, even with no
   // completed lookup. A slow backing memory must not look like idle time.
   if(activity)idle_count<=0;
   else if(MODE==3 && IDLE_CYCLES>0)begin
    if(idle_count==IDLE_CYCLES-1)begin
     idle_count<=0;requests<=0;misses<=0;evictions<=0;quiet<=0;
     if(level!=0)begin level<=level-1;transitions<=transitions+1;end
    end else idle_count<=idle_count+1;
   end
  end
 end
 // synthesis translate_off
 initial if(MODE<0 || MODE>3 || WINDOW<1 || MISS_LIMIT<1 || MISS_LIMIT>WINDOW ||
 EVICT_LIMIT<1 || EVICT_LIMIT>WINDOW || QUIET_WINDOWS<1 || IDLE_CYCLES<0) begin
  $display("FAIL: invalid monitor parameters");$finish;
 end
 // synthesis translate_on
endmodule

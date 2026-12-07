`timescale 1ns/1ps
// Synthesizable native-bus master. No forced security signals or simulation tasks.
module cache_board_stimulus #(parameter integer CLOCK_HZ=50000000,PRESSURE_GAP=CLOCK_HZ/100)(
 input wire clk,resetn,ready,input wire [31:0] rdata,input wire [1:0] level,input wire partition,
 output reg valid,output reg [31:0] addr,wdata,output reg [3:0] wstrb,
 output reg [2:0] phase,output reg [31:0] epoch,output reg failed);
 reg [31:0] timer,rng,delay_count;
 reg gap;
 reg pending_readback,checking_readback;
 reg [31:0] expected_word,expected_mask;
 wire [31:0] next_rng={rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
 // Phase 0: start counters; 1: locality; 2: pressure; 3: quiet recovery;
 // 4: pressure again; 5: true idle recovery. Repeat without resetting PRNG.
 always @(posedge clk) begin
  if(!resetn) begin
   valid<=0;addr<=0;wdata<=0;wstrb<=0;phase<=0;epoch<=0;
   timer<=0;rng<=32'h8d127ab3;gap<=0;failed<=0;delay_count<=0;
   pending_readback<=0;checking_readback<=0;expected_word<=0;expected_mask<=0;
  end else begin
   rng<=next_rng;
   if(phase!=0) begin
    if(timer==6*CLOCK_HZ-1) begin
     timer<=0;
     if(phase==2 || phase==4) begin
      if(level!=2 || !partition)failed<=1;
     end
     if(phase==3 || phase==5) begin
      if(level!=0 || partition)failed<=1;
     end
     if(phase==5)begin phase<=1;epoch<=epoch+1;end
     else phase<=phase+1;
    end else timer<=timer+1;
   end
   // Keep every request stable until ready, then insert a full low-valid cycle.
   if(valid) begin
    if(ready)begin
     valid<=0;gap<=1;if(phase==0)phase<=1;
     if(checking_readback)begin
      if(((rdata ^ expected_word) & expected_mask)!=0)failed<=1;
      checking_readback<=0;
     end
     if(addr<131072 && wstrb!=0)begin
      pending_readback<=1;expected_word<=wdata;
      expected_mask<={{8{wstrb[3]}},{8{wstrb[2]}},{8{wstrb[1]}},{8{wstrb[0]}}};
     end
     if(phase==2 || phase==4)delay_count<=PRESSURE_GAP;
    end
   end else if(gap)gap<=0;
   else if(delay_count!=0)delay_count<=delay_count-1;
   else if(pending_readback)begin
    // Observe real data so synthesis retains the cache and backing RAM.
    // Verify the bytes just written before selecting another random address.
    pending_readback<=0;checking_readback<=1;valid<=1;wstrb<=0;
   end
   else if(phase!=5)begin
    valid<=1;wdata<=rng;
    if(phase==0)begin addr<=32'h10000008;wdata<=1;wstrb<=15;end
    else if(phase==2 || phase==4)begin
     // 32 tags, one set, both address domains: all addresses within 128 KiB.
     addr<=32'h2000+{15'd0,rng[8],16'd0}+{19'd0,rng[4:0],8'd0}+{28'd0,rng[6:5],2'd0};
     wstrb<=rng[10:9]==0 ? (rng[11]?4'hf:4'h5):4'h0;
    end else begin
     // Eight resident lines across eight sets: high locality even partitioned.
     addr<=32'h8000+{25'd0,rng[2:0],4'd0}+{28'd0,rng[4:3],2'd0};
     wstrb<=rng[8:6]==0 ? 4'hf:4'h0;
    end
   end
  end
 end
endmodule

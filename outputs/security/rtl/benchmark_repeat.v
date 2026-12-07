`timescale 1ns/1ps
// Experiment harness: hold each completed result long enough for UART to report it.
module benchmark_repeat #(
 parameter integer ENABLE=0,HOLD_CYCLES=100000000,RESET_CYCLES=8
)(input wire clk,resetn,done,trap,output wire cpu_resetn,output reg [31:0] run_id);
 reg [31:0] hold_count;
 reg [7:0] reset_count;
 assign cpu_resetn=resetn && reset_count==0;
 always @(posedge clk) begin
  if(!resetn) begin hold_count<=0;reset_count<=0;run_id<=0;end
  else if(ENABLE) begin
   if(reset_count!=0) reset_count<=reset_count-1;
   else if(done || trap) begin
    if(hold_count==HOLD_CYCLES-1) begin
     hold_count<=0;reset_count<=RESET_CYCLES;run_id<=run_id+1;
    end else hold_count<=hold_count+1;
   end else hold_count<=0;
  end
 end
 // synthesis translate_off
 initial if(HOLD_CYCLES<1 || RESET_CYCLES<1 || RESET_CYCLES>255) $fatal(1,"Invalid repeat parameters");
 // synthesis translate_on
endmodule

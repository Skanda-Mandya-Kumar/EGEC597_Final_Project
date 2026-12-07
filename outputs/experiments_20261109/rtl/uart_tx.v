`timescale 1ns/1ps
module uart_tx #(parameter integer CLOCK_HZ=50000000,BAUD=115200)(
 input wire clk,resetn,start,input wire [7:0] data,
 output reg tx,output reg busy);
 localparam integer TICKS=(CLOCK_HZ+BAUD/2)/BAUD;
 reg [31:0] timer;
 reg [3:0] bitno;
 reg [9:0] frame;
 always @(posedge clk) begin
  if(!resetn) begin tx<=1;busy<=0;timer<=0;bitno<=0;frame<=10'h3ff;end
  else if(!busy) begin
   tx<=1;
   if(start) begin frame<={1'b1,data,1'b0};tx<=0;busy<=1;timer<=TICKS-1;bitno<=0;end
  end else if(timer!=0) timer<=timer-1;
  else if(bitno==9) begin busy<=0;tx<=1;end
  else begin bitno<=bitno+1;frame<={1'b1,frame[9:1]};tx<=frame[1];timer<=TICKS-1;end
 end
endmodule

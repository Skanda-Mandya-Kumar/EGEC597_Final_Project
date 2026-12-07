`timescale 1ns/1ps
module backing_memory #(
 parameter integer WORDS=4096, LATENCY=10, BOOT=0,
 parameter INIT_FILE=""
)(input wire clk,resetn,valid,
 input wire [31:0] addr,wdata,input wire [3:0] wstrb,
 output wire ready,output reg [31:0] rdata);
 // Clocked read and byte writes permit block-RAM inference.
 (* ram_style="block" *) reg [31:0] memory[0:WORDS-1];
 localparam EFFECTIVE_LATENCY=LATENCY<2 ? 2:LATENCY;
 integer elapsed,i,b;
 // synthesis translate_off
 reg [4095:0] firmware_path;
 integer firmware_handle;
 // synthesis translate_on
 assign ready=resetn && valid && elapsed==EFFECTIVE_LATENCY-1;
 initial begin
  if(INIT_FILE!="") $readmemh(INIT_FILE,memory);
  else begin
   for(i=0;i<WORDS;i=i+1)memory[i]=i;
   if(BOOT)begin
    memory[0]=32'h00500093;memory[1]=32'h00700113;
    memory[2]=32'h002081b3;memory[3]=32'h10302023;
    memory[4]=32'h10002203;memory[5]=32'h100002b7;
    memory[6]=32'h0042a023;memory[7]=32'h0000006f;
   end
  end
  // Optional simulation override; hardware uses INIT_FILE above.
  // synthesis translate_off
  if(LATENCY<1)begin $display("FAIL: invalid memory latency");$finish;end
  if($value$plusargs("FIRMWARE=%s",firmware_path))begin
   firmware_handle=$fopen(firmware_path,"r");
   if(firmware_handle==0)begin $display("FAIL: firmware file missing");$finish;end
   $fclose(firmware_handle);$readmemh(firmware_path,memory);
  end
  // synthesis translate_on
 end
 // No reset on RAM storage or read register, preserving BRAM inference.
 always @(posedge clk)if(valid && elapsed==0)rdata<=memory[addr/4];
 always @(posedge clk)if(ready)begin
  for(b=0;b<4;b=b+1)if(wstrb[b])memory[addr/4][b*8+:8]<=wdata[b*8+:8];
 end
 always @(posedge clk)begin
  if(!resetn || !valid || ready)elapsed<=0;
  else elapsed<=elapsed+1;
 end
endmodule

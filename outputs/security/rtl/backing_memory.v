`timescale 1ns/1ps
module backing_memory #(
 parameter integer WORDS=4096, LATENCY=10, BOOT=0, RESTORE_ON_RESET=0,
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
 function integer address_bits;
 input integer n;
 begin address_bits=0;while(n>1)begin address_bits=address_bits+1;n=(n+1)/2;end
 if(address_bits==0)address_bits=1;end
 endfunction
 localparam INDEX_BITS=address_bits(WORDS);
 reg [INDEX_BITS-1:0] restore_index;
 reg restoring,restore_phase;
 wire [31:0] restore_word;
 generate if(RESTORE_ON_RESET) begin:initial_image
  (* rom_style="block" *) reg [31:0] image[0:WORDS-1];
  reg [31:0] rom_data;
  integer j;
  // synthesis translate_off
  reg [4095:0] override_path;
  // synthesis translate_on
  initial begin
   if(INIT_FILE!="") $readmemh(INIT_FILE,image);
   else begin
    for(j=0;j<WORDS;j=j+1)image[j]=j;
    if(BOOT)begin
     image[0]=32'h00500093;image[1]=32'h00700113;image[2]=32'h002081b3;image[3]=32'h10302023;
     image[4]=32'h10002203;image[5]=32'h100002b7;image[6]=32'h0042a023;image[7]=32'h0000006f;
    end
   end
   // synthesis translate_off
   if($value$plusargs("FIRMWARE=%s",override_path))$readmemh(override_path,image);
   // synthesis translate_on
  end
  // Synchronous ROM read preserves block-ROM inference.
  always @(posedge clk) if(restoring)rom_data<=image[restore_index];
  assign restore_word=rom_data;
 end else begin:no_restore
  assign restore_word=0;
 end endgenerate
 always @(posedge clk) begin
  if(!resetn)begin restoring<=RESTORE_ON_RESET;restore_index<=0;restore_phase<=0;end
  else if(restoring)begin
   if(!restore_phase)restore_phase<=1;
   else begin
    restore_phase<=0;
    if(restore_index==WORDS-1)restoring<=0;
    else restore_index<=restore_index+1;
   end
  end
 end
 assign ready=resetn && !restoring && valid && elapsed==EFFECTIVE_LATENCY-1;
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
 // One physical write port. Mux BEFORE indexing the array, rather than
 // describing separate restore/CPU write addresses inside the RAM process.
 wire restore_write=RESTORE_ON_RESET && resetn && restoring && restore_phase;
 wire [INDEX_BITS-1:0] cpu_word_address=addr[INDEX_BITS+1:2];
 wire [INDEX_BITS-1:0] write_address=restore_write ? restore_index : cpu_word_address;
 wire [31:0] write_data=restore_write ? restore_word : wdata;
 wire [3:0] write_enable=restore_write ? 4'b1111 : (ready ? wstrb : 4'b0000);
 // Synchronous read and four byte enables, with no reset on RAM/data output.
 always @(posedge clk)if(valid && !restoring && elapsed==0)rdata<=memory[cpu_word_address];
 always @(posedge clk)begin
  for(b=0;b<4;b=b+1)
   if(write_enable[b])memory[write_address][b*8+:8]<=write_data[b*8+:8];
 end
 always @(posedge clk)begin
  if(!resetn || restoring || !valid || ready)elapsed<=0;
  else elapsed<=elapsed+1;
 end
endmodule

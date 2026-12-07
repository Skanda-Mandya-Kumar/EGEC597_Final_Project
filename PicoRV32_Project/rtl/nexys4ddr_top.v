`timescale 1ns / 1ps
module nexys4ddr_top #(parameter integer WORKLOAD_ID=0,MEMORY_BYTES=16384, parameter FIRMWARE_FILE="")(input wire CLK100MHZ, input wire CPU_RESETN, output wire [7:0] LED);
(* ASYNC_REG = "TRUE" *) reg [3:0] reset_pipe = 4'b0000;
always @(posedge CLK100MHZ or negedge CPU_RESETN)
 if (!CPU_RESETN) reset_pipe <= 4'b0000;
 else reset_pipe <= {reset_pipe[2:0], 1'b1};
wire [31:0] result;
wire done, trap;
soc_top #(.MEMORY_BYTES(MEMORY_BYTES),.FIRMWARE_FILE(FIRMWARE_FILE)) system(.clk(CLK100MHZ), .resetn(reset_pipe[3]), .trap(trap), .result(result), .done(done));
generate if(WORKLOAD_ID==0)begin: demo_leds
 assign LED[3:0]=result[3:0];assign LED[4]=done;assign LED[5]=trap;
 assign LED[6]=done && result==32'd12;assign LED[7]=0;
end else begin: workload_leds
 assign LED[0]=done && result==0;
 assign LED[1]=done && result!=0;
 assign LED[2]=trap;
 assign LED[3]=reset_pipe[3] && !done && !trap;
 assign LED[7:4]=WORKLOAD_ID;
end endgenerate
endmodule

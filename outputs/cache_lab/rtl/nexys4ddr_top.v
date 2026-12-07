`timescale 1ns / 1ps
module nexys4ddr_top(input wire CLK100MHZ, input wire CPU_RESETN, output wire [7:0] LED);
(* ASYNC_REG = "TRUE" *) reg [3:0] reset_pipe = 4'b0000;
always @(posedge CLK100MHZ or negedge CPU_RESETN)
 if (!CPU_RESETN) reset_pipe <= 4'b0000;
 else reset_pipe <= {reset_pipe[2:0], 1'b1};
wire [31:0] result;
wire done, trap;
cache_soc_top system(.clk(CLK100MHZ), .resetn(reset_pipe[3]), .trap(trap), .result(result), .done(done));
assign LED[3:0] = result[3:0];
assign LED[4] = done;
assign LED[5] = trap;
assign LED[6] = done && (result == 32'd12);
assign LED[7] = 1'b0;
endmodule


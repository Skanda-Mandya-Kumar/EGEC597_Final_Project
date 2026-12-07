`timescale 1ns/1ps
module nexys4ddr_uart_top #(
 parameter integer WORKLOAD_ID=1,SETS=16,WAYS=4,LINE_BYTES=16,POLICY=0,MEMORY_LATENCY=10,
 parameter FIRMWARE_FILE=""
)(input wire CLK100MHZ,CPU_RESETN,output wire [7:0] LED,output wire UART_TX);
 wire clk,locked;
 clk_50m clock_generator(.clk_in1(CLK100MHZ),.reset(!CPU_RESETN),.clk_out1(clk),.locked(locked));
 wire reset_request=CPU_RESETN && locked;
 (* ASYNC_REG="TRUE" *) reg [3:0] reset_pipe=0;
 always @(posedge clk or negedge reset_request)
  if(!reset_request) reset_pipe<=0;else reset_pipe<={reset_pipe[2:0],1'b1};
 wire resetn=reset_pipe[3];
 wire trap,done,started,frozen;
 wire [31:0] result;
 wire [63:0] hits,misses,evictions,writebacks,stalls,cycles;
 soc_top #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY),
 .MEMORY_LATENCY(MEMORY_LATENCY),.MEMORY_BYTES(131072),.FIRMWARE_FILE(FIRMWARE_FILE)) system(
 .clk(clk),.resetn(resetn),.trap(trap),.result(result),.done(done),
 .perf_hits(hits),.perf_misses(misses),.perf_evictions(evictions),.perf_writebacks(writebacks),
 .perf_stalls(stalls),.perf_cycles(cycles),.perf_started(started),.perf_frozen(frozen));
 wire [7:0] status={2'b00,(done && result!=0),(done && result==0),frozen,started,trap,done};
 uart_metrics #(.WORKLOAD_ID(WORKLOAD_ID)) reporter(.clk(clk),.resetn(resetn),.status(status),
 .cycles(cycles),.hits(hits),.misses(misses),.evictions(evictions),.writebacks(writebacks),.stalls(stalls),.tx(UART_TX));
 assign LED[0]=done && result==0;
 assign LED[1]=done && result!=0;
 assign LED[2]=trap;
 assign LED[3]=resetn && !done && !trap;
 assign LED[7:4]=WORKLOAD_ID;
endmodule

`timescale 1ns/1ps
module nexys4ddr_uart_top #(
 parameter integer WORKLOAD_ID=1,SETS=16,WAYS=4,LINE_BYTES=16,POLICY=0,MEMORY_LATENCY=10,
 parameter integer SECURITY_MODE=3,DOMAIN_BIT=16,PARTITION_WAYS=WAYS/2,
 parameter integer SEC_WINDOW=128,SEC_MISS_LIMIT=64,SEC_EVICT_LIMIT=16,SEC_QUIET_WINDOWS=3,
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
 wire [31:0] sec_transitions,sec_suspicious,sec_flushes,sec_flush_wb;
 wire [1:0] sec_level;wire sec_random,sec_partition,sec_requested;
 wire [31:0] result;
 wire [63:0] hits,misses,evictions,writebacks,stalls,cycles;
 soc_top #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY),
 .SECURITY_MODE(SECURITY_MODE),.DOMAIN_BIT(DOMAIN_BIT),.PARTITION_WAYS(PARTITION_WAYS),
 .SEC_WINDOW(SEC_WINDOW),.SEC_MISS_LIMIT(SEC_MISS_LIMIT),.SEC_EVICT_LIMIT(SEC_EVICT_LIMIT),.SEC_QUIET_WINDOWS(SEC_QUIET_WINDOWS),
 .MEMORY_LATENCY(MEMORY_LATENCY),.MEMORY_BYTES(131072),.FIRMWARE_FILE(FIRMWARE_FILE)) system(
 .clk(clk),.resetn(resetn),.trap(trap),.result(result),.done(done),
 .security_transitions(sec_transitions),.security_suspicious_windows(sec_suspicious),.security_flushes(sec_flushes),.security_flush_writebacks(sec_flush_wb),
 .security_level(sec_level),.security_random(sec_random),.security_partition(sec_partition),.security_partition_requested(sec_requested),
 .perf_hits(hits),.perf_misses(misses),.perf_evictions(evictions),.perf_writebacks(writebacks),
 .perf_stalls(stalls),.perf_cycles(cycles),.perf_started(started),.perf_frozen(frozen));
 wire [7:0] status={sec_partition,sec_random,(done && result!=0),(done && result==0),frozen,started,trap,done};
 uart_metrics #(.WORKLOAD_ID(WORKLOAD_ID),.SECURITY_REPORT(1)) reporter(.clk(clk),.resetn(resetn),.status(status),
 .transitions(sec_transitions),.suspicious_windows(sec_suspicious),.flushes(sec_flushes),.flush_writebacks(sec_flush_wb),
 .cycles(cycles),.hits(hits),.misses(misses),.evictions(evictions),.writebacks(writebacks),.stalls(stalls),.tx(UART_TX));
 assign LED[0]=done && result==0;
 assign LED[1]=done && result!=0;
 assign LED[2]=trap;
 assign LED[3]=resetn && !done && !trap;
 assign LED[7:4]={sec_partition,sec_random,sec_level};
endmodule

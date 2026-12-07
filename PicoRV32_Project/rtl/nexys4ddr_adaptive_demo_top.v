`timescale 1ns/1ps
module nexys4ddr_adaptive_demo_top(
 input wire CLK100MHZ,CPU_RESETN,output wire [7:0] LED,output wire UART_TX);
 wire clk,locked;
 clk_50m clock_generator(.clk_in1(CLK100MHZ),.reset(!CPU_RESETN),.clk_out1(clk),.locked(locked));
 wire reset_request=CPU_RESETN && locked;
 (* ASYNC_REG="TRUE" *) reg [1:0] reset_async=0;
 always @(posedge clk or negedge reset_request)
  if(!reset_request)reset_async<=0;else reset_async<={reset_async[0],1'b1};
 (* SHREG_EXTRACT="NO",DONT_TOUCH="TRUE" *) reg [1:0] reset_sync=0;
 always @(posedge clk)reset_sync<={reset_sync[0],reset_async[1]};
 wire resetn=reset_sync[1];
 wire valid,ready,partition,requested,random_enabled,failed;
 wire [31:0] addr,wdata,rdata,epoch,transitions,suspicious,flushes,flush_wb;
 wire [3:0] wstrb;wire [2:0] phase;wire [1:0] level;
 wire [63:0] hits,misses,evictions,writebacks,stalls,cycles;
 cache_board_stimulus stimulus(.clk(clk),.resetn(resetn),.ready(ready),.rdata(rdata),.level(level),.partition(partition),
 .valid(valid),.addr(addr),.wdata(wdata),.wstrb(wstrb),.phase(phase),.epoch(epoch),.failed(failed));
 soc_top #(.EXTERNAL_MASTER(1),.MEMORY_BYTES(131072),.SECURITY_MODE(3),
 .SEC_MONITOR_ALWAYS_ON(1),.SEC_IDLE_CYCLES(50000000)) system(
 .clk(clk),.resetn(resetn),.ext_valid(valid),.ext_instr(1'b0),.ext_addr(addr),.ext_wdata(wdata),
 .ext_wstrb(wstrb),.ext_ready(ready),.ext_rdata(rdata),
 .security_level(level),.security_random(random_enabled),.security_partition(partition),
 .security_partition_requested(requested),.security_transitions(transitions),
 .security_suspicious_windows(suspicious),.security_flushes(flushes),.security_flush_writebacks(flush_wb),
 .perf_hits(hits),.perf_misses(misses),.perf_evictions(evictions),.perf_writebacks(writebacks),
 .perf_stalls(stalls),.perf_cycles(cycles));
 uart_metrics #(.WORKLOAD_ID(4),.SECURITY_REPORT(2),.MODE_ID(3)) reporter(
 .clk(clk),.resetn(resetn),.run_id(epoch),.status({partition,random_enabled,failed,1'b0,1'b0,1'b1,1'b0,1'b0}),
 .cycles(cycles),.hits(hits),.misses(misses),.evictions(evictions),.writebacks(writebacks),.stalls(stalls),
 .transitions(transitions),.suspicious_windows(suspicious),.flushes(flushes),.flush_writebacks(flush_wb),.tx(UART_TX));
 assign LED={failed,partition,random_enabled,level,phase};
endmodule

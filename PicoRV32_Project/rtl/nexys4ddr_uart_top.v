`timescale 1ns/1ps
module nexys4ddr_uart_top #(
 parameter integer WORKLOAD_ID=1,SETS=16,WAYS=4,LINE_BYTES=16,POLICY=0,MEMORY_LATENCY=10,
 parameter integer SECURITY_MODE=3,DOMAIN_BIT=16,PARTITION_WAYS=WAYS/2,
 parameter integer SEC_WINDOW=128,SEC_MISS_LIMIT=64,SEC_EVICT_LIMIT=16,SEC_MONITOR_ALWAYS_ON=1,SEC_IDLE_CYCLES=50000000,SEC_QUIET_WINDOWS=3,
 parameter integer AUTO_REPEAT=0,REPEAT_HOLD_CYCLES=100000000,
 parameter FIRMWARE_FILE=""
)(input wire CLK100MHZ,CPU_RESETN,output wire [7:0] LED,output wire UART_TX);
 wire clk,locked;
 clk_50m clock_generator(.clk_in1(CLK100MHZ),.reset(!CPU_RESETN),.clk_out1(clk),.locked(locked));
 wire reset_request=CPU_RESETN && locked;
 // Async assertion is confined to the synchronizer. All fabric/memory
 // controls use the following synchronous stage, avoiding async BRAM pins.
 (* ASYNC_REG="TRUE" *) reg [1:0] reset_async=0;
 always @(posedge clk or negedge reset_request)
  if(!reset_request)reset_async<=0;else reset_async<={reset_async[0],1'b1};
 (* SHREG_EXTRACT="NO", DONT_TOUCH="TRUE" *) reg [1:0] reset_sync=0;
 always @(posedge clk)
  reset_sync<={reset_sync[0],reset_async[1]};
 wire resetn=reset_sync[1];
 wire trap,done,started,frozen;
 wire cpu_resetn;wire [31:0] run_id;
 benchmark_repeat #(.ENABLE(AUTO_REPEAT),.HOLD_CYCLES(REPEAT_HOLD_CYCLES)) repeat_controller(
 .clk(clk),.resetn(resetn),.done(done),.trap(trap),.cpu_resetn(cpu_resetn),.run_id(run_id));
 wire [31:0] sec_transitions,sec_suspicious,sec_flushes,sec_flush_wb;
 wire [1:0] sec_level;wire sec_random,sec_partition,sec_requested;
 wire [31:0] result;
 wire [63:0] hits,misses,evictions,writebacks,stalls,cycles;
 soc_top #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY),
 .RESTORE_MEMORY(AUTO_REPEAT),.SECURITY_MODE(SECURITY_MODE),.DOMAIN_BIT(DOMAIN_BIT),.PARTITION_WAYS(PARTITION_WAYS),
 .SEC_WINDOW(SEC_WINDOW),.SEC_MISS_LIMIT(SEC_MISS_LIMIT),.SEC_EVICT_LIMIT(SEC_EVICT_LIMIT),.SEC_QUIET_WINDOWS(SEC_QUIET_WINDOWS),.SEC_IDLE_CYCLES(SEC_IDLE_CYCLES),.SEC_MONITOR_ALWAYS_ON(SEC_MONITOR_ALWAYS_ON),
 .MEMORY_LATENCY(MEMORY_LATENCY),.MEMORY_BYTES(131072),.FIRMWARE_FILE(FIRMWARE_FILE)) system(
 .clk(clk),.resetn(cpu_resetn),.trap(trap),.result(result),.done(done),
 .security_transitions(sec_transitions),.security_suspicious_windows(sec_suspicious),.security_flushes(sec_flushes),.security_flush_writebacks(sec_flush_wb),
 .security_level(sec_level),.security_random(sec_random),.security_partition(sec_partition),.security_partition_requested(sec_requested),
 .perf_hits(hits),.perf_misses(misses),.perf_evictions(evictions),.perf_writebacks(writebacks),
 .perf_stalls(stalls),.perf_cycles(cycles),.perf_started(started),.perf_frozen(frozen));
 wire [7:0] status= !cpu_resetn ? 8'h00 : {sec_partition,sec_random,(done && result!=0),(done && result==0),frozen,started,trap,done};
 uart_metrics #(.WORKLOAD_ID(WORKLOAD_ID),.SECURITY_REPORT(2),.MODE_ID(SECURITY_MODE)) reporter(.run_id(run_id),.clk(clk),.resetn(resetn),.status(status),
 .transitions(cpu_resetn ? sec_transitions : 32'd0),.suspicious_windows(cpu_resetn ? sec_suspicious : 32'd0),.flushes(cpu_resetn ? sec_flushes : 32'd0),.flush_writebacks(cpu_resetn ? sec_flush_wb : 32'd0),
 .cycles(cpu_resetn ? cycles : 64'd0),.hits(cpu_resetn ? hits : 64'd0),.misses(cpu_resetn ? misses : 64'd0),.evictions(cpu_resetn ? evictions : 64'd0),.writebacks(cpu_resetn ? writebacks : 64'd0),.stalls(cpu_resetn ? stalls : 64'd0),.tx(UART_TX));
 assign LED[0]=done && result==0;
 assign LED[1]=done && result!=0;
 assign LED[2]=trap;
 assign LED[3]=resetn && !done && !trap;
 assign LED[7:4]={sec_partition,sec_random,sec_level};
endmodule

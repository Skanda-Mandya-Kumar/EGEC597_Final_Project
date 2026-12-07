`timescale 1ns/1ps
module tb_soc_cache #(
 parameter SETS=16, WAYS=4, LINE_BYTES=16, POLICY=0,
 parameter MEMORY_LATENCY=10, CLOCK_NS=10
);
 reg clk=0,resetn=0; wire trap,done; wire [31:0] result;
 reg [63:0] active_cycles=0;
 integer csv_file;
 integer system_file, register_file, trace_file, reg_index;
 reg [63:0] cpu_reads=0,cpu_writes=0,fetches=0,mmio_requests=0;
 reg [63:0] backing_reads=0,backing_writes=0,bytes_read=0,bytes_written=0;
 reg [63:0] request_cycles=0,latency_sum=0,latency_min=64'hffffffffffffffff,latency_max=0;
 reg [63:0] bus_wait_cycles=0;
 reg request_active=0;
 real cpi_native,ipc_native,mean_latency;
 function integer byte_count;
  input [3:0] mask;
  begin byte_count=mask[0]+mask[1]+mask[2]+mask[3]; end
 endfunction
 initial begin
  trace_file=$fopen("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/cpu_memory_trace.csv","w");
  if(trace_file==0) begin $display("FAIL: cannot open trace CSV"); $finish; end
  $fdisplay(trace_file,"cycle,instruction_request,address_hex,write_strobes_hex,write_data_hex,read_data_hex,response_cycles");
 end
 always @(posedge clk) begin
  if(!resetn) begin
   cpu_reads<=0;cpu_writes<=0;fetches<=0;mmio_requests<=0;
   backing_reads<=0;backing_writes<=0;bytes_read<=0;bytes_written<=0;
   request_cycles=0;latency_sum=0;latency_min=64'hffffffffffffffff;latency_max=0;
   bus_wait_cycles<=0;request_active=0;
  end else begin
   if(dut.rv && dut.rr) begin
    if(|dut.rws) begin backing_writes<=backing_writes+1; bytes_written<=bytes_written+byte_count(dut.rws); end
    else begin backing_reads<=backing_reads+1;bytes_read<=bytes_read+4;end
   end
   if(dut.v) begin
    if(!request_active) begin request_cycles=0;request_active=1;end
    request_cycles=request_cycles+1;
    if(dut.cacheable ? dut.cr : dut.io_ready) begin
     if(dut.ins) fetches<=fetches+1;
     else if(|dut.ws) cpu_writes<=cpu_writes+1;
     else cpu_reads<=cpu_reads+1;
     if(!dut.cacheable) mmio_requests<=mmio_requests+1;
     latency_sum=latency_sum+request_cycles;
     if(request_cycles<latency_min) latency_min=request_cycles;
     if(request_cycles>latency_max) latency_max=request_cycles;
     $fdisplay(trace_file,"%0d,%0d,%08h,%01h,%08h,%08h,%0d",active_cycles+1,dut.ins,dut.a,dut.ws,dut.wd,dut.cacheable ? dut.rd : result,request_cycles);
     request_active=0;
    end else bus_wait_cycles<=bus_wait_cycles+1;
   end
  end
 end

 real hit_rate, miss_rate, stalls_per_access;
 always @(posedge clk) begin
  if (!resetn) active_cycles <= 0;
  else active_cycles <= active_cycles + 1;
 end
 always #(CLOCK_NS/2.0) clk=~clk;
 soc_top #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY),
 .MEMORY_LATENCY(MEMORY_LATENCY)) dut(.clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result));
 initial begin
  repeat(10) @(negedge clk); resetn=1;
  repeat(10000) begin
   @(negedge clk);
   if(trap) begin $display("FAIL: test stopped"); $display("CPU trapped"); $finish; end
   // Sample at the first cache-idle boundary after the result write.
   if(done && dut.state==0) begin
    if(result!==12) begin $display("FAIL: test stopped"); $display("CPU result incorrect"); $finish; end
    $display("PASS: cached PicoRV32 result=%0d hits=%0d misses=%0d",result,dut.hits,dut.misses);
    if(dut.accesses != dut.hits+dut.misses) begin
     $display("FAIL: cache counter invariant"); $finish;
    end
    hit_rate=1.0*dut.hits/dut.accesses;
    miss_rate=1.0*dut.misses/dut.accesses;
    stalls_per_access=1.0*dut.stall_cycles/dut.accesses;
    csv_file=$fopen("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/integrated_cache_results.csv","w");
    if(csv_file==0) begin $display("FAIL: cannot open results CSV"); $finish; end
    $fdisplay(csv_file,"sets,ways,line_bytes,capacity_bytes,policy,memory_latency_cycles,clock_period_ns,clock_mhz,result,accesses,hits,misses,writebacks,stall_cycles,instruction_requests,data_requests,active_cycles,elapsed_ns,hit_rate,miss_rate,stall_cycles_per_access");
    $fdisplay(csv_file,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0f,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0f,%0f,%0f,%0f",
      SETS,WAYS,LINE_BYTES,SETS*WAYS*LINE_BYTES,POLICY,MEMORY_LATENCY,CLOCK_NS,
      1000.0/CLOCK_NS,result,dut.accesses,dut.hits,dut.misses,dut.writebacks,
      dut.stall_cycles,dut.instruction_accesses,dut.data_accesses,
      active_cycles,1.0*active_cycles*CLOCK_NS,hit_rate,miss_rate,stalls_per_access);
    $fclose(csv_file);
    system_file=$fopen("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/system_results.csv","w");
    register_file=$fopen("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/cpu_registers.csv","w");
    if(system_file==0 || register_file==0) begin $display("FAIL: cannot open system/register CSV"); $finish; end
    cpi_native=1.0*dut.cpu.count_cycle/dut.cpu.count_instr;
    ipc_native=1.0*dut.cpu.count_instr/dut.cpu.count_cycle;
    mean_latency=1.0*latency_sum/(fetches+cpu_reads+cpu_writes);
    $fdisplay(system_file,"metric,value");
    $fdisplay(system_file,"cpu_cycles,%0d",dut.cpu.count_cycle);
    $fdisplay(system_file,"native_instruction_counter,%0d",dut.cpu.count_instr);
    $fdisplay(system_file,"cycles_per_native_instruction,%0f",cpi_native);
    $fdisplay(system_file,"native_instructions_per_cycle,%0f",ipc_native);
    $fdisplay(system_file,"native_instruction_rate_mips,%0f",ipc_native*1000.0/CLOCK_NS);
    $fdisplay(system_file,"simulated_clock_mhz,%0f",1000.0/CLOCK_NS);
    $fdisplay(system_file,"elapsed_ns,%0f",active_cycles*1.0*CLOCK_NS);
    $fdisplay(system_file,"final_pc_hex,%08h",dut.cpu.reg_pc);
    $fdisplay(system_file,"result,%0d",result);
    $fdisplay(system_file,"trap,%0d",trap);
    $fdisplay(system_file,"instruction_fetch_transactions,%0d",fetches);
    $fdisplay(system_file,"data_read_transactions,%0d",cpu_reads);
    $fdisplay(system_file,"data_write_transactions,%0d",cpu_writes);
    $fdisplay(system_file,"mmio_transactions,%0d",mmio_requests);
    $fdisplay(system_file,"cpu_bus_wait_cycles,%0d",bus_wait_cycles);
    $fdisplay(system_file,"cpu_bus_wait_fraction,%0f",bus_wait_cycles*1.0/active_cycles);
    $fdisplay(system_file,"mean_bus_response_cycles,%0f",mean_latency);
    $fdisplay(system_file,"min_bus_response_cycles,%0d",latency_min);
    $fdisplay(system_file,"max_bus_response_cycles,%0d",latency_max);
    $fdisplay(system_file,"backing_read_words,%0d",backing_reads);
    $fdisplay(system_file,"backing_write_words,%0d",backing_writes);
    $fdisplay(system_file,"backing_read_bytes,%0d",bytes_read);
    $fdisplay(system_file,"backing_write_bytes,%0d",bytes_written);
    $fdisplay(system_file,"backing_effective_MB_per_s,%0f",(bytes_read+bytes_written)*1000.0/(active_cycles*CLOCK_NS));
    $fdisplay(register_file,"register,value_hex");
    $fdisplay(register_file,"x0,00000000");
    for(reg_index=1;reg_index<32;reg_index=reg_index+1)
     $fdisplay(register_file,"x%0d,%08h",reg_index,dut.cpu.cpuregs[reg_index]);
    $fclose(system_file);$fclose(register_file);$fclose(trace_file);
    $display("RESULTS: system_results.csv, cpu_registers.csv, cpu_memory_trace.csv saved in outputs");

    $display("RESULTS: integrated_cache_results.csv saved in outputs");
    $finish;
   end
  end
  begin $display("FAIL: test stopped"); $display("CPU timeout"); $finish; end
 end
endmodule

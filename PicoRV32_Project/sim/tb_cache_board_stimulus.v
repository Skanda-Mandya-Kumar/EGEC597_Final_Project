`timescale 1ns/1ps
module tb_cache_board_stimulus;
 reg clk=0,resetn=0;always #10 clk=~clk;
 wire valid,ready,partition,failed;wire [1:0] level;
 wire [31:0] addr,wdata,epoch,rdata;wire [3:0] mask;wire [2:0] phase;
 integer seen=0,steps=0;reg [2:0] old_phase=0;
 reg inject_fault=0;
 wire [31:0] checked_rdata=inject_fault && stimulus.checking_readback ? ~rdata : rdata;
 cache_board_stimulus #(.CLOCK_HZ(20000)) stimulus(.clk(clk),.resetn(resetn),.ready(ready),.rdata(checked_rdata),
 .level(level),.partition(partition),.valid(valid),.addr(addr),.wdata(wdata),.wstrb(mask),
 .phase(phase),.epoch(epoch),.failed(failed));
 soc_top #(.EXTERNAL_MASTER(1),.MEMORY_BYTES(131072),.SECURITY_MODE(3),.SEC_IDLE_CYCLES(20000)) dut(
 .clk(clk),.resetn(resetn),.ext_valid(valid),.ext_instr(1'b0),.ext_addr(addr),.ext_wdata(wdata),
 .ext_wstrb(mask),.ext_ready(ready),.ext_rdata(rdata),.security_level(level),.security_partition(partition));
 always @(posedge clk)if(resetn)begin
  steps=steps+1;seen=seen | (1<<level);
  if(phase!=old_phase)begin $display("phase=%0d level=%0d partition=%0d",phase,level,partition);old_phase=phase;end
  if(failed)begin
   if(inject_fault)begin $display("PASS injected readback corruption detected by hardware checker");$finish;end
   else $fatal(1,"hardware phase endpoint or readback failed");
  end
  if(epoch==2)begin
   if(inject_fault || seen!=7 || dut.perf_cycles==0)$fatal(1,"missing levels, measurement, or expected fault");
   $display("PASS synthesizable board stimulus, two complete cycles, all levels, quiet and idle recovery");$finish;
  end
  if(steps>1500000)$fatal(1,"timeout");
 end
 initial begin inject_fault=$test$plusargs("FAULT");repeat(5)@(negedge clk);resetn=1;end
endmodule

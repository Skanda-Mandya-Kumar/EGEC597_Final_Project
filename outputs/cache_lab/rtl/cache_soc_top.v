`timescale 1ns/1ps
module cache_soc_top #(
 parameter integer SETS=16, WAYS=4, LINE_BYTES=16, POLICY=0, MEMORY_LATENCY=10
)(input wire clk,resetn,output wire trap,output reg [31:0] result,output reg done);
 wire v,ins,cr,rv,rr;
 wire [31:0] a,wd,rd,ra,rwd,rrd;
 wire [3:0] ws,rws;
 wire cacheable=a<16384;
 reg io_ready;
 wire [63:0] accesses,hits,misses,writebacks,stall_cycles,instruction_accesses,data_accesses;
 picorv32 #(.PROGADDR_RESET(0)) cpu(
  .clk(clk),.resetn(resetn),.trap(trap),.mem_valid(v),.mem_instr(ins),
  .mem_addr(a),.mem_wdata(wd),.mem_wstrb(ws),
  .mem_ready(cacheable ? cr : io_ready),.mem_rdata(cacheable ? rd : result),
  .pcpi_wr(1'b0),.pcpi_rd(32'b0),.pcpi_wait(1'b0),.pcpi_ready(1'b0),.irq(32'b0));
 cache #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY)) cache_unit(
  .clk(clk),.resetn(resetn),.valid(v && cacheable),.instr(ins),.addr(a),.wdata(wd),.wstrb(ws),
  .ready(cr),.rdata(rd),.ram_valid(rv),.ram_addr(ra),.ram_wdata(rwd),.ram_wstrb(rws),
  .ram_ready(rr),.ram_rdata(rrd),.accesses(accesses),.hits(hits),.misses(misses),
  .writebacks(writebacks),.stall_cycles(stall_cycles),
  .instruction_accesses(instruction_accesses),.data_accesses(data_accesses));
 backing_memory #(.BOOT(1),.LATENCY(MEMORY_LATENCY)) ram(
  .clk(clk),.resetn(resetn),.valid(rv),.addr(ra),.wdata(rwd),.wstrb(rws),.ready(rr),.rdata(rrd));
 // Peripheral writes bypass cache; never allocate an MMIO line.
 always @(posedge clk) begin
  if(!resetn) begin io_ready<=0; result<=0; done<=0; end
  else begin
   io_ready<=0;
   if(v && !cacheable && !io_ready && a==32'h10000000) begin
    io_ready<=1;
    if(ws==4'b1111) begin result<=wd; done<=1; end
   end
  end
 end
endmodule

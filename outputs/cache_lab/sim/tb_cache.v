`timescale 1ns/1ps
module cache_case #(
 parameter SETS=4,WAYS=4,LINE_BYTES=16,POLICY=0,LATENCY=5,CLOCK_NS=10
)(output reg finished);
 reg clk=0,resetn=0,valid=0,instr=0;
 reg [31:0] addr=0,wdata=0; reg [3:0] wstrb=0;
 wire ready,rv,rr; wire [31:0] rd,ra,rwd,rrd; wire [3:0] rws;
 wire [63:0] accesses,hits,misses,writebacks,stall_cycles,ia,da;
 integer i,k,cycles=0; reg [63:0] before_hits;
 reg [31:0] response;
 localparam STRIDE=SETS*LINE_BYTES;
 always #(CLOCK_NS/2.0) clk=~clk;
 always @(posedge clk) if(resetn) cycles<=cycles+1;
 cache #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY)) dut(
  .clk(clk),.resetn(resetn),.valid(valid),.instr(instr),.addr(addr),.wdata(wdata),.wstrb(wstrb),
  .ready(ready),.rdata(rd),.ram_valid(rv),.ram_addr(ra),.ram_wdata(rwd),.ram_wstrb(rws),
  .ram_ready(rr),.ram_rdata(rrd),.accesses(accesses),.hits(hits),.misses(misses),
  .writebacks(writebacks),.stall_cycles(stall_cycles),.instruction_accesses(ia),.data_accesses(da));
 backing_memory #(.LATENCY(LATENCY)) ram(
  .clk(clk),.resetn(resetn),.valid(rv),.addr(ra),.wdata(rwd),.wstrb(rws),.ready(rr),.rdata(rrd));
 task access;
  input [31:0] a,d;
  input [3:0] mask;
  begin
   @(negedge clk); addr=a; wdata=d; wstrb=mask; valid=1;
   @(posedge clk);
   while(!ready) @(posedge clk);
   response=rd;
   @(negedge clk); valid=0;
  end
 endtask
 task check_read;
  input [31:0] a,expected;
  begin access(a,0,0); if(response!==expected)
   begin $display("FAIL: test stopped"); $display("Read mismatch policy=%0d addr=%h got=%h expected=%h",POLICY,a,response,expected); $finish; end
  end
 endtask
 initial begin
  finished=0;
  repeat(5) @(negedge clk); resetn=1;
  // Cold read followed by same-line hit.
  check_read(0,0); before_hits=hits; check_read(0,0);
  if(hits!=before_hits+1) begin $display("FAIL: test stopped"); $display("Repeated read did not hit"); $finish; end
  // All ways in a set must coexist.
  for(i=1;i<WAYS;i=i+1) check_read(i*STRIDE,i*STRIDE/4);
  before_hits=hits;
  for(i=0;i<WAYS;i=i+1) check_read(i*STRIDE,i*STRIDE/4);
  if(hits!=before_hits+WAYS) begin $display("FAIL: test stopped"); $display("Associativity check failed"); $finish; end
  // Reset cache metadata while memory remains intact.
  @(negedge clk); resetn=0; repeat(3) @(negedge clk); resetn=1;
  for(i=0;i<WAYS;i=i+1) check_read(i*STRIDE,i*STRIDE/4);
  check_read(0,0);
  check_read(WAYS*STRIDE,WAYS*STRIDE/4);
  if(POLICY==0 && WAYS>1) begin
   if(dut.present[1] && dut.tags[1]==1) begin $display("FAIL: test stopped"); $display("LRU victim incorrect"); $finish; end
  end
  if(POLICY==1) begin
   if(dut.present[0] && dut.tags[0]==0) begin $display("FAIL: test stopped"); $display("FIFO victim incorrect"); $finish; end
  end
  // Dirty conflicts force eviction and reload; verify every word.
  for(i=0;i<WAYS+3;i=i+1) access(i*STRIDE,32'hcafe0000+i,4'b1111);
  for(i=0;i<WAYS+3;i=i+1) check_read(i*STRIDE,32'hcafe0000+i);
  if(writebacks==0) begin $display("FAIL: test stopped"); $display("No dirty writeback exercised"); $finish; end
  // Partial store preserves untouched bytes.
  access(0,32'h12345678,4'b1111);
  access(0,32'h0000aa00,4'b0010);
  check_read(0,32'h1234aa78);
  for(i=1;i<WAYS+4;i=i+1) check_read(i*STRIDE, i<WAYS+3 ? 32'hcafe0000+i : i*STRIDE/4);
  check_read(0,32'h1234aa78);
  // Spatial/sequential and conflict-heavy workload.
  for(k=0;k<3;k=k+1)
   for(i=0;i<128;i=i+1) access(4096+i*4,0,0);
  for(k=0;k<3;k=k+1)
   for(i=0;i<WAYS+1;i=i+1) access(8192+i*STRIDE,0,0);
  if(accesses!=hits+misses || accesses!=ia+da) begin $display("FAIL: test stopped"); $display("Counter invariant failed"); $finish; end
  $display("METRICS,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",SETS,WAYS,LINE_BYTES,POLICY,LATENCY,CLOCK_NS,accesses,hits,misses,writebacks,stall_cycles,cycles);
  finished=1;
 end
 initial begin #10000000; if(!finished) begin $display("FAIL: test stopped"); $display("Cache timeout"); $finish; end end
endmodule
module tb_cache;
 wire [9:0] done;
 cache_case a(done[0]);
 cache_case #(.POLICY(1)) b(done[1]);
 cache_case #(.POLICY(2)) c(done[2]);
 cache_case #(.WAYS(1)) d(done[3]);
 cache_case #(.WAYS(2)) e(done[4]);
 cache_case #(.SETS(8)) f(done[5]);
 cache_case #(.LINE_BYTES(4)) g(done[6]);
 cache_case #(.LINE_BYTES(32)) h(done[7]);
 cache_case #(.LATENCY(1)) j(done[8]);
 cache_case #(.CLOCK_NS(20)) k(done[9]);
 initial begin wait(&done); $display("PASS: all cache configurations"); $finish; end
endmodule

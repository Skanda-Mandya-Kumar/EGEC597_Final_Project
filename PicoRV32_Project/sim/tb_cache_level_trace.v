`timescale 1ns/1ps
module tb_cache_level_trace;
 reg clk=0,resetn=0;always #10 clk=~clk;
 reg [3:0] valid=0;reg [31:0] addr=0,data=0;reg [3:0] mask=0;
 wire [3:0] ready,partition;wire [31:0] rd[0:3];wire [1:0] level[0:3];
 wire [63:0] hits[0:3],misses[0:3],evictions[0:3],writebacks[0:3],stalls[0:3];
 wire [31:0] transitions[0:3],flushes[0:3];integer maximum[0:3];
 genvar g;generate for(g=0;g<4;g=g+1)begin:configs
  soc_top #(.EXTERNAL_MASTER(1),.MEMORY_BYTES(131072),.SECURITY_MODE(g),.POLICY(g==2?2:0),.SEC_IDLE_CYCLES(4096)) dut(
   .clk(clk),.resetn(resetn),.ext_valid(valid[g]),.ext_instr(1'b0),.ext_addr(addr),.ext_wdata(data),.ext_wstrb(mask),
   .ext_ready(ready[g]),.ext_rdata(rd[g]),.perf_hits(hits[g]),.perf_misses(misses[g]),.perf_evictions(evictions[g]),
   .perf_writebacks(writebacks[g]),.perf_stalls(stalls[g]),.security_level(level[g]),.security_partition(partition[g]),
   .security_transitions(transitions[g]),.security_flushes(flushes[g]));
  always @(posedge clk)if(resetn && level[g]>maximum[g])maximum[g]=level[g];
 end endgenerate
 task send;
 input [31:0] a,d,expected;input [3:0] m;input check;
 reg [3:0] ack;integer k;
 begin
  @(negedge clk);addr=a;data=d;mask=m;valid=15;
  while(valid!=0)begin
   @(posedge clk);ack=valid & ready;
   for(k=0;k<4;k=k+1)if(ack[k] && check && m==0 && rd[k]!==expected)$fatal(1,"read mismatch config %0d address %h",k,a);
   @(negedge clk);valid=valid & ~ack;
  end
  @(negedge clk);
 end endtask
 reg [159:0] trace[0:8191];integer count=0,idle=0,i,k,f;
 initial begin
  if(!$value$plusargs("COUNT=%d",count))$fatal(1,"missing count");
  if($value$plusargs("IDLE=%d",idle))begin end
  $readmemh("trace.mem",trace,0,count-1);
  for(k=0;k<4;k=k+1)maximum[k]=0;
  repeat(5)@(negedge clk);resetn=1;send(32'h10000008,1,0,15,0);
  for(i=0;i<count;i=i+1)send(trace[i][127:96],trace[i][95:64],trace[i][31:0],trace[i][35:32],1);
  if(idle)repeat(12000)@(negedge clk);
  f=$fopen("metrics.csv","w");
  $fdisplay(f,"config,hits,misses,evictions,writebacks,stalls,transitions,flushes,max_level,final_level");
  for(k=0;k<4;k=k+1)begin
   if(hits[k]+misses[k]!=count)$fatal(1,"access count mismatch");
   $fdisplay(f,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",k,hits[k],misses[k],evictions[k],writebacks[k],stalls[k],transitions[k],flushes[k],maximum[k],level[k]);
  end
  $fclose(f);$display("PASS four matched policies, %0d requests, all reads verified",count);$finish;
 end
 initial begin #200000000;$fatal(1,"trace timeout");end
endmodule

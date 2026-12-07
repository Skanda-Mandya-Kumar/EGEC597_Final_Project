`timescale 1ns/1ps
module tb_dynamic_cache_levels;
 reg clk=0,resetn=0;always #10 clk=~clk;
 reg [3:0] valid=0;reg [31:0] addr=0,data=0;reg [3:0] mask=0;
 wire [3:0] ready,partition;wire [31:0] rd[0:3];wire [1:0] level[0:3];
 wire [63:0] hits[0:3],misses[0:3],evictions[0:3],writebacks[0:3],stalls[0:3];
 wire [31:0] transitions[0:3],flushes[0:3],flush_wb[0:3];
 reg [63:0] bh[0:3],bm[0:3],be[0:3],bw[0:3],bs[0:3];
 reg [31:0] bt[0:3],bf[0:3],bfw[0:3];integer start_level[0:3];
 integer cycle=0,request_index=0,phase=0,interval=0,interval_begin=0;
 integer f,events,access_log,count=0,i,k,old_level=-1,old_partition=-1,total_accesses=0;
 genvar g;generate for(g=0;g<4;g=g+1)begin:configs
  soc_top #(.EXTERNAL_MASTER(1),.MEMORY_BYTES(131072),.SECURITY_MODE(g),.POLICY(g==2?2:0),.SEC_IDLE_CYCLES(4096)) dut(
   .clk(clk),.resetn(resetn),.ext_valid(valid[g]),.ext_instr(1'b0),.ext_addr(addr),.ext_wdata(data),.ext_wstrb(mask),
   .ext_ready(ready[g]),.ext_rdata(rd[g]),.perf_hits(hits[g]),.perf_misses(misses[g]),.perf_evictions(evictions[g]),
   .perf_writebacks(writebacks[g]),.perf_stalls(stalls[g]),.security_level(level[g]),.security_partition(partition[g]),
   .security_transitions(transitions[g]),.security_flushes(flushes[g]),.security_flush_writebacks(flush_wb[g]));
  always @(posedge clk)if(resetn && configs[g].dut.security_event && configs[g].dut.req_partition)
   if((configs[g].dut.req_domain && configs[g].dut.selected<2)||(!configs[g].dut.req_domain && configs[g].dut.selected>=2))
    $fatal(1,"partition violation config %0d",g);
 end endgenerate
 always @(posedge clk)if(resetn)begin
  cycle=cycle+1;
  #1;
  if(level[3]!=old_level || partition[3]!=old_partition)begin
   $fdisplay(events,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",cycle,request_index,phase,old_level,level[3],old_partition,partition[3],transitions[3]);
   old_level=level[3];old_partition=partition[3];
  end
 end
 task send;
 input [31:0] a,d,expected;input [3:0] m;input check;
 reg [3:0] ack;integer j;
 reg [63:0] ah,am,ae,aw,astall;integer used_mode;
 begin
  ah=hits[3];am=misses[3];ae=evictions[3];aw=writebacks[3];astall=stalls[3];
  @(negedge clk);addr=a;data=d;mask=m;valid=15;
  while(valid!=0)begin
   @(posedge clk);ack=valid & ready;
   for(j=0;j<4;j=j+1)if(ack[j] && check && m==0 && rd[j]!==expected)$fatal(1,"read mismatch config=%0d addr=%h",j,a);
   @(negedge clk);valid=valid & ~ack;
  end
  @(negedge clk);
  if(check)begin
   used_mode=configs[3].dut.req_partition?2:(configs[3].dut.req_random?1:0);
   $fdisplay(access_log,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",request_index,phase,cycle,used_mode,level[3],hits[3]-ah,misses[3]-am,evictions[3]-ae,writebacks[3]-aw,stalls[3]-astall);
  end
 end endtask
 task snapshot;
 integer j,effective;
 begin
  interval=interval+1;
  for(j=0;j<4;j=j+1)begin
   effective=j==3?level[j]:j;
   $fdisplay(f,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",interval,phase,j,request_index,
    cycle-interval_begin,start_level[j],effective,partition[j],hits[j]-bh[j],misses[j]-bm[j],
    evictions[j]-be[j],writebacks[j]-bw[j],stalls[j]-bs[j],transitions[j]-bt[j],flushes[j]-bf[j],hits[j],misses[j],flush_wb[j]-bfw[j]);
   bh[j]=hits[j];bm[j]=misses[j];be[j]=evictions[j];bw[j]=writebacks[j];bs[j]=stalls[j];bt[j]=transitions[j];bf[j]=flushes[j];bfw[j]=flush_wb[j];start_level[j]=effective;
  end
  interval_begin=cycle;
 end endtask
 reg [159:0] trace[0:8191];
 initial begin
  if(!$value$plusargs("COUNT=%d",count))$fatal(1,"missing trace count");
  $readmemh("trace.mem",trace,0,count-1);
  f=$fopen("intervals.csv","w");events=$fopen("transitions.csv","w");access_log=$fopen("adaptive_accesses.csv","w");
  $fdisplay(access_log,"request,phase,cycle,mode_used,monitor_level_after,hits,misses,evictions,writebacks,stalls");
  $fdisplay(f,"interval,phase,config,request_end,elapsed_cycles,mode_start,mode_end,partition,hits,misses,evictions,writebacks,stalls,transitions,flushes,cumulative_hits,cumulative_misses,flush_writebacks");
  $fdisplay(events,"cycle,request,phase,old_level,new_level,old_partition,new_partition,transition_count");
  for(k=0;k<4;k=k+1)begin bh[k]=0;bm[k]=0;be[k]=0;bw[k]=0;bs[k]=0;bt[k]=0;bf[k]=0;bfw[k]=0;start_level[k]=k==3?0:k;end
  repeat(5)@(negedge clk);resetn=1;send(32'h10000008,1,0,15,0);interval_begin=cycle;
  for(i=0;i<count;i=i+1)begin
   phase=trace[i][159:128];
   if(trace[i][127:96]==32'hffffffff)begin
    repeat(3)begin repeat(4096)@(negedge clk);snapshot;end
   end else begin
    request_index=request_index+1;total_accesses=total_accesses+1;
    send(trace[i][127:96],trace[i][95:64],trace[i][31:0],trace[i][35:32],1);
    if(request_index%128==0)snapshot;
   end
  end
  for(k=0;k<4;k=k+1)if(hits[k]+misses[k]!=total_accesses)$fatal(1,"incomplete cache request count");
  if(level[3]!=0 || partition[3] || transitions[3]<14)$fatal(1,"missing dynamic escalation/recovery");
  $fclose(f);$fclose(events);$fclose(access_log);$display("PASS dynamic four-policy comparison, all reads/ways verified, transitions=%0d",transitions[3]);$finish;
 end
 initial begin #200000000;$fatal(1,"timeout");end
endmodule

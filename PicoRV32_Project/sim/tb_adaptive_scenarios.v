`timescale 1ns/1ps
// Real integrated cache/controller, synthetic native-bus traffic. CPU outputs
// are replaced ONLY here; a separate firmware test exercises the real CPU.
module tb_adaptive_scenarios;
 parameter integer WINDOW=128,MISS_LIMIT=64,EVICT_LIMIT=16,QUIET_WINDOWS=3,IDLE_CYCLES=4096;
 reg clk=0,resetn=0,request=0,checking=0;
 reg [31:0] address=0,write_data=0;
 reg [3:0] strobes=0;
 always #10 clk=~clk;
 wire trap,done;wire[31:0]result;
 soc_top #(.SETS(16),.WAYS(4),.MEMORY_BYTES(131072),.MEMORY_LATENCY(10),.SECURITY_MODE(3),
 .SEC_WINDOW(WINDOW),.SEC_MISS_LIMIT(MISS_LIMIT),.SEC_EVICT_LIMIT(EVICT_LIMIT),
 .SEC_QUIET_WINDOWS(QUIET_WINDOWS),.SEC_IDLE_CYCLES(IDLE_CYCLES)) dut(
 .clk(clk),.resetn(resetn),.trap(trap),.done(done),.result(result));
 reg[31:0] expected[0:32767];reg touched[0:32767];
 integer cycles=0,phase=0,scenario=0,seed=1,access_file,state_file,window_file,summary_file;
 integer normal_cycles=0,alert_cycles=0,hardened_cycles=0,max_level=0,last_level=-1,last_partition=-1;
 integer i,j,k,target_set,domain_bit,word_index,readbacks=0;
 reg[31:0] prng,chosen_addr,chosen_data;
 reg[3:0] chosen_mask;
 reg saw_partition=0;
 function integer pick;
 input integer n;
 begin
  prng=prng^(prng<<13);prng=prng^(prng>>17);prng=prng^(prng<<5);
  pick=(prng & 32'h7fffffff)%n;
 end endfunction
 always @(posedge clk)if(resetn && !checking)begin
  cycles=cycles+1;
  #1;
  case(dut.security_level)
   0:normal_cycles=normal_cycles+1;1:alert_cycles=alert_cycles+1;2:hardened_cycles=hardened_cycles+1;
  endcase
  if(dut.security_level>max_level)max_level=dut.security_level;
  if(dut.security_partition)saw_partition=1;
  if(cycles%32==0 || dut.security_level!=last_level || dut.security_partition!=last_partition)
   $fdisplay(state_file,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",cycles,phase,
   dut.security_level,dut.security_random,dut.security_partition_requested,dut.security_partition,
   dut.hits,dut.misses,dut.evictions,dut.writebacks,dut.stall_cycles,dut.security_transitions,dut.security_flushes);
  last_level=dut.security_level;last_partition=dut.security_partition;
 end
 integer close_misses,close_evictions,old_level;
 always @(posedge clk)if(resetn && !checking && dut.security_event && dut.monitor.requests==WINDOW-1)begin
  close_misses=dut.monitor.misses+dut.security_miss;
  close_evictions=dut.monitor.evictions+dut.security_evict;old_level=dut.security_level;
  #2;$fdisplay(window_file,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",cycles,phase,WINDOW,
  close_misses,close_evictions,(close_misses>=MISS_LIMIT && close_evictions>=EVICT_LIMIT),old_level,dut.security_level);
 end
 task access_word;
 input[31:0] addr,data;
 input[3:0] mask;
 integer start_cycle,b,idx;
 reg[63:0] before_hits,before_misses;
 begin
  @(negedge clk);address=addr;write_data=data;strobes=mask;request=1;
  start_cycle=cycles;before_hits=dut.hits;before_misses=dut.misses;
  wait(dut.cr);@(posedge clk);#3;
  idx=addr/4;
  if(mask==0 && dut.rd!==expected[idx])$fatal(1,"data mismatch scenario %0d seed %0d addr=%h got=%h expected=%h",scenario,seed,addr,dut.rd,expected[idx]);
  for(b=0;b<4;b=b+1)if(mask[b])expected[idx][8*b+:8]=data[8*b+:8];
  if(mask!=0)touched[idx]=1;
  if(dut.req_partition && ((dut.req_domain && dut.selected<2)||(!dut.req_domain && dut.selected>=2)))
   $fatal(1,"request escaped its allowed ways");
  if(!checking)$fdisplay(access_file,"%0d,%0d,%08h,%01h,%08h,%08h,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",cycles,phase,addr,mask,data,dut.rd,
   dut.hits-before_hits,dut.misses-before_misses,dut.selected,dut.req_set,dut.req_domain,
   dut.req_random,dut.req_partition,dut.req_partition?2:4,cycles-start_cycle);
  @(negedge clk);request=0;
  repeat(1+pick(5))@(negedge clk);
 end endtask
 task pressure_one;
 integer tag,d;
 begin
  tag=pick(32);d=pick(2);
  chosen_addr=32'h2000+target_set*16+tag*256+d*65536+pick(4)*4;
  chosen_data=prng^32'ha55a39c7;
  chosen_mask=pick(4)==0 ? (pick(2)==0?4'h5:4'hf):0;
  access_word(chosen_addr,chosen_data,chosen_mask);
 end endtask
 task pressure_until;
 input integer target;
 integer n;
 begin
  phase=2;n=0;
  while((dut.security_level<target || (target==2 && !dut.security_partition)) && n<8*WINDOW)begin pressure_one;n=n+1;end
  if(dut.security_level<target || (target==2 && !dut.security_partition))$fatal(1,"pressure failed to reach requested level");
 end endtask
 task quiet_accesses;
 input integer count;
 integer n,hot_lines;
 begin
  phase=(scenario==0)?1:3;hot_lines=4+pick(21);
  for(n=0;n<count;n=n+1)begin
   chosen_addr=32'h8000+pick(hot_lines)*16+pick(4)*4;
   chosen_data=prng;chosen_mask=pick(5)==0?4'hf:0;
   access_word(chosen_addr,chosen_data,chosen_mask);
  end
 end endtask
 initial begin
  if(!$value$plusargs("SEED=%d",seed))seed=1;
  if(!$value$plusargs("CASE=%d",scenario))scenario=0;
  prng=seed;if(prng==0)prng=32'h6712abcd;
  target_set=pick(16);
  for(i=0;i<32768;i=i+1)begin expected[i]=i;touched[i]=0;end
  access_file=$fopen("accesses.csv","w");state_file=$fopen("states.csv","w");
  window_file=$fopen("windows.csv","w");summary_file=$fopen("summary.csv","w");
  if(access_file==0 || state_file==0 || window_file==0 || summary_file==0)$fatal(1,"cannot open trace output");
  $fdisplay(access_file,"cycle,phase,address_hex,write_mask_hex,write_data_hex,read_data_hex,hit,miss,selected_way,set,domain,random,partition,eligible_ways,response_cycles");
  $fdisplay(state_file,"cycle,phase,level,random,partition_requested,partition_actual,hits,misses,evictions,writebacks,stalls,transitions,flushes");
  $fdisplay(window_file,"cycle,phase,accesses,misses,evictions,suspicious,level_before,level_after");
  if($test$plusargs("DUMP"))begin $dumpfile("waveform.vcd");$dumpvars(1,tb_adaptive_scenarios);$dumpvars(1,dut);$dumpvars(0,dut.monitor);end
  force dut.v=request;force dut.a=address;force dut.wd=write_data;force dut.ws=strobes;force dut.ins=1'b0;
  force dut.perf_started=1'b1;force dut.perf_frozen=1'b0;
  repeat(5)@(negedge clk);resetn=1;phase=1;
  case(scenario)
   0:begin quiet_accesses(3*WINDOW+pick(2*WINDOW));if(max_level!=0)$fatal(1,"normal locality triggered alert");end
   1:begin pressure_until(1);quiet_accesses((QUIET_WINDOWS+2)*WINDOW);if(max_level!=1)$fatal(1,"short alert unexpectedly hardened");end
   2:begin pressure_until(2);repeat(2*WINDOW+pick(2*WINDOW))pressure_one;quiet_accesses((2*QUIET_WINDOWS+3)*WINDOW);end
   3:begin pressure_until(2);phase=4;repeat(2*IDLE_CYCLES+16*4*(4*10+4)+128)@(negedge clk);end
   4:begin repeat(2)begin pressure_until(1);quiet_accesses((QUIET_WINDOWS+2)*WINDOW);end
     if(max_level!=1)$fatal(1,"separated bursts unexpectedly hardened");end
   5:begin
    phase=5;
    for(j=0;j<4*WINDOW;j=j+1)access_word(32'h4000+j*16+target_set*4,prng,0);
    if(max_level!=2)$fatal(1,"expected benign-stream false positive not observed");
    quiet_accesses((2*QUIET_WINDOWS+3)*WINDOW);
   end
   default:$fatal(1,"unknown scenario");
  endcase
  if(dut.security_level!=0 || dut.security_partition)$fatal(1,"did not recover to regular cache");
  if((scenario==2 || scenario==3 || scenario==5) && !saw_partition)$fatal(1,"partition never applied");
  checking=1;force dut.perf_frozen=1'b1;force dut.monitor.enable=1'b0;
  $fdisplay(summary_file,"case,seed,cycles,hits,misses,evictions,writebacks,stalls,transitions,flushes,flush_writebacks,max_level,final_level,normal_cycles,alert_cycles,hardened_cycles");
  $fdisplay(summary_file,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",scenario,seed,cycles,dut.hits,dut.misses,dut.evictions,dut.writebacks,dut.stall_cycles,
   dut.security_transitions,dut.security_flushes,dut.security_flush_writebacks,max_level,dut.security_level,normal_cycles,alert_cycles,hardened_cycles);
  for(k=0;k<32768;k=k+1)if(touched[k])begin access_word(k*4,0,0);readbacks=readbacks+1;end
  $fclose(access_file);$fclose(state_file);$fclose(window_file);$fclose(summary_file);
  $display("PASS scenario=%0d seed=%0d max_level=%0d final=Normal verified_written_words=%0d",scenario,seed,max_level,readbacks);$finish;
 end
 initial begin #50000000;$fatal(1,"scenario timeout");end
endmodule

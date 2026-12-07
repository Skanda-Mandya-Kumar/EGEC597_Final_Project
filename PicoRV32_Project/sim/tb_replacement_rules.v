`timescale 1ns/1ps
module tb_replacement_rules;
 reg clk=0,resetn=0;always #10 clk=~clk;
 reg [5:0] valid=0;reg [31:0] addr=0,data=0;reg [3:0] mask=0;
 wire [5:0] ready;wire [31:0] rd[0:5];wire [1:0] selected[0:5];
 genvar g;generate for(g=0;g<6;g=g+1)begin:cases
  soc_top #(.EXTERNAL_MASTER(1),.MEMORY_BYTES(131072),.POLICY(g<4?g:3),.SECURITY_MODE(g==4?2:(g==5?1:0))) dut(
   .clk(clk),.resetn(resetn),.ext_valid(valid[g]),.ext_instr(1'b0),.ext_addr(addr),.ext_wdata(data),.ext_wstrb(mask),.ext_ready(ready[g]),.ext_rdata(rd[g]));
  assign selected[g]=dut.selected;
 end endgenerate
 task send;
 input [5:0] active;input[31:0] a,d;input[3:0] m;input[31:0] expected;
 reg[5:0] ack;integer k;
 begin
  @(negedge clk);addr=a;data=d;mask=m;valid=active;
  while(valid!=0)begin
   @(posedge clk);ack=valid & ready;
   for(k=0;k<6;k=k+1)if(ack[k] && m==0 && rd[k]!==expected)$fatal(1,"readback failure case %0d",k);
   @(negedge clk);valid=valid & ~ack;
  end
  @(negedge clk);
 end endtask
 integer i;reg[3:0] victims=0;
 initial begin
  repeat(5)@(negedge clk);resetn=1;
  for(i=0;i<4;i=i+1)send(15,32'h2000+i*256,10+i,15,0);
  send(15,32'h2000,0,0,10);send(15,32'h2400,14,15,0);
  if(selected[0]!=1 || selected[1]!=0 || selected[3]!=3)$fatal(1,"LRU/FIFO/LIFO victim rules failed");
  for(i=0;i<5;i=i+1)send(15,32'h2000+i*256,0,0,10+i);
  send(16,32'h2000,10,15,0);send(16,32'h2100,11,15,0);send(16,32'h2000,0,0,10);send(16,32'h2200,12,15,0);
  if(selected[4]!=1)$fatal(1,"lower-domain LIFO victim wrong");
  send(16,32'h12000,20,15,0);send(16,32'h12100,21,15,0);send(16,32'h12000,0,0,20);send(16,32'h12200,22,15,0);
  if(selected[4]!=3)$fatal(1,"upper-domain LIFO victim wrong");
  send(16,32'h2000,0,0,10);send(16,32'h2200,0,0,12);send(16,32'h12000,0,0,20);send(16,32'h12200,0,0,22);
  for(i=0;i<20;i=i+1)begin
   send(32,32'h2000+i*256,0,0,(32'h2000+i*256)/4);
   if(i>=4)victims=victims | (1<<selected[5]);
  end
  if((victims & (victims-1))==0)$fatal(1,"Alert failed to override LIFO with random replacement");
  $display("PASS exact LRU/FIFO/LIFO victims, dirty readbacks, partitioned LIFO, Alert random override");$finish;
 end
 initial begin #10000000;$fatal(1,"policy rule timeout");end
endmodule

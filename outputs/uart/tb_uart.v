`timescale 1ns/1ps
// Accelerated UART protocol test; synthetic counters, not FPGA measurements.
module tb_uart;
 reg clk=0,resetn=0;
 always #5 clk=~clk;
 wire tx;
 uart_metrics #(.CLOCK_HZ(1000),.BAUD(100)) dut(
 .clk(clk),.resetn(resetn),.status(8'h1d),.cycles(64'd1000),
 .hits(64'd90),.misses(64'd10),.evictions(64'd3),
 .writebacks(64'd2),.stalls(64'd500),.tx(tx));
 integer i,n;
 reg [7:0] ch;
 initial begin
  repeat(5) @(negedge clk);resetn=1;
  for(n=0;n<136;n=n+1) begin
   @(negedge tx);#150;
   for(i=0;i<8;i=i+1) begin ch[i]=tx;#100;end
   if(tx!==1'b1) begin $display("FAIL stop bit");$finish;end
   $write("%c",ch);
  end
  $display("UART_TEST_COMPLETE");$finish;
 end
 initial begin #2000000;$display("FAIL timeout");$finish;end
endmodule

`timescale 1ns/1ps
module tb_experiment_uart;
 reg clk=0,resetn=0;
 always #5 clk=~clk;
 wire tx;
 uart_metrics #(.CLOCK_HZ(1000),.BAUD(100),.SECURITY_REPORT(2),.MODE_ID(3)) dut(
 .run_id(32'd123),.clk(clk),.resetn(resetn),.status(8'hdd),.cycles(64'd1000),
 .hits(64'd90),.misses(64'd10),.evictions(64'd3),
 .writebacks(64'd2),.stalls(64'd500),.transitions(32'd4),
 .suspicious_windows(32'd2),.flushes(32'd2),.flush_writebacks(32'd5),.tx(tx));
 integer i,n;
 reg [7:0] ch;
 initial begin
  repeat(5) @(negedge clk);resetn=1;
  for(n=0;n<184;n=n+1) begin
   @(negedge tx);#150;
   for(i=0;i<8;i=i+1) begin ch[i]=tx;#100;end
   if(tx!==1'b1) $fatal(1,"UART stop bit");
   $write("%c",ch);
  end
  $display("PASS extended UART serial frame");$finish;
 end
 initial begin #2000000;$fatal(1,"UART timeout");end
endmodule

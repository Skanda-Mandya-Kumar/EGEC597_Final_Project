`timescale 1ns/1ps
// Clock-model stub tests reset sequencing only, not MMCM behavior or timing.
module clk_50m(input wire clk_in1,reset,output wire clk_out1,locked);
 assign clk_out1=clk_in1;assign locked=!reset;
endmodule
module tb_bram_reset;
 reg clk=0,external_resetn=0;
 always #5 clk=~clk;
 wire [7:0] led;wire tx;
 nexys4ddr_uart_top #(.AUTO_REPEAT(0)) dut(.CLK100MHZ(clk),.CPU_RESETN(external_resetn),.LED(led),.UART_TX(tx));
 initial begin
  repeat(3)@(negedge clk);
  external_resetn=1;
  repeat(3)begin @(posedge clk);#1;if(dut.resetn!==0)$fatal(1,"reset released too early");end
  @(posedge clk);#1;if(dut.resetn!==1)$fatal(1,"reset failed to release");
  @(negedge clk);external_resetn=0;#1;
  if(dut.resetn!==1)$fatal(1,"fabric reset asserted asynchronously");
  @(posedge clk);#1;if(dut.resetn!==1)$fatal(1,"assertion bypassed final pipeline stage");
  @(posedge clk);#1;if(dut.resetn!==0)$fatal(1,"synchronous assertion missing");
  $display("PASS synchronous fabric reset assertion and four-stage release");$finish;
 end
 initial begin #5000;$fatal(1,"reset timeout");end
endmodule

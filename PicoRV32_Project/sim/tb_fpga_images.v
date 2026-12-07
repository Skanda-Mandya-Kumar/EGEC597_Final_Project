`timescale 1ns/1ps
module tb_fpga_images;
 reg clk=0,resetn=0;
 wire [7:0] aes_led,core_led,emb_led;
 reg aes_reported=0,core_reported=0,emb_reported=0;
 integer elapsed_cycles=0;
 always #5 clk=~clk;
 nexys4ddr_aes_top aes(.CLK100MHZ(clk && !aes_reported),.CPU_RESETN(resetn),.LED(aes_led));
 nexys4ddr_coremark_top coremark(.CLK100MHZ(clk && !core_reported),.CPU_RESETN(resetn),.LED(core_led));
 nexys4ddr_embench_top embench(.CLK100MHZ(clk && !emb_reported),.CPU_RESETN(resetn),.LED(emb_led));
 initial begin repeat(10)@(negedge clk);resetn=1;end
 always @(negedge clk)if(resetn)begin
  elapsed_cycles=elapsed_cycles+1;
  if(elapsed_cycles%100000==0)begin
   $display("PROGRESS cycles=%0d aes_led=%h core_led=%h emb_led=%h core_pc=%h",elapsed_cycles,aes_led,core_led,emb_led,coremark.board_system.system.cpu.reg_pc);$fflush;
  end
  if(aes_led[1] || aes_led[2] || core_led[1] || core_led[2] || emb_led[1] || emb_led[2])begin
   $display("FAIL: FPGA firmware status aes=%h core=%h embench=%h",aes_led,core_led,emb_led);$finish;
  end
  if(aes_led[0] && !aes_reported)begin aes_reported=1;$display("PASS: AES FPGA image");$fflush;end
  if(core_led[0] && !core_reported)begin core_reported=1;$display("PASS: CoreMark FPGA image");$fflush;end
  if(emb_led[0] && !emb_reported)begin emb_reported=1;$display("PASS: Embench CRC32 FPGA image");$fflush;end
  if(aes_led[0] && core_led[0] && emb_led[0])begin $display("PASS: all synthesis-time firmware images");$finish;end
 end
 initial begin #2000000000;$display("FAIL: FPGA image timeout");$finish;end
endmodule

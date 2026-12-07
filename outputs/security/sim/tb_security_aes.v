`timescale 1ns/1ps
module tb_security_aes;
 reg clk=0,resetn=0;
 always #5 clk=~clk;
 wire [3:0] done,trap;
 wire [31:0] result[0:3];
 genvar m;
 generate for(m=0;m<4;m=m+1) begin:modes
  soc_top #(.MEMORY_BYTES(131072),.SECURITY_MODE(m),
  .FIRMWARE_FILE("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/benchmarks/fpga_images/aes_like/firmware.mem")) dut(
 .clk(clk && !(done[m]===1'b1)),.resetn(resetn),.done(done[m]),.trap(trap[m]),.result(result[m]));
 end endgenerate
 integer j;
 initial begin
  repeat(5) @(negedge clk);resetn=1;
  wait(&done);#1;
  for(j=0;j<4;j=j+1) if(result[j]!==0 || trap[j]) $fatal(1,"AES failed mode %d",j);
  $display("PASS unchanged AES-like FPGA firmware on real PicoRV32 in all four security modes");$finish;
 end
 always @(posedge clk) if(resetn && |trap) $fatal(1,"CPU trap");
 initial begin #200000000;$fatal(1,"AES timeout");end
endmodule

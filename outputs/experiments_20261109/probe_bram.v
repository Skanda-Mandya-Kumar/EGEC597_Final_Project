module probe_bram(input wire clk,resetn,valid,input wire [31:0]addr,wdata,
 input wire [3:0]wstrb,output wire ready,output wire [31:0]rdata);
 backing_memory #(.WORDS(32768),.LATENCY(10),.RESTORE_ON_RESET(1),
 .INIT_FILE("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/benchmarks/fpga_images/aes_like/firmware.mem")) dut(
 .clk(clk),.resetn(resetn),.valid(valid),.addr(addr),.wdata(wdata),.wstrb(wstrb),.ready(ready),.rdata(rdata));
endmodule

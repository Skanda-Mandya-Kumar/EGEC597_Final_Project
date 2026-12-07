module nexys4ddr_embench_top(input wire CLK100MHZ,CPU_RESETN,output wire [7:0] LED);
nexys4ddr_top #(.WORKLOAD_ID(3),.MEMORY_BYTES(131072),.FIRMWARE_FILE("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/benchmarks/fpga_images/embench_crc32/firmware.mem")) board_system(
 .CLK100MHZ(CLK100MHZ),.CPU_RESETN(CPU_RESETN),.LED(LED));
endmodule

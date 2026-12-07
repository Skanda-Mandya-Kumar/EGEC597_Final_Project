module nexys4ddr_aes_uart_top(
 input wire CLK100MHZ,CPU_RESETN,output wire [7:0] LED,output wire UART_TX);
 nexys4ddr_uart_top #(.WORKLOAD_ID(1),.FIRMWARE_FILE("C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/benchmarks/fpga_images/aes_like/firmware.mem")) board_system(
 .CLK100MHZ(CLK100MHZ),.CPU_RESETN(CPU_RESETN),.LED(LED),.UART_TX(UART_TX));
endmodule

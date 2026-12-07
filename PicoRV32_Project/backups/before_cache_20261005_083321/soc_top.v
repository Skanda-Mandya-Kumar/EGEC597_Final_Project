`timescale 1ns / 1ps

module soc_top (
    input  wire        clk,
    input  wire        resetn,
    output wire        trap,
    output reg  [31:0] result,
    output reg         done
);

    wire        mem_valid;
    wire        mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    reg  [31:0] mem_rdata;

    // 256 words x 4 bytes = 1024 bytes of memory.
    reg [31:0] memory [0:255];
    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            memory[i] = 32'h00000013; // NOP

        // Small RV32I program, starting at address zero.
        memory[0] = 32'h00500093; // addi x1, x0, 5
        memory[1] = 32'h00700113; // addi x2, x0, 7
        memory[2] = 32'h002081b3; // add  x3, x1, x2
        memory[3] = 32'h10302023; // sw   x3, 256(x0)
        memory[4] = 32'h10002203; // lw   x4, 256(x0)
        memory[5] = 32'h100002b7; // lui  x5, 0x10000
        memory[6] = 32'h0042a023; // sw   x4, 0(x5)
        memory[7] = 32'h0000006f; // jal  x0, 0: loop forever
    end

    picorv32 #(
        .PROGADDR_RESET(32'h00000000),
        .ENABLE_REGS_16_31(1),
        .COMPRESSED_ISA(0),
        .ENABLE_MUL(0),
        .ENABLE_DIV(0),
        .ENABLE_IRQ(0),
        .ENABLE_PCPI(0)
    ) cpu (
        .clk(clk),
        .resetn(resetn),
        .trap(trap),

        .mem_valid(mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(mem_ready),
        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),

        .pcpi_wr(1'b0),
        .pcpi_rd(32'b0),
        .pcpi_wait(1'b0),
        .pcpi_ready(1'b0),
        .irq(32'b0)
    );

    // Registered memory response.
    // ready is asserted for one cycle for each accepted transaction.
    always @(posedge clk) begin
        if (!resetn) begin
            mem_ready <= 1'b0;
            mem_rdata <= 32'b0;
            result    <= 32'b0;
            done      <= 1'b0;
        end else begin
            mem_ready <= 1'b0;

            if (mem_valid && !mem_ready) begin
                if (mem_addr < 32'd1024) begin
                    mem_ready <= 1'b1;
                    mem_rdata <= memory[mem_addr[9:2]];

                    if (mem_wstrb[0])
                        memory[mem_addr[9:2]][7:0]
                            <= mem_wdata[7:0];

                    if (mem_wstrb[1])
                        memory[mem_addr[9:2]][15:8]
                            <= mem_wdata[15:8];

                    if (mem_wstrb[2])
                        memory[mem_addr[9:2]][23:16]
                            <= mem_wdata[23:16];

                    if (mem_wstrb[3])
                        memory[mem_addr[9:2]][31:24]
                            <= mem_wdata[31:24];

                end else if (mem_addr == 32'h10000000) begin
                    mem_ready <= 1'b1;
                    mem_rdata <= result;

                    if (mem_wstrb == 4'b1111) begin
                        result <= mem_wdata;
                        done   <= 1'b1;
                    end
                end
            end
        end
    end

endmodule
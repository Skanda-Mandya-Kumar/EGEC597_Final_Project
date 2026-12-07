`timescale 1ns / 1ps

module tb_soc;

    reg clk = 1'b0;
    reg resetn = 1'b0;

    wire trap;
    wire [31:0] result;
    wire done;

    soc_top dut (
        .clk(clk),
        .resetn(resetn),
        .trap(trap),
        .result(result),
        .done(done)
    );

    // 10 ns clock period = 100 MHz.
    always #5 clk = ~clk;

    initial begin
        // Hold reset for ten clock cycles.
        repeat (10) @(posedge clk);

        // Release reset away from the rising edge.
        @(negedge clk);
        resetn = 1'b1;
    end

    initial begin
        wait (resetn == 1'b1);

        // Allow up to 2000 clock cycles.
        repeat (2000) begin
            @(negedge clk);

            if (trap)
                $fatal(1, "FAIL: CPU entered the trap state.");

            if (done) begin
                if (result !== 32'd12)
                    $fatal(1, "FAIL: Expected 12, got %h.", result);

                $display("PASS: PicoRV32 calculated 5 + 7 = %0d",
                         result);
                $finish;
            end
        end

        $fatal(1, "FAIL: Simulation timed out.");
    end

endmodule
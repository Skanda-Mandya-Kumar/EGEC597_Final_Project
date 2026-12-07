Verification performed on 2026-10-23:

- Vivado 2021.1 xvlog accepted all new Verilog modules and the updated SoC, existing CPU and backing memory.
- Python parser tests passed: decoded counter values, derived rates, full 64-bit integer preservation, and corrupted-checksum rejection.
- Python capture script byte-compilation passed.
- Vivado xelab reached generated C compilation and failed with XSIM 43-3409. UART serial waveform simulation has not completed in this environment.
- Clocking Wizard generation, synthesis, implementation timing, bitstream generation and physical FPGA UART capture have not been verified here. Follow README on the board and inspect final timing.

No FPGA measurements or example measurement workbook were generated. Excel files are created only when running the capture program.

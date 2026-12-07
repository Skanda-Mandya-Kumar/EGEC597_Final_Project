# Verification — 2026-11-09

Passed using the project's portable Icarus Verilog simulator:

- Detector exact state progression, quiet-window hysteresis, escalation/recovery counters.
- Baseline, always-random and always-partitioned control outputs without traffic.
- Cache lookup and victim bounds under partitioning, including pseudo-random replacement.
- Dirty-line preservation when enabling and disabling partitions, with readback after eviction.
- End-to-end monitor/cache pressure trace: Normal → Alert → Hardened → Alert → Normal, with two allocation flushes.
- UART waveform decoding and XOR-checksum validation by the actual PC capture parser, for legacy PICO1 and security PICO2 reports.
- Existing Python parser tests: decimal rates, full 64-bit integer preservation and corrupted-frame rejection.

Vivado 2021.1 xvlog accepted all changed RTL and new testbench files. Python byte-compilation passed. Setup Tcl was executed against command stubs to check parsing and filename list handling with the space in SKANDA MK; this is not an actual Vivado IP-generation check.

The unchanged AES-like FPGA firmware also PASSED on the actual PicoRV32 RTL in all four modes (baseline, always-random, always-partitioned, adaptive). See tb_security_aes.log. This full CPU simulation takes several minutes; the runner allows 600 seconds per test. These are RTL simulation results, not physical FPGA measurements.

No new synthesis utilization, routed timing, bitstream or physical-board security measurement has been produced in this session. CoreMark and Embench security-mode benchmark measurements must still be collected. Directed test traces and UART examples are synthetic validation stimuli, not FPGA results or proof of attack resistance.


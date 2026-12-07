# Verification and collection status

No physical 12-session dataset has been collected. COM10 returned Access denied from this execution environment. The supplied workbook is an empty collection/report template with all missing runs explicitly labeled. Existing historical single-run captures were not imported as new security-mode results.

Passed:

- Memory image restoration, normal writes, second reset and last-word boundary in Icarus simulation.
- Three actual PicoRV32 RTL executions of the built-in demo with restoration and distinct execution IDs.
- Existing monitor escalation/recovery, dirty-line partition changes, bounds and data-readback regression tests.
- Simulated UART waveform decoded by the real PC parser, including PICO3 mode and execution IDs.
- Distinct-run deduplication and exclusion of the first observed run.
- Simulated-clock capture test spanning 120 seconds, selecting 60 unique executions rather than 121 snapshots. Synthetic test data are temporary, never part of the real workbook.
- Wrong-mode rejection and preservation of an earlier complete capture when a retry is incomplete.
- Workbook positive and negative overhead calculations and unavailable result for a zero baseline, using temporary in-memory test inputs restored before export.
- Workbook formula error scan and visual previews. Twelve experiment tabs and Comparison are present.

Vivado 2021.1 xvlog accepted the updated restore, repeat, SoC, UART and wrapper RTL. Actual synthesis, block-memory inference/utilization, routed timing, 12-bitstream export/programming and physical 120-second sessions remain to be run locally. The repeat fixture adds an initial-image ROM equally to all modes. Its cost must be distinguished from the security monitor's cost in resource comparisons.

The earlier unchanged AES firmware regression passed in all four security modes before this repeat harness was added. It is not a substitute for testing the final repeated-run images or recording the physical board.

## BRAM mapping fix verified in Vivado

After the reported UTLZ-1 failure, backing_memory was corrected to use a single muxed write address/data port with four byte enables. The final reset pipeline also prevents asynchronous-reset registers from feeding BRAM controls through reset-mux optimization. Simulation regressions, including byte writes and reset sequencing, passed again.

Vivado 2021.1 isolated memory synthesis: 63 RAMB36E1 cells, zero distributed RAM. Full AES mode-0 AUTO_REPEAT=1 synthesis: 5,526 LUTs total, 400 LUTs as memory (2.11% of the available 19,000), and 63 of 135 block-RAM tiles. Full-design optimization/default DRC completed with zero errors, no UTLZ-1 and no REQP-1839. One independent CFGBVS-1 warning remains. Reports are under bram_verification. This supersedes the earlier statement that no repeated-run synthesis had been performed for this representative configuration; the remaining configurations and all routed timing/hardware collection still require their normal builds.

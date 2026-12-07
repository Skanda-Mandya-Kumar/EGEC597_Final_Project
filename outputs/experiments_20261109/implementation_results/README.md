# PicoRV32 implementation results

Implementation_Comparison.xlsx contains the side-by-side comparison and one detailed tab for each of the 11 routed workload/security-mode combinations. The individual folder contains 11 standalone Excel workbooks, one per routed combination. Mode 0 is baseline, 1 random replacement, 2 way partitioning, and 3 adaptive.

The Comparison tab now has expanded sections below the original overview: setup/WNS/TNS (row 28), hold/WHS/THS (44), pulse-width/WPWS/TPWS (60), constraint coverage (76), additional routed resources (92), critical-path delays (108), all clock definitions (124) and metric definitions (162). Negative slack totals and failing-endpoint counts are explicitly zero for all 11 implemented runs. The original overview and individual run sheets were preserved.

Each detailed report includes setup/hold/pulse-width timing, failing and total endpoints, CPU clock period/frequency, unconstrained and false-pathed endpoints/ports, synthesis versus routed resource usage, device capacity and utilization, the worst reported setup path and its logic/routing delays, and DRC rule counts/descriptions.

The source files were copied without modification from the per-combination reports exported by the existing build workflow. original_reports groups them by workload/mode. implementation_data.json contains their SHA-256 hashes, report metadata and extracted values; implementation_comparison.csv is a flat export for analysis. No other run's values were substituted for missing data.

All 11 routed reports meet setup, hold and pulse-width timing at a 20 ns CPU clock period (50 MHz). All have zero DRC errors and one CFGBVS-1 configuration-voltage warning. The smallest setup WNS is 0.376 ns for Embench mode 2. Embench mode 3 has a synthesis report only; its routed values are deliberately unavailable, and no standalone implementation workbook was fabricated for it.

LUT/register overhead is calculated relative to mode 0 of the SAME workload. These are whole-design counts, including CPU, cache, UART and the memory-restore/repeat harness. They are not an isolated security-monitor gate count. Negative area differences from synthesis/placement optimization are retained. BRAM counts differ between workloads because their initialized memory images differ; compare within each workload.

WNS is timing margin against the configured clock, not workload runtime slowdown or a measured maximum frequency. The false-pathed I/O listed in each detailed report is outside normal setup/hold analysis. Timing closure does not itself establish attack resistance.

Power and build-duration data are unavailable because no per-combination power reports or duration logs were retained in these exports. No zero or synthetic estimate was used in their place.

Verification: timing-summary numeric values agree with each report's textual pass/fail statement; clock identification, routed design state and key utilization fields were checked. All summary LUT/register/BRAM/slack cells and baseline-relative LUT formulas were checked against the extracted source data. Formula-error scanning found no errors. Every master-workbook sheet was rendered for visual review. The standalone files use the same verified layout and inputs; their saved XML was checked for formula error cells. Excel desktop recalculation was not separately exercised.

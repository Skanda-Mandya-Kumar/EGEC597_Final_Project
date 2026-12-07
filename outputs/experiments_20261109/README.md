# Collect 3 workloads × 4 modes, with repeated executions for at least 120 seconds each

The experiment design is installed in your existing PicoRV32 project. It runs the SAME AES-like, CoreMark and Embench CRC32 firmware images as before. Each completed program is held for two seconds for UART reporting, then the CPU/cache/monitor are reset and the original memory image is restored before the next execution. UART remains running and carries a persistent report sequence plus a distinct execution ID.

The final workbook contains **Comparison + 12 separate workload/mode worksheets**. Each experiment sheet contains one row per completed execution and all original UART snapshots below it. Repeated snapshots of one execution are counted once. The first observed execution is excluded because it may have started before capture. Every usable session must span at least 120 seconds, include at least two new completed executions, and have no gap over five seconds between valid UART reports.

No new FPGA results have been collected from this environment. COM10 returned Access denied when tested. The workbook initially marks all 12 captures missing. Your older recordings are preserved and are not relabeled as these new experiments.

## 1. Build the 12 bitstreams in Vivado

Open your existing picorv32_demo project. In **Window → Tcl Console**, run:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/experiments_20261109/build_all.tcl}
```

This adds the new benchmark_repeat.v module, uses the updated UART/memory RTL, creates/reuses clk_50m, and synthesizes/implements all combinations. It stops on build or setup/hold timing failure. It exports named .bit files to `outputs/experiments_20261109/bitstreams`, with timing, utilization and DRC reports in `reports`. It does not program the board yet. Compilation may take substantial time; do not assume that FPGA resource use or timing has been established until these runs finish.

| Mode | Name | Protection |
|---|---|---|
| 0 | Baseline | LRU, all four ways |
| 1 | Random | Pseudo-random replacement, all four ways |
| 2 | Partition | LRU, fixed two-plus-two address-domain partition |
| 3 | Adaptive | LRU Normal; random Alert; random + partition Hardened |

Common settings: 50 MHz CPU/cache clock, 16 sets, 4 ways, 16-byte lines, memory latency 10, 128 KB backing RAM, two ways per domain, domain address bit 16; detector window 128, miss limit 64, eviction limit 16, recovery three quiet windows. The build script explicitly fixes these settings for every image. Do not mix images with different settings in this comparison.

AUTO_REPEAT=1 also enables a 128 KB initial-image ROM to restore the RAM before each repetition. This experiment harness adds storage in all four modes. Its restore delay, CPU startup and two-second reporting holds are outside the firmware's measured interval. Compare interval execution time, not USB arrival timestamps or report-hold time. Inspect Vivado BRAM use: this extra ROM is part of the collection harness, not intrinsic security-monitor overhead. AUTO_REPEAT=0 retains the earlier single-run behavior.

The input clock XDC remains 10 ns. The Clocking Wizard generates the actual 50 MHz internal clock.

## 2. Prepare COM10 and your Python environment

Connect/power the board through PROG/UART USB. Close PuTTY, Tera Term, any old capture process or other program using COM10. Excel should be closed while the report is refreshed.

In **Command Prompt**:

```bat
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\experiments_20261109"
..\uart\.venv\Scripts\python.exe experiment.py ports
```

The existing virtual environment supplies pyserial. If it is missing, create it using the previous UART tutorial and requirements.txt. Workbook generation uses the Codex bundled Node/artifact runtime already available on this PC; runtime.json records its executable. If a later Codex runtime update removes that path, update runtime.json to the newly installed bundled Node executable.

## 3. Collect all 12 sessions automatically

When all bitstreams have built successfully, disconnect/close the Hardware Manager target in the Vivado GUI so the batch programmer can connect. Leave the board powered. Run:

```bat
..\uart\.venv\Scripts\python.exe run_suite.py --port COM10 --seconds 120
```

To omit the unavailable Embench mode-3 image and collect the other 11 sessions:

```bat
..\uart\.venv\Scripts\python.exe run_suite.py --port COM10 --seconds 120 --skip embench:3
```

This checks only the 11 selected images and requires at least 22 minutes of recording. Embench mode 3 remains unavailable in the comparison; it is not estimated from another mode. Use `--dry-run` to check the selected files without programming.

The script programs AES mode 0, captures at least 120 seconds, then repeats modes 1–3 and the other two workloads. **Do not press CPU RESET during a session.** Automatic restart is already enabled. The total recording time is at least **24 minutes**, plus programming and report generation. A new program starts automatically after each result hold.

The script stops if programming fails, the UART bitstream reports the wrong workload/mode/clock, a benchmark fails/traps, data coverage is inadequate or the board is reset during recording. Raw evidence is kept even for interrupted sessions. Fix the issue and rerun the same command to resume; completed captures matching the current bitstream hash are skipped. Use `--fresh` to collect another whole dataset. This is not an automatic attack test.

## Manual alternative: program and collect one combination

In the Vivado Tcl Console, for example:

```tcl
set workload aes
set mode 0
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/experiments_20261109/program_one.tcl}
```

Then in Command Prompt:

```bat
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload aes --mode 0 --seconds 120
```

Repeat with workload `aes`, `coremark`, `embench`, and each mode 0, 1, 2, 3, programming the matching image before capture. All 12 capture combinations:

```bat
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload aes --mode 0 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload aes --mode 1 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload aes --mode 2 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload aes --mode 3 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload coremark --mode 0 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload coremark --mode 1 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload coremark --mode 2 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload coremark --mode 3 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload embench --mode 0 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload embench --mode 1 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload embench --mode 2 --seconds 120
..\uart\.venv\Scripts\python.exe experiment.py collect --port COM10 --workload embench --mode 3 --seconds 120
```

These are individual capture commands, not a replacement for programming each matching image. The run_suite.py command handles both programming and capture.

## 4. Open your results

`Cache_Security_Comparison.xlsx` in this folder is rebuilt after each collection. It has a Comparison tab and 12 separate tabs named AES_M0 through Embench_M3. The side-by-side tab compares mean interval runtime/cycles, hits, misses, rates, evictions, stalls, writebacks, monitor transitions, suspicious windows, flushes and runtime standard deviation.

Runtime overhead is calculated, not pre-filled:

`(mean protected runtime / mean baseline runtime - 1) × 100%`

Each workload is compared with its OWN mode-0 baseline, using the same clock and workload size. Negative overhead is allowed if the protected policy happens to improve performance. A partition can also create a substantial slowdown by reducing available capacity; results must determine the conclusion. Repeated executions reset to the same initial memory and deterministic LFSR seed, so identical results and zero observed standard deviation are possible. They are repeated hardware executions, not independent random-seed trials.

Sessions are saved under `sessions/<workload>_m<mode>_<UTC timestamp>/`, with frames.csv, uart.raw.txt and session.json. The mode/run IDs are transmitted by the FPGA in PICO3 frames, rather than inferred from filenames. The latest completed session is used for each combination; an incomplete retry does not overwrite a previous complete capture. Keep the full session directories with the workbook for reproducibility.

To rebuild the report later:

```bat
..\uart\.venv\Scripts\python.exe experiment.py report
```

If Excel is holding the workbook open, close it and run that command again. The raw CSV/JSON data remain saved even if workbook generation fails.

## What you can conclude

Measured time overhead establishes the performance cost for these workloads and settings. Monitor transitions and defense flags establish which controls operated. Neither is a measurement of reduced attack success. For the professor, report: "The measured overhead was X%; the random/partition controls operated as recorded. Attack resistance has not yet been measured." Fill X only from the completed comparison.

The current partitions are lower/upper memory-address regions, not trusted process identities. Random replacement uses the existing predictable 16-bit LFSR. Legitimate cache pressure can activate the monitor. A separate controlled attacker/victim experiment is needed to establish a security benefit. No benchmark result is fabricated or adjusted to imply a small slowdown.

## Verification

Run `python test_experiments.py` for memory restore, repeated PicoRV32 execution, cache-monitor regressions, UART waveform-to-parser validation and distinct-run selection. Its synthetic data stay in test_artifacts and are never included in the real 12-session workbook. Vivado compilation, routed timing, BRAM inference/resource use and physical collection still need to be checked on the final repeated-run bitstreams. Previous single-run AES tests do not establish these new repeated-run FPGA results.

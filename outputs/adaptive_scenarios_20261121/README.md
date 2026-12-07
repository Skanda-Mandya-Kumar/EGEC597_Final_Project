# Adaptive cache: escalation and recovery simulations

The completed run is `run_20261122T024343_812766Z`. Its 21 scenario simulations passed: six traffic scenarios with three seeds each, plus three actual PicoRV32 firmware executions. An additional threshold boundary test passed. The directory timestamp is UTC; the run took place November 21 locally.

## Run from Windows CMD

```bat
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\adaptive_scenarios_20261121"
python run_scenarios.py --seeds 3 --vcd
```

Each invocation chooses a fresh seed. Addresses, read/write masks, data, ordering and traffic duration vary within the scenario constraints. The seed and RTL hashes are recorded in `manifest.json`. Reproduce the supplied run with `python run_scenarios.py --seed 469364558 --seeds 3 --vcd`. This runner uses the existing portable Icarus installation under `work/toolchain/iverilog`; it does not require new Python packages.

## What triggers the monitor

The default observation window is **128 cache lookups**, not 128 clock cycles. A completed window is suspicious only when **misses >= 64 AND evictions >= 16**. One suspicious window moves Normal (0) to Alert (1); another moves Alert to Hardened (2). Three consecutive non-suspicious windows reduce protection by one level. Six such windows can therefore recover from Hardened to Normal. Suspicious windows interrupt that quiet-window streak.

Normal uses the configured regular policy. Alert enables random replacement. Hardened enables random replacement and address-domain way partitioning. On this four-way cache, the lower and upper memory domains receive two ways each. This is address-based partitioning, not process isolation. Dirty data is written back and the cache invalidated when the partition allocation changes; the requested and applied partition signals can differ while this completes.

New `SEC_IDLE_CYCLES=50000000` also reduces the level once per second of true inactivity at 50 MHz. A busy cache request or partition flush does not count as idle. The tests accelerate this to 4096 cycles per level (81.92 microseconds), without changing the 128/64/16/3 window thresholds. Reaching Normal after idle still allows time for the partition-removal flush.

New `SEC_MONITOR_ALWAYS_ON=1` keeps protection running before/after benchmark measurement. Stopping performance counters no longer freezes the security monitor. All four UART top modules expose these parameters. Setting ALWAYS_ON to 0 restores the previous measurement-gated behavior.

## Completed scenarios

| Case | Traffic | Observed state path, all three seeds |
|---|---|---|
| 0 | Randomized working set that fits | Normal throughout |
| 1 | One pressure burst, then locality | Normal -> Alert -> Normal |
| 2 | Persistent same-set pressure, then quiet accesses | Normal -> Alert -> Hardened -> Alert -> Normal |
| 3 | Persistent pressure, then no accesses | Normal -> Alert -> Hardened -> Alert -> Normal |
| 4 | Two separated bursts with recovery | Normal -> Alert -> Normal -> Alert -> Normal |
| 5 | Benign streaming followed by locality | Normal -> Alert -> Hardened -> Alert -> Normal |
| CPU | Real generated RV32I firmware on PicoRV32 | Normal -> Alert -> Hardened -> Alert -> Normal |

All runs ended in Normal with partitioning disabled. Hardened scenarios checked that partitioning actually became active. Reads are checked against expected data, including dirty writebacks and byte writes. Boundary tests exercise 63 misses/16 evictions, 64 misses/15 evictions, and the inclusive 64/16 boundary, as well as disabled monitoring and outstanding activity during idle recovery.

Case 5 deliberately demonstrates a false positive: a miss/eviction heuristic cannot distinguish intent. These traces show working escalation and recovery, not proof of resistance to a real side-channel attack. Thresholds need calibration against normal AES/CoreMark/Embench traffic before claiming a useful false-positive rate or security/performance benefit.

The six directed scenarios inject transactions into the actual integrated cache by driving the PicoRV32 native interface in simulation. They do not force monitor levels. The separate CPU scenario uses the real PicoRV32 executing generated instructions, without a forced CPU bus. That firmware deliberately stops measurement while Hardened, then executes a quiet recovery phase; assertions prove recovery continues after measurement stops. Existing AES/CoreMark/Embench firmware is unchanged.

## Find and interpret the data

Open `run_20261122T024343_812766Z/scenario_comparison.csv` in Excel. Each scenario folder contains `accesses.csv`, `states.csv`, `windows.csv`, `summary.csv`, and a simulator log. These provide individual requests, time-dependent state, window decisions, and aggregate counters. CPU folders also include the generated `firmware.mem` and its manifest.

An example actual CPU run (seed 469364558) measured 104932 cycles, 8313 hits, 1255 misses, 1242 evictions, one writeback and 79008 stall cycles. Its complete boot/pressure/recovery execution lasted 185779 cycles, with four security transitions and two partition flushes. CPU performance counters cover the marked measurement interval; security transitions/flushes remain live through recovery. Do not divide these counters by the full execution time as if their scopes were identical. Directed-test counters instead cover their scenario through recovery, before final integrity readback.

Different traffic seeds yielded CPU misses 1222–1496 and evictions 1209–1483. All three CPU traces reached Hardened and recovered. Identical high-level state paths across seeds are expected; per-request traces differ. These are RTL simulation results, not physical FPGA measurements or timing reports.

## View waveforms and use Vivado

The supplied case-2 VCD is `run_20261122T024343_812766Z/sustained_then_quiet_seed469384572/waveform.vcd`. Open it in a VCD-capable viewer such as GTKWave. Inspect `security_level`, `security_random`, `security_partition_requested`, `security_partition`, `security_transitions`, `security_flushes`, the cache counters, and `monitor/idle_count`. Levels 0/1/2 mean Normal/Alert/Hardened.

For a separate Vivado simulation project, open Vivado 2021.1 and enter in its Tcl Console:

```tcl
set argv {2 469384572}
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/adaptive_scenarios_20261121/vivado_demo.tcl}
```

Use case 3 for idle recovery or case 1 for Alert only. The script creates `work/sec21/adaptive_demo.xpr`, adds the four required RTL files as Design Sources and `tb_adaptive_scenarios.v` as Simulation Sources, sets the simulation top, starts Behavioral Simulation, adds relevant waves and runs to completion. No XDC is needed for behavioral simulation. The script recreates this dedicated demo project; keep personal changes elsewhere.

**Local XSim limitation:** Vivado successfully analyzed the Verilog and performed static elaboration, but failed compiling generated `xsim_2.c` (XSIM 43-3409 / 43-3915). Therefore XSim runtime is unverified on this installation. See `vivado_demo.log`. The passing results above were produced by Icarus; do not present them as XSim runs. The script remains available for retry after repairing the local XSim toolchain.

The new monitor logic needs synthesis/implementation and a new bitstream before use on the board. Existing November 9 physical timing/utilization reports describe the older RTL and must not be relabeled as results for this change. No board was programmed for this simulation task.

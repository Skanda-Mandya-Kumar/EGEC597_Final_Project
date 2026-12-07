# Run the adaptive cache demonstration on Nexys 4 DDR

The final bitstream is already built: `board_reports/adaptive_demo.bit`. You can go directly to **Program the board** below. Vivado 2021.1 completed synthesis, routing and bitstream generation on November 21, 2026. At the generated 50 MHz fabric clock, routed setup WNS is +2.932 ns, hold WHS +0.090 ns and pulse-width WPWS +3.000 ns. TNS/THS/TPWS and failing endpoint counts are all zero; DRC reports zero violations. All internal endpoints are constrained. Reset, LEDs and UART have the documented asynchronous I/O false-path exceptions. These are results for this dedicated cache demo, not the CPU benchmark implementations. The board has not been programmed or physically tested by this build.

This is synthesizable Verilog, using the same cache/controller inside `soc_top.v`. The new hardware master replaces CPU requests only when `EXTERNAL_MASTER=1`. Existing benchmark tops default to 0 and still run PicoRV32. The dedicated demo holds the CPU in reset; synthesis may remove it. Thus this is a cache/monitor hardware demonstration, not an AES/CoreMark/Embench performance measurement. No testbench, force statement or Python process generates traffic on the board.

## Files

- `PicoRV32_Project/rtl/cache_board_stimulus.v`: hardware workload generator.
- `PicoRV32_Project/rtl/nexys4ddr_adaptive_demo_top.v`: 50 MHz board top, cache, LEDs and UART.
- `PicoRV32_Project/rtl/soc_top.v`: optional native-interface hardware master, default CPU behavior retained.
- `setup_board.tcl`: creates a separate project and imports RTL, clock IP and pin constraints.
- `build_board.tcl`: builds it, exports timing/utilization/DRC reports, checks setup/hold, then writes the bitstream.

## Create and build

1. Open Vivado 2021.1. Save and close any project you are editing.
2. Open **Window -> Tcl Console** and enter:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/adaptive_scenarios_20261121/build_board.tcl}
```

This builds a new project at `work/adaptive_board/adaptive_board.xpr`. It does not program the board. It recreates this dedicated project, so keep personal edits elsewhere. The FPGA part is `xc7a100tcsg324-1`; no Digilent board-part installation is required.

Alternatively source `setup_board.tcl` only, then click **Run Synthesis**, **Run Implementation**, inspect **Report Timing Summary**, and **Generate Bitstream**. Use top `nexys4ddr_adaptive_demo_top`. Keep the real 100 MHz input constraint; the clock wizard supplies the 50 MHz fabric clock. Do not relax DRC checks.

The automated build exports `outputs/adaptive_scenarios_20261121/board_reports/adaptive_demo.bit`, `timing.rpt`, `utilization.rpt` and `drc.rpt` if it succeeds. Check the build log and actual reports before claiming hardware timing closure.

If Windows Script Host reports `CScript Error: Loading your settings failed (Access is denied)` while launching project runs, close that batch session and use the direct flow after clock IP generation:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/adaptive_scenarios_20261121/build_board_direct.tcl}
```

Run this fallback in a fresh Vivado session with no project open. It reads the clock wizard's generated RTL, synthesizes/routes in-process and writes the same reports and bitstream without invoking Windows Script Host.

## Program the board

1. Power the Nexys 4 DDR and connect its **PROG/UART** USB port.
2. In Vivado select **Open Hardware Manager -> Open Target -> Auto Connect**.
3. Right-click **xc7a100t** and select **Program Device**.
4. Choose `adaptive_demo.bit` from `board_reports`, then click **Program**.
5. Press and release **CPU RESET** to restart the demo.

Programming SRAM is temporary; power cycling clears this image.

## Watch the demonstration

Five six-second phases repeat automatically (30 seconds per cycle):

| Phase on LED[2:0] | Traffic | Expected behavior |
|---|---|---|
| 1: 001 | Small hot working set | Normal |
| 2: 010 | Congruent pressure, about 100 accesses/second | Normal -> Alert -> Hardened |
| 3: 011 | Quiet hot-set accesses | Hardened -> Alert -> Normal |
| 4: 100 | Congruent pressure again | Normal -> Alert -> Hardened |
| 5: 101 | No new requests | Hardened -> Alert -> Normal |

LED[4:3] encodes the monitor level: 00 Normal, 01 Alert, 10 Hardened. LED5 is random replacement enabled. LED6 is actual partition enabled; this may lag a level change during the safe writeback/invalidate flush. LED7 is a sticky failure indicator: it should stay off. In phases 2/4 the generator checks that Hardened and actual partitioning were reached; in phases 3/5 it checks recovery. It also immediately reads back every cache write and verifies the written bytes, including partial-byte writes. This consumes returned data so Vivado retains real cache/backing memory; it is not an exhaustive memory integrity test.

The unchanged window thresholds are 128 accesses, at least 64 misses AND 16 evictions; three quiet windows reduce the level. True idle for 50 million cycles reduces one level. Alert is deliberately paced to remain visible on UART. The LFSR changes addresses, data and read/write choices continuously across phases and cycles; it is deterministic across identical resets and is not a cryptographic random generator.

## Record FPGA UART data

Use the existing Python environment containing pyserial and openpyxl. In Windows CMD:

```bat
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\uart"
.venv\Scripts\python.exe capture_uart.py --port COM10 --seconds 120 --label adaptive_board
```

The script prints its output path and saves CSV, raw UART text and an Excel workbook under `outputs/uart/captures`. UART is 115200 baud, 8N1. Workload ID 4 is `adaptive_cache_demo`. Capture includes hits, misses, evictions, writebacks, stalls, clock cycles, suspicious windows, state transitions, partition flushes and flush writebacks.

Counters accumulate continuously after one start marker; they do not reset between phases. Take adjacent-sample differences for interval statistics. `run_id` is the 30-second demonstration cycle index, not a new independent benchmark execution. Random=false/partition=false means Normal; random=true/partition=false is Alert or a Hardened transition waiting for its flush; random=true/partition=true means partitioned protection is active. Exact two-bit level and phase are available on the LEDs; the existing UART format reports enabled defenses rather than those two extra fields. Brief flush transitions may occur between one-second samples.

The generator deliberately creates suspicious pressure. It does not prove an attack was detected or stopped. Existing real benchmark tops remain available for measuring CPU workloads with the monitor enabled.

## Verification

`python test_board.py` passed two complete cycles against the real cache and monitor with shortened phase/idle timers. The test preserves the monitor's real 128/64/16/3 window thresholds and uses the same pressure pacing ratio. It asserts all three security levels are seen, expected protection/recovery is present at phase endpoints, and the measurement counter starts. Existing memory restoration, repeated CPU execution, reset, monitor, partition/writeback and UART regression tests also passed. The actual PicoRV32 stress firmware still passes escalation/recovery and memory self-check after the optional master interface change.

A second simulation deliberately corrupts readback data and verifies that the hardware checker sets its failure indicator. Both the normal and injected-fault logs are under `board_test`.

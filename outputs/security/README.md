# Integrated cache security monitor — Nexys 4 DDR / PicoRV32

For automatic repeated executions and the 12-session comparison, use outputs/experiments_20261109/README.md. Current UART tops emit PICO3 (mode and run IDs); the parser retains PICO1/PICO2 compatibility. benchmark_repeat.v is now a source dependency; AUTO_REPEAT defaults to 0 unless the new experiment build selects 1.

The monitor is installed in your existing project, in Verilog only. The cache remains inside soc_top.v. The new cache_security_monitor.v observes lookup events and supplies random_enable and partition_enable controls. It is not in the CPU memory response combinational path. The existing CPU and all three benchmark firmware images are unchanged. UART tops retain the 50 MHz Clocking Wizard from your previous UART setup.

## Modes

| SECURITY_MODE | Experiment | Replacement | Way allocation |
|---|---|---|---|
| 0 | Baseline | POLICY (default LRU) | All ways |
| 1 | Defense 1 | Pseudo-random, always enabled | All ways |
| 2 | Defense 2 | POLICY | Partitioned, always enabled |
| 3 | Adaptive | POLICY in Normal; pseudo-random in Alert/Hardened | Partitioned in Hardened |

The UART workload tops default to mode 3. Existing non-UART tops continue to default to mode 0 through soc_top, preserving their baseline behavior. Use POLICY=0 for the intended unprotected LRU baseline; POLICY=2 explicitly selects pseudo-random even in Normal. Invalid cache ways are filled before a valid victim is replaced, in every mode.

## 1. Add the monitor to Vivado

Open your existing picorv32_demo project and choose **Window → Tcl Console**. Run:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/security/setup_security.tcl}
```

This adds cache_security_monitor.v and the current UART/SoC RTL, reuses/creates clk_50m IP, and selects the AES UART top. It does not run synthesis or program the FPGA. If you previously checked "Copy sources into project", ensure Vivado is using the updated files under PicoRV32_Project/rtl, not older imported copies. Remove old duplicate module references, then add the updated originals. There must be one soc_top and one uart_metrics definition.

Updated source files:

- rtl/cache_security_monitor.v — detector and adaptive state machine.
- rtl/soc_top.v — dynamic replacement, allowed-way checks, safe flush FSM, event signals and counters.
- rtl/nexys4ddr_uart_top.v — integration and telemetry.
- rtl/nexys4ddr_aes_uart_top.v, nexys4ddr_coremark_uart_top.v, nexys4ddr_embench_uart_top.v — selectable experiment parameters.
- rtl/uart_metrics.v — optional extended security UART report.
- outputs/uart/capture_uart.py — supports both old PICO1 and new PICO2 reports.

Original RTL is backed up in PicoRV32_Project/backups/before_security_20261109. Legacy build scripts now include the new monitor dependency.

## 2. Select benchmark and experiment

For AES adaptive, run:

```tcl
set_property top nexys4ddr_aes_uart_top [get_filesets sources_1]
set_property generic {SECURITY_MODE=3 POLICY=0} [get_filesets sources_1]
update_compile_order -fileset sources_1
```

Change only SECURITY_MODE for the other experiments:

```tcl
# Baseline
set_property generic {SECURITY_MODE=0 POLICY=0} [get_filesets sources_1]
# Defense 1: random replacement
set_property generic {SECURITY_MODE=1 POLICY=0} [get_filesets sources_1]
# Defense 2: way partitioning
set_property generic {SECURITY_MODE=2 POLICY=0} [get_filesets sources_1]
# Adaptive
set_property generic {SECURITY_MODE=3 POLICY=0} [get_filesets sources_1]
```

Run ONE selection before building; these commands replace the previous generic setting, so the last selection wins. For CoreMark select nexys4ddr_coremark_uart_top; for Embench select nexys4ddr_embench_uart_top. The firmware files remain the same AES-like, CoreMark and Embench CRC32 programs used previously.

GUI alternative: **Settings → General → Generic/Parameters**, set the top-level parameters, and right-click the desired top in Sources → **Set as Top**. Alternatively edit the SECURITY_MODE default in that workload's wrapper. Tcl generic overrides take precedence over source defaults; clear stale overrides before relying on edited defaults.

After every configuration change: **Reset synthesis/implementation → Run Synthesis → Run Implementation → inspect timing → Generate Bitstream → Program Device**. Both setup and hold timing must pass. Keep the input clock constraint at 10 ns; clk_50m generates the real 50 MHz internal clock. New resource use and routed timing require a fresh Vivado report; neither has been measured here.

## 3. What partitioning means in this project

Default configuration: SETS=16, WAYS=4, LINE_BYTES=16, PARTITION_WAYS=2, DOMAIN_BIT=16.

- Domain 0: addresses 0x00000000–0x0000FFFF → ways 0 and 1 of every set.
- Domain 1: addresses 0x00010000–0x0001FFFF → ways 2 and 3 of every set.
- Both instruction fetches and data requests use the address rule. This is not instruction/data partitioning.
- Each domain gets 512 bytes of the 1024-byte cache. The backing memory stays 128 KB.
- Both hit lookup and victim selection enforce allowed ways. Replacement metadata is updated within the selected domain. FIFO has separate domain pointers.

These are **address domains, not processes or trusted/untrusted software identities**. PicoRV32 currently supplies no process/domain tag. Programs can access both address regions, so this alone does not enforce software access permissions. The rule is suitable for studying allocation and interference in your current single-core project. To claim isolation between victim and attacker programs, you need an externally enforced domain identity and access permissions, plus an explicit threat model and attack experiments.

When partitioning turns on OR off, the cache finishes its current request, pauses new cache requests, writes every dirty line back, invalidates all lines, resets replacement metadata, and then applies the new allocation. Random replacement changes are latched at request acceptance and need no flush. A full flush prevents inaccessible dirty lines or duplicate stale copies when allocation changes. It adds observable stalls; those are real protection overhead, included in interval cycles/stalls if the transition occurs inside the benchmark interval.

Physical WAYS is a build-time parameter. The monitor changes **which ways a domain can use**, not the physical number of FPGA RAMs/registers at runtime. Changing WAYS, SETS, LINE_BYTES, split size or the address rule requires rebuilding. They are now exposed at each UART workload top.

Example build configuration (all parameters are on the selected top):

```tcl
set_property generic {SECURITY_MODE=3 SETS=16 WAYS=4 LINE_BYTES=16 POLICY=0 PARTITION_WAYS=2 DOMAIN_BIT=16 SEC_WINDOW=128 SEC_MISS_LIMIT=64 SEC_EVICT_LIMIT=16 SEC_QUIET_WINDOWS=3} [get_filesets sources_1]
```

Require WAYS >= 2 for security experiments and 1 <= PARTITION_WAYS < WAYS. Unequal splits are supported. DOMAIN_BIT must lie above the cache-line byte offset; keep it inside the address range actually used by the workload to exercise both domains. Sets and line size retain the existing power-of-two restrictions.

## 4. Adaptive detector

The detector samples completed classification events (one event per cache lookup, not one per stall cycle). It counts accesses, misses and evictions within a window. It uses comparisons and small counters, without a second cache, shadow tag array or divider.

Defaults:

| Parameter | Default | Interpretation |
|---|---|---|
| SEC_WINDOW | 128 | Lookups per complete observation window |
| SEC_MISS_LIMIT | 64 | At least this many misses |
| SEC_EVICT_LIMIT | 16 | AND at least this many valid-line replacements |
| SEC_QUIET_WINDOWS | 3 | Quiet complete windows per recovery step |

A suspicious window advances one level: Normal → Alert → Hardened. Hardened remains Hardened under pressure. A suspicious window clears the quiet streak. Three consecutive non-suspicious windows reduce one level, so recovery from Hardened through Alert to Normal takes six quiet windows with default settings. The monitor starts sampling after the firmware's existing measurement-start marker and stops at its stop marker. It does not decay on an idle CPU, because no request windows complete then. Fixed defense controls are independent of sampling and remain enabled from reset, with requests held during initial partition setup.

These thresholds measure **cache pressure**, not malicious intent. Legitimate streaming workloads can trigger them, and some attacks will not. Your benchmarks are performance workloads, not attack detectors/tests. Do not lower thresholds only to manufacture apparent security improvement. Calibrate against baseline distributions; evaluate false positives and separate controlled conflict traces. A directed testbench is provided that deliberately produces pressure and verifies all adaptive transitions.

The current pseudo-random source is the existing deterministic 16-bit LFSR, reset seed 0xACE1. It is lightweight and reproducible for experiments, but is predictable and is not a cryptographic random source or a proven side-channel defense. In particular, replacing LRU with random replacement does not by itself establish attack resistance. See [Systematic Evaluation of Randomized Cache Designs against Cache Occupancy](https://arxiv.org/abs/2310.05172) for why security must be tested against a concrete attack model rather than inferred from randomization.

## 5. Capture results separately

Your existing Python virtual environment can be reused. In **Command Prompt**:

```bat
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\uart"
.venv\Scripts\python.exe capture_uart.py --list-ports
.venv\Scripts\python.exe capture_uart.py --port COM5 --label aes_adaptive_4way_2plus2_50mhz --seconds 60
```

Replace COM5 with the actual board port. Program the matching bitstream first, start capture, then press CPU RESET. Repeat for modes 0–3 and each benchmark, with distinct labels. Run multiple resets/captures per configuration for comparisons. If the virtual environment does not exist, follow outputs/uart/README.md's dependency installation steps, using `python -m venv .venv` and `.venv\Scripts\python.exe -m pip install -r requirements.txt`.

The capture program still writes XLSX, CSV and raw text under outputs/uart/captures. Existing columns remain, plus:

| New column | Meaning |
|---|---|
| random_enabled | Actual current random-replacement control |
| partition_enabled | Actual partition allocation, true only after flush completes |
| security_transitions | Adaptive state changes since reset, including recovery |
| suspicious_windows | Windows meeting both thresholds during measurement |
| partition_flushes | Full-cache partition transition sweeps started since reset |
| flush_writeback_lines | Dirty lines written back by those sweeps |

The extended frame starts PICO2; the updated parser also accepts older PICO1 frames, leaving new counter columns empty for them. Telemetry counters are 32-bit and wrap modulo 2^32; existing performance counters are 64-bit. Fixed-mode initialization can contribute one partition flush before the measured interval. Security counters are cumulative since reset, not benchmark-counter differences. The detector stops at benchmark end; a partition transition already pending may finish afterward. A final row's defense flags show actual allocation at reporting time, not a reconstruction of every earlier request.

Use PASS rows for final frozen performance totals. Repeated PASS rows are repeated snapshots, not separate experiments: never sum them. Counts of full-set replacements are **not classified conflict misses**. Compare hit/miss rates, cycles/stalls, transitions, flushes, timing and utilization across configurations. Mode 2/3 can reduce each region's effective cache capacity and increase misses.

LED meanings: LED0 pass, LED1 fail, LED2 trap, LED3 running; **LED[5:4] adaptive state** (0 Normal, 1 Alert, 2 Hardened), LED6 random enabled, LED7 actual partition enabled. The upper LEDs now show security, not workload ID; workload ID still arrives over UART. Fixed modes leave the adaptive state at Normal, so use LED6/7 or UART flags to inspect their protection.

## 6. Verification and limits

Run the included tests from Command Prompt:

```bat
python "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\security\run_tests.py"
```

The runner uses the project's existing portable Icarus installation and calls its helpers directly to handle spaces in your Windows path. It requires no new Python packages. Tests cover detector thresholds/hysteresis, fixed controls, partition bounds, dirty writeback during enable/disable, data readback after eviction, integrated adaptive escalation/recovery, UART waveform-to-parser compatibility for both formats, and unchanged AES-like firmware executing on PicoRV32 in all four modes. Test logs contain synthetic test stimulus, not FPGA measurements. New CoreMark/Embench security-mode hardware runs still need to be captured by you.

To show adaptive transitions in Vivado simulation, run this after setup_security.tcl:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/security/simulate_security.tcl}
```

Click **Run Behavioral Simulation**, add dut/security_level, dut/security_random, dut/security_partition_requested, dut/security_partition, dut/security_transitions and dut/security_flushes from the Objects window to the waveform, then **Run All**. The test uses short four-request windows and controlled memory requests, not benchmark performance data. Look for the PASS message and 0 → 1 → 2 → 1 → 0 sequence. The actual partition flag follows the requested flag after each safe flush. This simulation selection changes sim_1 only; it does not change the FPGA design top. Switch sim_1 top back to your earlier benchmark testbench afterward if desired.

No new board constraints are required beyond the existing UART/clock/LED constraints. The monitor uses the existing CPU clock and reset, and the existing memory handshake. Resource cost and timing must be established by Vivado synthesis/implementation reports; no measured LUT/FF overhead or FPGA security benefit is claimed here.


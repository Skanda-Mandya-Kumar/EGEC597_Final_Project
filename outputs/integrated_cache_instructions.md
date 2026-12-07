# Cache integrated into the original PicoRV32 project

Existing project: PicoRV32_Project/picorv32_demo/picorv32_demo.xpr.
soc_top.v now contains both the PicoRV32 instance and the cache controller directly.
No separate cache module instance is required. Cacheable instruction/data requests
use the unified cache, then backing_memory.v. MMIO at 0x10000000 bypasses cache.
Default: 16 sets, 4 ways, 16-byte lines, LRU, 10 cycles per backing word.
FIFO=1, pseudo-random=2. Capacity is sets*ways*line bytes.

In the existing project's Vivado Tcl Console:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/scripts/integrate_cache.tcl}
launch_simulation
run all
```

The new simulation top is tb_soc_cache. Expected completion:
`PASS: cached PicoRV32 result=12 hits=... misses=...`.
Expand dut in simulation to inspect accesses, hits, misses, writebacks,
stall_cycles, instruction_accesses, data_accesses and the cache state.
Change testbench parameters for simulation experiments; change soc_top defaults
or override parameters in the board wrapper for FPGA builds.
CLOCK_NS changes simulation frequency only. The physical board clock remains
100 MHz unless a real MMCM/Clocking Wizard clock configuration is added.

After simulation passes, close simulation, reset synthesis/implementation runs,
generate the bitstream, and check timing/DRC before programming the Nexys 4 DDR.
The board top and LED meanings are unchanged. Original soc_top and project file
were backed up under PicoRV32_Project/backups before editing.

Compile and elaboration passed using Vivado 2021.1 in Verilog mode. Functional
execution remains unverified because XSim runtime is blocked in the assistant
environment. No new bitstream has been generated or programmed.
Counters are internal simulation signals and may be optimized away in hardware;
on-board statistics require an ILA or MMIO statistics interface. Backing memory
is on-chip RTL with artificial wait states, not external DDR2. Reset discards
dirty cache contents. The tiny arithmetic program is a correctness smoke test,
not a meaningful performance benchmark; use a larger CPU-driven workload for study.

Results export: tb_soc_cache now writes outputs/integrated_cache_results.csv after result=12 and the first cache-idle boundary. It exports geometry, policy, memory latency, simulation clock, accesses/hits/misses/writebacks/stalls, instruction/data requests, active cycles and rates. Each run overwrites the file; save each configuration under a new name. This export compiled and elaborated in Verilog mode, but no measured CSV has yet been produced in the assistant environment.

Expanded system export:
- integrated_cache_results.csv: geometry, cache counters and rates.
- system_results.csv: native CPU cycles/instruction counter, derived CPI/IPC/MIPS, final PC, result/trap, CPU transaction counts, wait cycles, response latency and backing traffic/bandwidth.
- cpu_registers.csv: architectural x0=0 and sampled x1-x31. Uninitialized registers may contain X; the small program does not set them all.
- cpu_memory_trace.csv: each completed CPU bus transaction with cycle, address, fetch flag, byte enables, read/write values and response cycles. This is a bus trace, not an instruction-retirement trace. Read data on store transactions is not meaningful.

The native count_instr increments at decode in this PicoRV32 revision. CPI/IPC/MIPS based on it are explicitly native-counter estimates, not formal retirement measurements. The snapshot is the first cache-idle point after result completion and can include loop/prefetch activity. Zero reset time is excluded, but startup is included. Physical frequency and power are not measured by simulation.

After rebuilding implementation for the integrated design, source PicoRV32_Project/scripts/export_fpga_reports.tcl in Vivado. It saves hierarchical utilization, timing, clock, DRC and estimated power reports under outputs/fpga_reports. Estimated power depends on activity assumptions. Statistics internal to simulation may be optimized away in hardware. No actual measured CSV/FPGA reports are claimed until the user completes these runs.

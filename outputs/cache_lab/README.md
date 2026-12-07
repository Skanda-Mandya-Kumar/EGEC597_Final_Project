# PicoRV32 configurable cache laboratory

Separate project: the original working PicoRV32 project is preserved.

Default CPU cache: 16 sets, 4 ways, 16-byte lines = 1024 data bytes.
Unified instruction/data, blocking, write-back, write-allocate. True LRU
(POLICY=0), FIFO (1), or continuously advancing 16-bit LFSR pseudo-random (2).
Invalid lines are selected before valid victims. Byte-enabled writes are supported.
Misses refill an entire line as individual 32-bit transfers. Dirty victims write
every word to backing memory before refill. No burst transfer or overlapping miss.

## Run in Vivado 2021.1

Close the old project (save it first). In the Vivado Tcl Console:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/cache_lab/create_project.tcl}
launch_simulation
run all
```

Expect `PASS: all cache configurations`. This runs ten concurrent independent
cache test cases. Cases change policy, ways, sets, line size, latency, or clock
period from a baseline of 4 sets / 4 ways / 16 bytes / LRU / 5 cycles / 10 ns.
The smaller test baseline deliberately creates evictions.
The tests check associativity, same-line hits, LRU/FIFO victims, dirty eviction,
byte-write preservation after eviction, counter invariants, and timeouts.

For the actual CPU test:

```tcl
close_sim
set_property top tb_cache_soc [get_filesets sim_1]
launch_simulation
run all
```

Expect `PASS: cached PicoRV32 result=12 ...`.
Alternatively double-click run_tests.cmd. It requires Vivado at the configured
path and Python to export metrics.csv. Logs are in work/. Failed tests do not
produce CSV. Do not interpret the compiler success as functional test success.

## Parameters and metrics

Change parameters in cache_soc_top.v for hardware. For new experiments add a
cache_case instance to tb_cache.v and adjust its done vector and CSV row count.
SETS and LINE_BYTES must be powers of two; line size >=4; WAYS >=1;
LATENCY >=1. Keep all workload addresses and whole lines within 16 KB backing
memory; included test configurations do. Very large configurations may exceed
the FPGA resources. Cache geometry is chosen at synthesis/elaboration time.

Capacity = SETS * WAYS * LINE_BYTES, excluding tags, dirty/valid bits, and LRU
metadata. Hit rate = hits/accesses. Miss rate = misses/accesses. Stalls/access =
stall_cycles/accesses. Frequency MHz = 1000/CLOCK_NS. Elapsed ns = cycles*CLOCK_NS.
writebacks counts dirty lines; backing-word write traffic is writebacks*LINE_BYTES/4.
Counters are unsigned 64-bit and reset with resetn. Accesses count accepted cache
requests once, not cycles with valid high. Instruction/data counters split requests.
stall_cycles counts clock edges with a cache request valid and ready low, including
the capture, lookup and apply stages. A hit has three stalled edges followed by
a response edge; this is an educational multi-cycle cache, not a one-cycle BRAM cache.
MMIO at 0x10000000 bypasses cache and is excluded from these cache counters.

Clock period changes simulation wall time, not hits/misses for a fixed trace.
LATENCY is per backing word in cycles, not total miss penalty. Changing clock
while holding LATENCY fixed also changes memory latency in nanoseconds. For a
fixed physical memory delay, choose LATENCY=ceil(delay_ns/clock_period_ns).
Simulation clock period is not a hardware frequency measurement. The board uses
its real 100 MHz oscillator; an XDC period changes a timing requirement, not the
oscillator. Other actual board frequencies require Clocking Wizard/MMCM and
proper clock/reset integration. Compare post-route timing/utilization separately.

Changing ways or sets also changes capacity. For associativity-only comparisons,
hold SETS*WAYS*LINE_BYTES constant and use an identical fixed address trace.
The supplied conflict workload scales with geometry for stress testing; its CSV
is a demonstration, not a controlled associativity benchmark. Use the same address
trace across configurations for fair conclusions. The tiny CPU arithmetic program
is only an integration test, not a meaningful cache performance benchmark.

## FPGA

The included nexys4ddr_top wrapper and constraints map the same LEDs as the original
project. After both simulations pass, run synthesis, implementation, inspect timing
and DRC, then Generate Bitstream. This cache has not yet been verified in hardware.
The backing memory is on-chip behavioral RTL with artificial wait states, NOT
the board's external DDR2 controller. Tags/data use behavioral arrays and may map
to registers/distributed RAM; check synthesized resource use rather than assuming
BRAM inference. No cache flush, coherence, or warm-reset dirty-data preservation:
reset invalidates dirty cache contents. Do not use self-modifying code or DMA.
Instruction/data memory is 0x00000000-0x00003fff; MMIO result is 0x10000000.

## Validation status

Vivado xvlog accepted all RTL/testbenches and xelab elaborated the ten cache cases.
XSim runtime was blocked in the assistant environment by a simulator feature load
permission error. Functional results and metrics remain unverified until you run
the supplied tests. No measured performance numbers are claimed.

Hardware counters are internal signals for simulation. Synthesis may remove counters without observable outputs; use an ILA or a future MMIO statistics interface for on-board measurements. LRU/FIFO/random are chosen per build; they are not runtime-selectable.

All design and testbench sources are now Verilog-2001 .v files. Cache arrays are flattened single-dimensional memories, and tasks use classic declarations. Test failures print FAIL and call $finish; therefore inspect PASS markers, not only the simulator exit code.

Verilog conversion validation: xvlog WITHOUT -sv accepted all seven .v sources; xelab built both cache_verilog_test and cpu_verilog_test snapshots. XSim runtime remains blocked by the simulator feature load permission error.

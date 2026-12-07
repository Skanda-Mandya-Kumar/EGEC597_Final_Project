# Three workloads on the integrated PicoRV32 + cache

All RTL remains Verilog in the existing PicoRV32_Project. The cache controller
remains directly inside soc_top.v. No separate cache hardware block is introduced.
The original 5+7 demo remains the default firmware for the board; workload firmware
is selected by the simulation runner. Prior RTL is backed up under backups/.

## Run separately (Windows Command Prompt)

```bat
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\PicoRV32_Project\benchmarks"
"C:\Python311\python.exe" run.py aes_like --simulator iverilog --trace
"C:\Python311\python.exe" run.py coremark --simulator iverilog --trace
"C:\Python311\python.exe" run.py embench --kernel crc32 --simulator iverilog --trace
```

Run all three sequentially:

```bat
"C:\Python311\python.exe" run.py all --simulator iverilog --trace
```

The portable compiler and simulator are already under work/toolchain. Nothing was
installed in Program Files or added permanently to PATH. Icarus uses a temporary
drive alias because its helper programs cannot handle spaces; the runner removes
only its own alias when finished. Do not forcibly kill the Python runner while
it is cleaning up. Vivado compile/elaboration works locally but its simulator
feature loader fails here. To use XSim on a working installation, replace
`--simulator iverilog` with `--simulator vivado`. These are RTL simulation results,
not measurements obtained from the physical FPGA.

In Vivado the same tb_workloads.v can be added with:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/scripts/add_workloads.tcl}
```

Use the runner to supply firmware and output-directory arguments and avoid stale
simulation snapshots. It compiles the existing integrated RTL per configuration.

## What is run

- AES-like: 64 memory-resident 16-byte blocks, exactly ten substitution/permutation/
  mixing rounds, followed by a checksum. A separately implemented Python reference
  generates the expected checksum. This is NOT AES encryption or a cryptographic
  implementation. --blocks changes the number of blocks, not the ten rounds.
- CoreMark: official upstream list/matrix/state algorithms and CRC verification,
  2000-byte dataset, one iteration by default. --iterations changes iterations.
  Original main is retained with a bare-metal port. Runs shorter than ten seconds
  will print the upstream duration warning; independent expected algorithm CRCs
  must still match before metrics are accepted. This is a cache experiment, not
  an official reportable CoreMark score. No fake timer is used to suppress the warning.
- Embench: official Embench IoT kernels with their verify_benchmark checks. CRC32
  is the default representative, NOT the whole suite. GLOBAL_SCALE_FACTOR=1 and
  no warm_caches call: initialisation runs before the measurement marker. CPU_MHZ=1
  is a workload scale setting, not the simulated CPU clock. The suite's calibrated
  scoring/reference-platform procedure is not reproduced; no official score is claimed.

All 19 upstream Embench kernel images build with this toolchain. Run a different
kernel, or all kernels each in its own folder:

```bat
"C:\Python311\python.exe" run.py embench --kernel matmult-int --simulator iverilog --trace
"C:\Python311\python.exe" run.py embench --kernel all --simulator iverilog --trace
```

Other names: aha-mont64, depthconv, edn, huffbench, md5sum, nettle-aes, nettle-sha256,
nsichneu, picojpeg, qrduino, sglib-combined, slre, statemate, tarfind, ud, wikisort,
xgboost. Full-suite functional execution has NOT yet been validated; compilation
alone is not a passing benchmark. The full suite can take substantial simulation time.

## Data layout

Each run creates outputs/workloads/WORKLOAD/TIMESTAMP/ containing:

- metrics.csv: measured-region counters and derived rates (only after verification).
- registers.csv: final x0-x31 snapshot; uninitialised registers may contain X.
- memory_transactions.csv: complete CPU transaction trace when --trace is used;
  the measured column identifies timed-region rows. Read data on store rows is
  not architecturally meaningful. This is not an instruction-retirement trace.
- firmware_console.txt: console output, including CoreMark CRCs and duration warning.
- manifest.json: compiler, flags, firmware hash, source commits, cache geometry,
  simulator, verification status, and result directory. New runs archive RTL sources
  and their hashes. Failed runs remain labelled failed; they are not included in
  comparison.csv. Existing baseline runs are older snapshots without source archives.
- firmware.hex plus compilation/elaboration/simulation logs.

outputs/workloads/comparison.csv appends one row for each validated run. Folders
are timestamped; earlier results are never overwritten. A CSV is measured data,
not a spreadsheet formula or placeholder. If a simulation fails, inspect its
manifest and logs; empty files are not successful measurements.

## Counter definitions

CPU: measured cycles, native instruction-counter delta, CPI/IPC based on that
counter, completed fetches/loads/stores, average/min/max response cycles, final
registers and checksum. Native count_instr increments at decode in this core;
it is NOT an exact retirement counter. Measurement is from start-marker handshake
to stop-marker handshake and includes small marker/CSR overhead, excluding startup
and result printing/verification. Total cycles to validation are also reported.

Cache: accesses, total and instruction/data hits/misses, clean/dirty evictions,
full-set replacements, stall cycles, lookup/apply/refill/eviction state cycles.
An eviction replaces a valid line. A full-set replacement is not automatically a
conflict miss. Stall counts include the educational cache's multicycle hit path.

Miss classification uses a seen-line bitmap and an equal-capacity fully associative
LRU shadow cache, updated from boot (including startup, so warming is represented).
Compulsory=first-ever line access. For a non-compulsory actual miss, a shadow hit
is reference_conflict_misses; a shadow miss is reference_capacity_misses. With
FIFO/random these are LRU-reference categories and can include replacement-policy
effects, rather than a pure address-mapping conflict count. Misses equal the sum
of these three categories, checked before exporting results.

Memory: logical line-refill/writeback bursts, backing-word read/write transfers,
and bytes moved. There is NO AXI/burst physical interface: physical_axi_bursts=0.
A logical line transfer contains LINE_BYTES/4 individually acknowledged words.
MEMORY_LATENCY is cycles PER WORD, so a clean line fill costs at least
MEMORY_LATENCY*LINE_BYTES/4 cycles plus controller overhead. Dirty misses also
write back a line. Dirty lines remaining at stop are NOT flushed, so memory traffic
is that generated during the run, not durable final memory state.

## Experiments

```bat
"C:\Python311\python.exe" run.py all --simulator iverilog --sets 16 --ways 4 --line-bytes 16 --policy 0 --latency 10 --clock-ns 10
"C:\Python311\python.exe" run.py all --simulator iverilog --sets 32 --ways 2 --line-bytes 16 --policy 0 --latency 10 --clock-ns 10
"C:\Python311\python.exe" run.py all --simulator iverilog --sets 16 --ways 4 --line-bytes 16 --policy 1 --latency 10 --clock-ns 10
```

Policy 0=LRU,1=FIFO,2=seeded pseudo-random. Hold sets*ways*line bytes constant to
compare associativity alone. Keep firmware, iteration count, clock and memory
latency fixed when comparing replacement. CLOCK_NS changes simulation time,
not the board oscillator; fixed LATENCY at a different clock changes the modeled
memory delay in nanoseconds. Record that distinction. For fixed physical memory
delay, scale latency cycles accordingly. Sets and line bytes must be powers of two.

## Physical FPGA limits

Workload simulation uses 512 KB backing memory and a 32 KB stack reserve. Runtime
hex loading is simulation-only. The current board bitstream still executes the
default small demo unless firmware is explicitly embedded for synthesis. Before
putting these workloads on FPGA, add synthesis-time firmware initialisation and
verify BRAM inference, resource fit and timing; behavioral memory with an asynchronous
read is not guaranteed to map efficiently to BRAM. No DDR2 controller is included.

## Sources

CoreMark: https://github.com/eembc/coremark (Apache-2.0).
Embench: https://github.com/embench/embench-iot (individual SPDX licences retained).
Compiler: xPack RISC-V GCC 15.2.0-1 portable Windows release, archive SHA-256 checked.
Alternate simulator: MSYS2 Icarus Verilog 13.0, package/dependency SHA-256 hashes
checked against the primary package registry. Vendored sources retain notices.

Validated initial results use AES-like 64 blocks/10 rounds, CoreMark 1 iteration,
and Embench CRC32 with an explicit LOCAL_SCALE_FACTOR override of 1 (one 1024-byte
pass instead of the upstream calibration count of 170). All algorithm checks
passed. The upstream vendor source is preserved; the scalar override is applied
only in generated build copies. To reproduce this initial Embench run:

```bat
"C:\Python311\python.exe" run.py embench --kernel crc32 --local-scale 1 --simulator iverilog --trace
```

To reproduce all three with that shorter Embench calibration count:

```bat
"C:\Python311\python.exe" run.py all --local-scale 1 --simulator iverilog --trace
```

Omit --local-scale to use upstream calibration repeats (can be much slower).
Overrides are recorded in manifests and must not be presented as official suite
scores. Even shortened full-suite runs must pass each kernel's verification.
An independent software LRU replay checks hits/misses, instruction/data splits,
evictions/dirty state and 3C miss classification against the exported transaction
trace, recording trace_audit.json. The audit is intended for LRU configurations.

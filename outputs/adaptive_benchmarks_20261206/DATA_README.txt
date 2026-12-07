COREMARK AND EMBENCH ADAPTIVE CACHE DATA

The benchmark kernels execute on PicoRV32 RTL, with CPU-executed pressure and
quiet recovery hooks inside the measured interval. These are instrumented
experiments. Both kernels pass their existing correctness checks.

Each workload has an Adaptive timeline CSV with the previous interval fields.
Rates in CSV files are fractions: 0.95 means 95 percent. Summary timing includes
the pressure and recovery code. The clock is 50 MHz.

The CSV Source row points to the corresponding line of
raw/<workload>_3/intervals.csv. In Excel, Source row points to All Intervals.
Excel combines stable intervals for readability. Its First raw interval and
Last raw interval columns map each display group to the full CSV records.

Both Adaptive runs have eight mode transitions and four measured partition
changes, and finish in Normal with partitioning disabled. The 128-request
display intervals and the monitor lookup windows can be offset. The display
threshold flag is an interval pressure indicator, not a substitute for the
exact transitions.csv records. The last interval can contain fewer requests.

comparison.csv contains all four security configurations for both workloads.
raw folders retain every interval and transition record from each configuration.
The fixed-mode monitor level register remains zero; the prepared timeline
labels identify the forced replacement and partition policy for those modes.

Total writebacks already includes partition-flush writebacks. Regular
writebacks equals total minus flush. Startup partition allocation is excluded
from measured flush totals. Timing uses independent CPU cycle counts, so the
previous common elapsed cycles field is named Elapsed cycles here.

Each configuration receives the same firmware for that workload. Source hashes
and compiled Verilog hashes are recorded in results.json beside this archive.
No rows are randomly perturbed to create variation. The pressure traffic and
the cache state determine the changing counters. These counters demonstrate
response and recovery, and do not establish attack prevention.

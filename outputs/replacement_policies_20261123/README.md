# Replacement-policy comparison

The project cache remains integrated in `PicoRV32_Project/rtl/soc_top.v`. Its policy mapping is:

| POLICY | Replacement rule |
|---|---|
| 0 | LRU: evict the least recently accessed eligible line |
| 1 | FIFO: evict the oldest inserted eligible line; hits do not refresh insertion order |
| 2 | Random: select an eligible victim using the existing 16-bit LFSR |
| 3 | LIFO: evict the newest inserted eligible line; hits do not change insertion order |

Invalid ways are always used before replacing a valid line. LIFO is not MRU. Latest-insertion pointers are tracked separately for the lower and upper address domains when partitioning is enabled. Security-driven random replacement takes priority over the regular policy, including LIFO. Existing policy numbers and default LRU behavior are preserved.

The measurements use the same existing AES-like, CoreMark and Embench CRC32 images for every policy. Settings: 16 sets, 4 ways, 16-byte lines, 1 KiB cache, 128 KiB backing store, 10-cycle memory latency and 50 MHz cycle conversion. Security stays in Normal to isolate replacement-policy effects. Each run begins at reset and includes identical firmware startup; performance counters cover the firmware start/stop marker interval.

`Cache_Replacement_Policy_Comparison.xlsx` provides the comparison, recommendations, separate complete-statistics tabs for each benchmark, the source measurements and metric definitions. The recommended policy is selected by the lowest clock-cycle count, while also showing the policy with the fewest misses. Recommendations apply to these benchmark images, cache settings and the specified Random seed, not every possible workload.

Reproduce:

```bat
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take"
python outputs\replacement_policies_20261123\run_policies.py
python outputs\replacement_policies_20261123\test_policies.py
```

The JavaScript builder uses the bundled spreadsheet runtime located through the desktop dependency loader. `results.json` retains firmware/RTL hashes. Individual `runs/<benchmark>_<policy>/metrics.csv` and `run.log` files retain the original results and validation output.

Validation checks exact LRU/FIFO/LIFO victim order, dirty-data readback, partitioned LIFO, Alert overriding LIFO with Random, and profiler counter identities. The normal existing memory/CPU/reset/security/UART regression suite also passes. First-reference and repeated-reference misses are measured with a shadow seen-line map from reset; they are not mislabeled as exact conflict/capacity classes.

To select a policy in an existing Vivado benchmark top, change its `POLICY` generic to 0, 1, 2 or 3. Keep `SECURITY_MODE=0` for a pure replacement comparison. With `SECURITY_MODE=3`, the selected policy is used in Normal, while Alert/Hardened continue to enforce Random as designed. Rebuild after changing generics.

The earlier dynamic comparison workbook has also been corrected: its source writeback counter already included partition-flush writebacks. Regular writebacks now subtract flush writebacks, and total writebacks include each event once. The original file is backed up as `Dynamic_Adaptive_Cache_Comparison.before_writeback_fix.xlsx.bak`.

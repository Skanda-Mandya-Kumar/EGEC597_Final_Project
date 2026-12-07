# Validated workload baseline

Integrated PicoRV32 + 1 KB unified cache: 16 sets, 4 ways, 16-byte lines, LRU; backing latency 10 cycles/word, simulated 100 MHz.
These are Icarus RTL simulation measurements. XSim compiled/elaborated but execution was blocked by a local simulator-feature permission error. These are not FPGA timing/power measurements or official benchmark scores.

AES-like: 64 blocks and ten rounds (not AES cryptography). CoreMark: one iteration, 2000-byte dataset, expected CRCs verified. Embench: CRC32 only, LOCAL_SCALE_FACTOR explicitly shortened to 1 (one 1024-byte pass); upstream calibration count is 170.

| Workload | Cycles | Native instructions | Hits | Misses | Evictions | Reference conflicts | Stall cycles | Hit rate |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| aes_like | 2,642,633 | 348,547 | 441,364 | 749 | 749 | 0 | 1,384,259 | 99.8306% |
| coremark | 5,792,444 | 732,263 | 916,488 | 8,054 | 8,054 | 756 | 3,129,946 | 99.1289% |
| embench_crc32 | 257,530 | 35,880 | 39,756 | 232 | 178 | 65 | 129,364 | 99.4198% |

All three passed algorithm checks and an independent software LRU replay of the complete transaction traces. The replay agrees with cache hits/misses, instruction/data splits, evictions and dirty state, and compulsory/conflict/capacity classifications.

CoreMark console reports duration errors because it runs less than ten seconds; the algorithm CRCs (list e714, matrix 1fd7, state 8e3a) all match. This distinction is intentional and is not a reportable CoreMark score.
Native instruction counts increment at decode in this PicoRV32 revision, so CPI/IPC are native-counter estimates. Startup and validation/printing are outside the measured interval. Initialization warms the cache before the start marker.
Logical refill/writeback bursts are line transfers split into individually acknowledged words. Physical AXI bursts are zero. Dirty lines left at completion are not flushed.

See WORKLOAD_GUIDE.md for exact commands, configurations, metric definitions and the full Embench-suite option.

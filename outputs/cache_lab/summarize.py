"""Convert actual XSim METRICS lines into CSV. No fabricated results."""
import csv, re, sys
from pathlib import Path
text = Path(sys.argv[1]).read_text(errors="replace")
if "PASS: all cache configurations" not in text or "Fatal:" in text or "FAIL:" in text:
    raise SystemExit("Cache tests did not pass; no results exported.")
rows = re.findall(r"METRICS,([0-9,]+)", text)
if len(rows) != 10:
    raise SystemExit(f"Expected 10 results, found {len(rows)}")
headers = ["sets", "ways", "line_bytes", "policy", "memory_latency_cycles",
           "clock_period_ns", "accesses", "hits", "misses", "writebacks",
           "stall_cycles", "total_cycles", "capacity_bytes", "hit_rate",
           "miss_rate", "stall_cycles_per_access", "clock_mhz", "elapsed_ns"]
with open(sys.argv[2], "w", newline="") as f:
    writer = csv.writer(f)
    writer.writerow(headers)
    for row in rows:
        v = list(map(int, row.split(",")))
        sets, ways, line, policy, latency, period, accesses, hits, misses, wb, stalls, cycles = v
        writer.writerow(v + [sets*ways*line, hits/accesses, misses/accesses,
                             stalls/accesses, 1000/period, cycles*period])
print(f"Saved measured results to {sys.argv[2]}")

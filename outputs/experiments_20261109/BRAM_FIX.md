# Fix for UTLZ-1 distributed RAM overflow

The failed AES mode-0 synthesis used 22,928 LUTs as memory out of 19,000 available. The old synthesis log specifically mapped the 32K × 32 backing-memory array to RAM64M cells. Only 31 block-RAM tiles were used, mostly for the initial-image ROM.

The restore path and CPU path previously wrote different address expressions inside the memory process. The corrected backing_memory.v muxes those addresses and data before the memory array, then writes through one shared address and four byte enables. The CPU read also uses a bounded word address. RAM contents/read registers are not reset. This retains the 128 KB writable memory and its original-image restore feature.

The wrapper now confines asynchronous reset assertion to the two synchronizer stages. A separate synchronous fabric-reset stage drives the CPU/cache/restore logic. This removes the direct asynchronous-reset register output previously feeding BRAM address/enable controls. Reset release still crosses four clock stages.

The isolated 128 KB memory test synthesized in Vivado 2021.1 with **63 RAMB36E1 cells and zero distributed RAM cells**: 32 blocks for writable RAM and 31 for the AES initial image. Memory contents, byte writes, repeated CPU executions, partition transitions and UART/session tests pass in simulation. Full-design verification reports are in bram_verification; inspect their scope before treating them as routed timing or physical results.

Full AES mode-0 verification, with AUTO_REPEAT=1, also completed synthesis and optimization:

| Resource | Before fix | After fix | Device capacity |
|---|---:|---:|---:|
| LUTs as memory | 22,928 | 400 | 19,000 |
| Total slice LUTs | 39,520 | 5,526 | 63,400 |
| Block-RAM tiles | 31 | 63 | 135 |

The final default DRC report has no errors, no UTLZ-1 violations, and no REQP-1839 asynchronous-control warnings. It retains one separate CFGBVS-1 configuration-voltage warning. These are synthesized/optimized-design checks, not placement/routing or a timing pass. The final fabric-reset pipeline has synchronous assertion after two clock edges and four-stage release; the last two stages have no asynchronous reset or reset-controlled data mux.

Files changed in the existing project:

- PicoRV32_Project/rtl/backing_memory.v
- PicoRV32_Project/rtl/nexys4ddr_uart_top.v

Backups: PicoRV32_Project/backups/before_bram_port_fix_20261109.

To rebuild, run the same command in the open Vivado project:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/experiments_20261109/build_all.tcl}
```

The script resets synthesis and its dependent implementation. It now exports each synthesis utilization report before attempting implementation, so resource diagnostics remain available even if a later step fails. Keep the original FPGA part, workload images and cache parameters. Do not suppress UTLZ-1 to force a bitstream. Successful resource mapping does not replace the final placement/routing and timing checks.

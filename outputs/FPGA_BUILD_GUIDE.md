# Build three workload bitstreams in the original Vivado project

The RTL now supports synthesis-time firmware initialisation via FIRMWARE_FILE.
backing_memory.v uses a synchronous read and byte writes with ram_style=block.
The three FPGA images are linked for 128 KB of RAM, with a matching stack address,
and full firmware.mem files initialise every word. The old simulation images
remain separate; do not embed the old 512KB-link images in the 128KB hardware.
The original small demo remains available through nexys4ddr_top with default params.
Backups are under PicoRV32_Project/backups/before_fpga_workloads_*.

## GUI steps for each workload

1. Open picorv32_demo.xpr; close any simulation.
2. Add Design Sources from PicoRV32_Project/rtl: picorv32.v, soc_top.v,
   backing_memory.v, nexys4ddr_top.v, nexys4ddr_aes_top.v,
   nexys4ddr_coremark_top.v, nexys4ddr_embench_top.v. Leave Copy sources unchecked
   so the project continues using the edited source files. Reuse existing entries.
3. Add/enable constraints/nexys4ddr.xdc. FPGA part: xc7a100tcsg324-1.
4. Set the selected workload wrapper as Design Sources top:
   - AES-like: nexys4ddr_aes_top
   - CoreMark: nexys4ddr_coremark_top
   - Embench CRC32: nexys4ddr_embench_top
   Do not use tb_workloads as the synthesis top; it is only a Simulation Source.
5. Design Runs: right-click synth_1 -> Reset Runs (reset dependent impl_1 too).
6. Run Synthesis. Inspect utilization: backing memory must map to block RAM, and
   resource usage must fit the FPGA. The 128KB memory would nominally use about
   32 RAMB36 blocks at 32-bit width; the actual report is authoritative.
7. Run Implementation. Check timing (WNS and WHS >=0) and DRC.
8. Generate Bitstream. Do not suppress DRC errors or program failing timing.
9. Before selecting another top, run the capture script below or manually copy
   the bitstream/reports to a workload-specific folder. Reset Runs can remove
   existing run outputs, so capture first.
10. Repeat steps 4-9 for the other two tops.

## Optional configuration shortcuts in the GUI Tcl Console

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/scripts/prepare_fpga_aes.tcl}
```

Use prepare_fpga_coremark.tcl or prepare_fpga_embench.tcl for the other workloads.
These select/add files and the hardware top. They do not automatically launch
runs; use the GUI steps above.

After Generate Bitstream succeeds:

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/scripts/capture_fpga_workload.tcl}
```

It verifies non-stale implementation and timing, then saves the bitstream,
utilization/timing/DRC/estimated-power reports and firmware metadata under
outputs/fpga_workloads/WORKLOAD/TIMESTAMP/. Estimated power is not measured power.

## Batch alternative

From Command Prompt:

```bat
"C:\Xilinx\Vivado\2021.1\bin\vivado.bat" -mode batch -source "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\PicoRV32_Project\scripts\build_three_bitstreams.tcl"
```

It builds all three separately, requires BRAM inference and passing timing, and
exports data to outputs/fpga_workloads. It does not modify the open GUI project
or automatically program the board. Batch execution was blocked in the assistant
environment by a permission error loading librdi_tcltasks.dll; no generated
bitstreams or measured implementation results are claimed.

## Program Nexys 4 DDR

Connect the board's PROG/UART USB port with a data cable and power it on. Open
Hardware Manager -> Open Target -> Auto Connect -> right-click xc7a100t -> Program
Device. Select the captured WORKLOAD.bit; no .ltx is required for these builds.
Program one image at a time and record its LED status. This configures FPGA RAM
temporarily; power removal loses the configuration.

LED meaning in workload mode:
- LD0: validation PASS (done and result=0).
- LD1: validation FAIL (done and result!=0).
- LD2: CPU trap.
- LD3: executing, before done/trap.
- LD7:LD4: binary workload ID: 0001 AES-like, 0010 CoreMark, 0011 Embench CRC32.
Results can finish quickly; running LED may be too brief to see. Record PASS/ID
after programming. CPU RESET restarts the CPU and invalidates cache; it does not
restore mutated RAM data. Reprogram the bitstream for a reproducible fresh run.

## Capture for professor

Show each hardware top, synthesis BRAM/resource usage, implementation timing/DRC,
bitstream name, and board PASS/ID LEDs. Keep three separate report folders and
photos/screenshots. Workloads remain AES-like 64 blocks/10 rounds (not AES),
CoreMark 1 iteration (not an official score), and Embench CRC32 with explicit
LOCAL_SCALE_FACTOR=1 (not the entire suite or an official score).

Runtime cache/CPU CSVs are from simulation. These bitstreams do not stream the
internal statistics to the PC and contain no ILA. Hardware runtime statistics
need an added ILA or MMIO/UART statistics interface; do not label simulation CSVs
as physical-board measurements. FPGA resource/timing reports are implementation
results. Physical power requires board measurement.

Memory wait-state latency is now at least two cycles for a synchronous read:
effective_latency=max(2,LATENCY). The default 10-cycle setting is unchanged.
The firmware-image testbench tb_fpga_images.v uses the actual board wrappers and
synthesis-time memory files for functional checking, but only actual Vivado
synthesis/implementation can confirm BRAM inference, resource fit and timing.

Functional validation completed: all three actual board wrappers with synthesis-time firmware.mem files passed in Icarus Verilog using the synchronous RAM implementation. See fpga_image_validation.log. This is RTL validation, not proof of Vivado placement/routing or successful board programming.

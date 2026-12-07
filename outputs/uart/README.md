# PicoRV32 + integrated cache → UART → Excel (Nexys 4 DDR)

**Security integration update (2026-11-09):** the UART tops now default to adaptive security and emit extended PICO3 frames. Use outputs/security/README.md for current mode selection, new telemetry fields and LED meanings. To reproduce the previous unprotected cache, select SECURITY_MODE=0 and POLICY=0 before rebuilding. The capture script accepts PICO1, PICO2 and PICO3.

This package is already installed in your existing PicoRV32_Project RTL folder. Original soc_top.v is backed up here as soc_top_before_uart.v.bak. All FPGA RTL is Verilog (.v). CPU memory traffic stays on the existing integrated cache; UART observes its counters without stalling the CPU.

## 1. Add the files and clock in Vivado

Open your existing project:
`C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project/picorv32_demo/picorv32_demo.xpr`

The easiest setup is to choose **Window → Tcl Console** and paste this ONE line, including braces (your username contains a space):

```tcl
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/uart/setup_uart.tcl}
```

This adds the seven UART/SoC RTL files, adds uart.xdc, creates clk_50m Clocking Wizard IP (100 MHz input, 50 MHz output, reset active high, locked enabled), and selects nexys4ddr_aes_uart_top. Existing picorv32.v, backing_memory.v and nexys4ddr.xdc must remain enabled in the project. If Vivado imported a copied soc_top.v previously, remove that old source reference and add the current RTL/soc_top.v; there must be exactly ONE definition of soc_top.

GUI equivalent: **Add Sources → Add or create design sources → Add Files**, select the files in the table below. Select the actual RTL files, not backup copies. Uncheck **Copy sources into project** to use these updated files. Add uart.xdc through **Add Sources → Add or create constraints**. Leave nexys4ddr.xdc enabled. Under **IP Catalog**, double-click **Clocking Wizard**, component name **clk_50m**, input frequency **100 MHz**, output clk_out1 **50 MHz**, reset active high and locked ports enabled, then **OK → Generate**. Right-click the chosen workload module in Sources → **Set as Top**.

| Design source in PicoRV32_Project/rtl | Purpose |
|---|---|
| soc_top.v (updated) | Existing CPU/cache, plus measurement output ports |
| uart_tx.v | 115200 baud, 8 data bits, no parity, one stop bit |
| uart_metrics.v | Coherent snapshots, ASCII hexadecimal encoding and XOR checksum |
| nexys4ddr_uart_top.v | CPU/cache + 50 MHz clock + reset + UART integration |
| nexys4ddr_aes_uart_top.v | AES-like firmware, workload ID 1 |
| nexys4ddr_coremark_uart_top.v | CoreMark firmware, workload ID 2 |
| nexys4ddr_embench_uart_top.v | Embench CRC32 firmware, workload ID 3 |

The constraint file uart.xdc maps UART_TX to **D4**, the board's FPGA-to-USB UART line (Digilent name UART_RXD_OUT). No external UART adapter or jumper wires are required. Use the board's **PROG/UART** USB connection and a data-capable cable. D4 is verified against the [Digilent Nexys 4 DDR master constraints](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-4-DDR-Master.xdc).

Keep the external CLK100MHZ XDC period **10 ns**. The Clocking Wizard creates the real 50 MHz internal clock and its timing constraint. Merely changing the external clock constraint does not slow the hardware.

## 2. Generate and load one bitstream

For AES, top must be **nexys4ddr_aes_uart_top** (the older top has no UART).

1. In **Design Runs**, right-click synth_1 → **Reset Runs** if previously built. Reset dependent implementation too.
2. Click **Run Synthesis**, then **Run Implementation**, then **Open Implemented Design**.
3. Open **Reports → Timing → Report Timing Summary**. Verify setup and hold timing pass. The new clock is a starting point, not a timing guarantee. Do not ignore failed timing.
4. Click **Generate Bitstream**.
5. **Open Hardware Manager → Open Target → Auto Connect → Program Device**. Select the newly generated .bit for the UART top.

LED0 = program passed, LED1 = program failed, LED2 = CPU trap, LED3 = running. LED[7:4] shows workload ID (1, 2, or 3). These are status indicators; actual counts arrive over UART.

## 3. Install the PC capture dependencies

Open **Command Prompt (cmd)** and paste:

```bat
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\uart"
python -m pip install -r requirements.txt
python capture_uart.py --list-ports
```

Alternatively check **Windows Device Manager → Ports (COM & LPT)**. Disconnect/reconnect the board to identify its USB Serial Port. If no COM port appears, install the appropriate Digilent/FTDI USB serial driver. Replace COM5 below with the COM port you actually see. Close PuTTY/Tera Term or another program holding that port.

## 4. Record AES

```bat
python capture_uart.py --port COM5 --label aes_50mhz_4way --seconds 60
```

Press the board's **CPU RESET** button to rerun the workload after capture starts. The script prints hits and misses. Wait 60 seconds or press Ctrl+C to stop. It writes three files under:

`C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\uart\captures`

- `aes_50mhz_4way_<timestamp>.xlsx`: native Excel workbook with decimal counters and rates.
- Matching `.csv`: flushed after each valid frame, useful for other analysis tools.
- Matching `.raw.txt`: the actual received UART text, including incomplete/rejected frames.

Open Excel after stopping capture. If the workbook is open while capturing, Windows can prevent updates; CSV continues recording and the script warns you. Large integers exceeding Excel's 15-digit precision are stored as exact text in XLSX.

## 5. Record the other workloads separately

In Vivado Sources, right-click **nexys4ddr_coremark_uart_top → Set as Top**. Reset synthesis/implementation, rebuild, check timing, generate bitstream, and program that new bitstream. Then:

```bat
python capture_uart.py --port COM5 --label coremark_50mhz_4way --seconds 60
```

Repeat with **nexys4ddr_embench_uart_top**, rebuild and program, then:

```bat
python capture_uart.py --port COM5 --label embench_crc32_50mhz_4way --seconds 60
```

Press CPU RESET after starting each capture. Each command creates separate timestamped files. These images use your existing short CoreMark configuration and Embench CRC32 workload, not a complete Embench suite or an official timed CoreMark score. AES-like is the existing workalike, not a claim of standards-compliant AES.

## 6. Interpret the spreadsheet

The firmware writes 1 to 0x10000008 at measurement start and 2 at measurement stop. Hardware records counter differences between these accepted stores. Startup is excluded, cache contents are NOT flushed at the start (warm state), and counters freeze at stop before later validation. All three existing benchmark images already contain those markers. Custom firmware must include them or rows remain BOOT with zero interval counts.

| Column | Meaning |
|---|---|
| status | BOOT, RUNNING, MEASURED (frozen, validation pending), PASS, FAIL, or TRAP |
| cycles | 50 MHz clock edges from accepted start marker through accepted stop marker |
| hits / misses | Unified instruction + data cache requests classified by lookup |
| evictions | A miss replaces a valid cache line |
| writebacks | Dirty cache lines written back; counts lines, not individual words |
| cache_stall_cycles | Cycles with a cacheable CPU request asserted and cache ready low; includes hit pipeline overhead |
| accesses | hits + misses |
| hit_rate_percent | 100 × hits / accesses |
| miss_rate_percent | 100 × misses / accesses |
| elapsed_ms | 1000 × cycles / clock_hz |
| stall_percent | 100 × cache_stall_cycles / cycles |
| sequence | UART report number; resets on CPU RESET |
| received_utc | PC receipt timestamp, not a hardware timestamp |

Select a **PASS** row for the final totals. Repeated PASS rows are the SAME frozen measurement resent once a second, not separate benchmark executions: do not sum them. Reset and run again for a new sample. RUNNING snapshots may occur mid-request; final interval totals are the useful comparison point. No fabricated FPGA measurements are provided in this package.

The backend is the existing on-chip backing_memory with modeled MEMORY_LATENCY, not the board's external DDR controller. Evictions alone do not distinguish compulsory, capacity and conflict misses. This implementation does not claim those distinctions or AXI burst metrics.

## Configuration and troubleshooting

Edit the parameters of nexys4ddr_uart_top or pass overrides from the selected workload wrapper: SETS=16, WAYS=4, LINE_BYTES=16, POLICY=0 (LRU; 1 FIFO; 2 pseudo-random), MEMORY_LATENCY=10. This is a 1024-byte data cache (16 × 4 × 16), excluding tags/metadata. Rebuild/reprogram after every hardware configuration change and include the setting in --label. Report frames carry workload and clock but not cache configuration, so retain your labels and build records.

No rows: verify new UART top/bitstream, COM port, correct USB connector, clock locked, and source references. Garbage/rejected rows: verify 115200 8N1 and that clk_50m really outputs 50 MHz; UART divisors and reported frequency assume 50 MHz. With correct UART frames but BOOT forever, check firmware markers. TRAP/FAIL is not a valid passing benchmark result. A missing clk_50m module means the Clocking Wizard wasn't created/generated. A missing firmware.mem means the absolute path in the selected workload wrapper must be corrected.

Wire format: `PICO1,seq,workload,status,cycles,hits,misses,evictions,writebacks,stalls,clock_hz,xor` followed by CRLF. All numeric fields are fixed-width hexadecimal. XOR covers every ASCII byte before the last comma. The capture script validates widths and checksum, then converts to decimal for Excel. Every snapshot is latched together before transmission; UART does not feed back into CPU execution.


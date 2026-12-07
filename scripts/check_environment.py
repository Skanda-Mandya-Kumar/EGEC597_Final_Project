"""Check the local tools needed to build firmware, simulate RTL and capture UART."""
import argparse
import importlib.util
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def checks():
    """Keep optional report tooling separate from the core Verilog workflow."""
    yield 'Python 3.10 or newer', sys.version_info >= (3, 10)
    yield 'PicoRV32 RTL', (ROOT / 'PicoRV32_Project/rtl/picorv32.v').is_file()
    for package in ['serial', 'openpyxl']:
        yield f'Python package {package}', importlib.util.find_spec(package) is not None
    for program in ['vivado', 'iverilog', 'vvp', 'riscv-none-elf-gcc']:
        yield f'{program} on PATH', shutil.which(program) is not None
    yield 'Existing portable Icarus backend', (ROOT / 'work/toolchain/iverilog/ucrt64/lib/ivl/ivl.exe').is_file()
    for workload in ['aes_like', 'coremark', 'embench_crc32']:
        yield f'{workload} firmware image', (ROOT / f'PicoRV32_Project/benchmarks/fpga_images/{workload}/firmware.mem').is_file()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--strict', action='store_true', help='Fail if any listed tool or dependency is missing.')
    args = parser.parse_args()
    results = list(checks())
    for name, available in results:
        print(f'{"OK" if available else "MISSING":7} {name}')
    if args.strict and not all(available for _, available in results):
        return 1
    return 0

if __name__ == '__main__':
    raise SystemExit(main())

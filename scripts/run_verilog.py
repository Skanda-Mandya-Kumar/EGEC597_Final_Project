"""Compile and run a named project testbench with installed or portable Icarus."""
import argparse
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
RTL = ROOT / 'PicoRV32_Project/rtl'
SIM = ROOT / 'PicoRV32_Project/sim'

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('top', nargs='?', default='tb_monitor_boundaries')
    parser.add_argument('--firmware', type=Path)
    args = parser.parse_args()
    # Limit the top to a source basename; never interpret it as a shell command.
    if not args.top.replace('_', '').isalnum() or not (SIM / (args.top + '.v')).is_file():
        parser.error('Choose a testbench basename from PicoRV32_Project/sim.')
    out = ROOT / 'build/simulation' / args.top
    out.mkdir(parents=True, exist_ok=True)
    compiler, runtime = shutil.which('iverilog'), shutil.which('vvp')
    if compiler and runtime:
        target = out / (args.top + '.vvp')
        files = [RTL / name for name in ['picorv32.v','backing_memory.v','cache_security_monitor.v','soc_top.v']]
        subprocess.run([compiler, '-g2005', '-s', args.top, '-o', str(target), *map(str, files), str(SIM / (args.top + '.v'))], check=True)
        command = [runtime, str(target)]
    else:
        # The historical backend remains usable on the original Windows setup.
        source = ROOT / 'outputs/adaptive_scenarios_20261121/run_scenarios.py'
        spec = importlib.util.spec_from_file_location('icarus_backend', source)
        backend = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(backend)
        if not (backend.LIB / 'ivl.exe').is_file():
            parser.error('Install Icarus Verilog and add iverilog and vvp to PATH.')
        target = backend.compile_sim(args.top, out)
        command = [str(backend.BIN / 'vvp.exe'), '-M', str(backend.LIB), str(target)]
    if args.firmware:
        command.append('+FIRMWARE=' + str(args.firmware.resolve()))
    completed = subprocess.run(command, cwd=out, check=False)
    print(f'Results: {out}')
    return completed.returncode

if __name__ == '__main__':
    raise SystemExit(main())

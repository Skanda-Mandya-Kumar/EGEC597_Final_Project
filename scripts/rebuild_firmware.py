"""Rebuild the supplied FPGA images and objects using their recorded settings."""
import argparse
import importlib.util
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
BENCH=ROOT/'PicoRV32_Project/benchmarks'

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('workload',nargs='?',default='all',choices=['all','aes_like','coremark','embench_crc32'])
    parser.add_argument('--show',action='store_true',help='Print recorded build settings without compiling.')
    args=parser.parse_args()
    names=['aes_like','coremark','embench_crc32']if args.workload=='all'else[args.workload]
    # Load every manifest before building, so overwrites do not change the inputs.
    manifests={name:json.loads((BENCH/'fpga_images'/name/'manifest.json').read_text())for name in names}
    spec=importlib.util.spec_from_file_location('benchmark_build',BENCH/'build.py')
    builder=importlib.util.module_from_spec(spec);spec.loader.exec_module(builder)
    for name,manifest in manifests.items():
        settings=dict(iterations=manifest.get('coremark_iterations')or 1,blocks=manifest.get('aes_blocks')or 64,
            local_scale=manifest.get('embench_local_scale_override'),memory_bytes=manifest['memory_bytes'],profile='fpga')
        print(name,json.dumps(settings,sort_keys=True))
        if not args.show:builder.build(name,**settings)

if __name__=='__main__':
    main()

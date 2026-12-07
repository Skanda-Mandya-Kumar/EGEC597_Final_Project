"""Validate and collect completed CSVs without recompiling or rerunning."""
import importlib.util,json,hashlib
from pathlib import Path
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('experiment',HERE/'run.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
runs=[]
for w in ['coremark','embench_crc32']:
    for config in range(4):
        folder=HERE/'runs'/f'{w}_{config}'
        assert (folder/'run.log').exists() and 'PASS'in(folder/'run.log').read_text(),folder
        runs.append(m.execute(w,config,HERE/'firmware'/w/'firmware.mem',HERE/'runs'/f'tb_benchmark_dynamic_{config}.vvp'))
    selected=[r for r in runs if r['workload']==w]
    assert len({r['summary']['accesses']for r in selected})==1
    assert len({r['firmware_sha256']for r in selected})==1
result=dict(method='PicoRV32 RTL execution of benchmark kernels with CPU-executed pressure and recovery hooks',clock_hz=50000000,window=128,miss_threshold=64,eviction_threshold=16,quiet_windows=3,sets=16,ways=4,line_bytes=16,memory_latency=10,
 phases={1:'Quiet warmup',2:'First probe burst',3:'Benchmark and recovery',4:'Repeated pressure',5:'Final quiet recovery'},runs=runs,
 source_hashes={p.name:hashlib.sha256(p.read_bytes()).hexdigest()for p in [*m.m.FILES,HERE/'tb_benchmark_dynamic.v',HERE/'run.py']})
(HERE/'results.json').write_text(json.dumps(result))
print('PASS all completed results and counter reconciliation')

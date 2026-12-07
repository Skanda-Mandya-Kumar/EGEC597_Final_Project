"""Run unchanged benchmark kernels with explicit CPU-executed pressure hooks."""
from pathlib import Path
import importlib.util,subprocess,struct,json,csv,hashlib,concurrent.futures,shutil
HERE=Path(__file__).resolve().parent; ROOT=HERE.parents[1]; BENCH=ROOT/'PicoRV32_Project/benchmarks'
spec=importlib.util.spec_from_file_location('runner',ROOT/'outputs/adaptive_scenarios_20261121/run_scenarios.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
OUT=HERE/'runs';OUT.mkdir(exist_ok=True)
NAMES=['Normal','Alert','Hardened','Adaptive']
def command(args,**kwargs):subprocess.run(list(map(str,args)),check=True,**kwargs)
def build(workload):
    folder=HERE/'firmware'/workload;folder.mkdir(parents=True,exist_ok=True)
    original=BENCH/'fpga_images'/workload;manifest=json.loads((original/'manifest.json').read_text())
    # A fresh clone can use an installed compiler; preserve the original local fallback.
    installed=shutil.which('riscv-none-elf-gcc')
    cc=Path(installed)if installed else next((ROOT/'work/toolchain').glob('*/bin/riscv-none-elf-gcc.exe'))
    flags=manifest['flags']
    assembly=['.section .text.security_hooks,"ax",@progbits','.globl security_quiet','.globl security_storm',
      'security_quiet:','li t0,0x10000004','sw a0,0(t0)','la t2,security_sentinel',
      '1: lw t3,0(t2)','addi a1,a1,-1','bnez a1,1b','ret',
      'security_storm:','li t0,0x10000004','sw a0,0(t0)','j probe_0']
    for i in range(16):
        assembly+=['.balign 256',f'probe_{i}:']
        assembly+=([f'j probe_{i+1}']if i<15 else ['addi a1,a1,-1','bnez a1,probe_0','ret'])
    assembly+=['.section .data.security_sentinel,"aw",@progbits','security_sentinel: .word 0x6ac17e55']
    (folder/'security_hooks.S').write_text('\n'.join(assembly)+'\n')
    declarations='extern void security_quiet(unsigned,unsigned);\nextern void security_storm(unsigned,unsigned);\n'
    # All added traffic runs on PicoRV32. The benchmark kernel and its verification stay intact.
    if workload=='coremark':
        source=(BENCH/'coremark/port.c').read_text()
        source=source.replace('void start_time(void){marker(1);begin=cycles();}',
          'void start_time(void){marker(1);begin=cycles();security_quiet(1,1024);security_storm(2,64);security_quiet(3,768);}')
        source=source.replace('void stop_time(void){end=cycles();marker(2);}',
          'void stop_time(void){security_storm(4,96);security_quiet(5,1536);end=cycles();marker(2);}')
        includes=[BENCH/'common',BENCH/'coremark',BENCH/'vendor/coremark'];omit='7_port.o'
    else:
        source=(BENCH/'embench/main.c').read_text()
        source=source.replace('void start_trigger(void){marker(1);}',
          'void start_trigger(void){marker(1);security_quiet(1,1024);security_storm(2,64);security_quiet(3,768);}')
        source=source.replace('void stop_trigger(void){marker(2);}',
          'void stop_trigger(void){security_storm(4,96);security_quiet(5,1536);marker(2);}')
        includes=[BENCH/'common',BENCH/'vendor/embench/support',BENCH/'vendor/embench/src/crc32'];omit='4_main.o'
    (folder/'port_with_hooks.c').write_text(declarations+source)
    command([cc,*flags,*['-I'+str(p)for p in includes],*manifest['definitions'],'-include','stddef.h','-c',folder/'port_with_hooks.c','-o',folder/'port.o'])
    command([cc,*flags,'-c',folder/'security_hooks.S','-o',folder/'hooks.o'])
    objects=sorted(p for p in original.glob('*.o')if p.name!=omit)
    command([cc,*flags,'-nostartfiles','-Wl,--gc-sections','-Wl,--defsym=__ram_bytes=131072','-Wl,-Map='+str(folder/'firmware.map'),
       '-T',BENCH/'common/link.ld',*objects,folder/'port.o',folder/'hooks.o','-Wl,--start-group','-lc','-lm','-lgcc','-Wl,--end-group','-o',folder/'firmware.elf'])
    command([cc.with_name('riscv-none-elf-objcopy.exe'),'-O','binary',folder/'firmware.elf',folder/'firmware.bin'])
    data=(folder/'firmware.bin').read_bytes();assert len(data)<=131072
    (folder/'firmware.mem').write_text(''.join(f'{x[0]:08x}\n'for x in struct.iter_unpack('<I',data+bytes(131072-len(data)))))
    return folder/'firmware.mem'
def compile_top(mode):
    top=f'tb_benchmark_dynamic_{mode}';pp=OUT/(top+'.pp.v');cfg=OUT/(top+'.cfg');target=OUT/(top+'.vvp')
    with pp.open('w')as f:command([m.LIB/'ivlpp.exe','-L',*m.FILES,HERE/'tb_benchmark_dynamic.v'],stdout=f)
    cfg.write_text(f'root:{top}\nbasedir:{m.LIB.as_posix()}\nmodule:{m.LIB.as_posix()}/system.vpi\ngeneration:2005\nout:{target.as_posix()}\niwidth:32\nwidthcap:65536\n')
    command([m.LIB/'ivl.exe','-C',cfg,'-C',m.LIB/'vvp.conf','--',pp],cwd=m.LIB);return target
def execute(workload,mode,firmware,target):
    folder=OUT/f'{workload}_{mode}';folder.mkdir(exist_ok=True)
    reusable=(folder/'run.log').exists() and 'PASS'in(folder/'run.log').read_text() and (folder/'firmware.mem').exists() and (folder/'firmware.mem').read_bytes()==firmware.read_bytes()
    shutil.copyfile(firmware,folder/'firmware.mem')
    if not reusable:
        with (folder/'run.log').open('w')as log:
            p=subprocess.run([str(m.BIN/'vvp.exe'),'-M',str(m.LIB),str(target),'+FIRMWARE=firmware.mem'],cwd=folder,stdout=log,stderr=subprocess.STDOUT,timeout=2400)
        if p.returncode:raise RuntimeError(f'{folder.name}: simulation failed')
    text=(folder/'run.log').read_text()
    if 'PASS'not in text:raise RuntimeError(f'{folder.name}: {text[-2000:]}')
    def read(name):return [{k:int(v)for k,v in row.items()}for row in csv.DictReader((folder/name).open())]
    rows=read('intervals.csv');events=read('transitions.csv');stats=read('mode_stats.csv');summary=read('summary.csv')[0]
    # The first compiled batch records the reset-to-start partition flush in its
    # summary. Preserve it explicitly and exclude it from the measured interval.
    if mode==2 and summary['flushes']==1+sum(r['flushes']for r in rows):
        summary['startup_partition_flushes']=1;summary['flushes']-=1
    assert sum(r['hits']for r in rows)==summary['hits'] and sum(r['misses']for r in rows)==summary['misses']
    for key in ['evictions','writebacks','stalls','flush_writebacks','flushes','transitions']:
        assert sum(r[key]for r in rows)==summary[key],(workload,mode,key)
    assert sum(r['hits']+r['misses']for r in stats)==summary['hits']+summary['misses']
    assert sum(r['elapsed_cycles']for r in rows)==summary['cycles']
    if mode==3:
        assert {r['mode_end']for r in rows}=={0,1,2}
        assert rows[-1]['mode_end']==0 and rows[-1]['partition']==0 and summary['transitions']>=8
        assert len({r['hits']for r in rows})>5 and len({r['misses']for r in rows})>5
    for r in rows:
        r.update(workload=workload,policy=NAMES[mode])
        if mode<3:r.update(mode_start=mode,mode_end=mode)
    print('PASS',workload,NAMES[mode],summary,flush=True)
    return dict(workload=workload,config=mode,policy=NAMES[mode],rows=rows,events=events,mode_stats=stats,summary=summary,source=str(folder),firmware_sha256=hashlib.sha256(firmware.read_bytes()).hexdigest(),compiled_verilog_sha256=hashlib.sha256(target.with_suffix('.pp.v').read_bytes()).hexdigest())
if __name__=='__main__':
    firmware={w:build(w)for w in ['coremark','embench_crc32']};targets=[compile_top(i)for i in range(4)];runs=[]
    with concurrent.futures.ThreadPoolExecutor(max_workers=4)as pool:
        pending=[pool.submit(execute,w,i,firmware[w],targets[i])for w in firmware for i in range(4)]
        for future in concurrent.futures.as_completed(pending):
            runs.append(future.result());(HERE/'progress.json').write_text(json.dumps(runs))
    runs.sort(key=lambda r:(r['workload'],r['config']))
    for w in firmware:assert len({r['summary']['accesses']for r in runs if r['workload']==w})==1
    result=dict(method='PicoRV32 RTL execution of benchmark kernels with CPU-executed pressure and recovery hooks',clock_hz=50000000,window=128,miss_threshold=64,eviction_threshold=16,quiet_windows=3,sets=16,ways=4,line_bytes=16,memory_latency=10,
       phases={1:'Quiet warmup',2:'First probe burst',3:'Benchmark and recovery',4:'Repeated pressure',5:'Final quiet recovery'},
       runs=runs,source_hashes={p.name:hashlib.sha256(p.read_bytes()).hexdigest()for p in [*m.FILES,HERE/'tb_benchmark_dynamic.v',HERE/'run.py']})
    (HERE/'results.json').write_text(json.dumps(result));print('PASS all benchmark dynamic comparisons',flush=True)

"""Run individual workloads on the integrated Verilog PicoRV32/cache system."""
import argparse,csv,datetime,json,os,shutil,subprocess,sys,hashlib
from pathlib import Path
import build as firmware
MAPPED_DRIVE=None
def short_path(path):
    if MAPPED_DRIVE:
        try:return Path(MAPPED_DRIVE+'/')/Path(path).resolve().relative_to(BASE.resolve())
        except ValueError:pass
    if os.name!='nt':return Path(path)
    import ctypes
    buf=ctypes.create_unicode_buffer(32768)
    if ctypes.windll.kernel32.GetShortPathNameW(str(path),buf,len(buf)):
        return Path(buf.value)
    return Path(path)
ROOT=Path(__file__).resolve().parent
PROJECT=ROOT.parent
BASE=PROJECT.parent
def execute(command,cwd,log):
    with log.open('w') as f:
        # Windows .bat launchers split unquoted '=' parameter arguments.
        # Quote every trusted generated argument, including NAME=VALUE.
        if str(command[0]).lower().endswith('.bat'):
            if any('"' in str(arg) for arg in command):raise ValueError('Unexpected quote in generated argument')
            cmd=' '.join('"'+str(arg)+'"' for arg in command)
            result=subprocess.run(cmd,shell=True,cwd=cwd,stdout=f,stderr=subprocess.STDOUT)
        else:
            result=subprocess.run(list(map(str,command)),cwd=cwd,stdout=f,stderr=subprocess.STDOUT)
    if result.returncode:
        print(log.read_text(errors='replace')[-6000:])
        raise RuntimeError(f'Command failed; see {log}')
def run_one(name,a):
    image=ROOT/'images'/name
    if not a.no_build:
        with (ROOT/'last_build.log').open('w') as log:
            command=[sys.executable,ROOT/'build.py','embench' if name.startswith('embench_') else name,'--kernel',name.removeprefix('embench_'),'--iterations',str(a.iterations),'--blocks',str(a.blocks)]
            if a.local_scale is not None:command+=['--local-scale',str(a.local_scale)]
            p=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT)
        if p.returncode:raise RuntimeError('Firmware build failed; see benchmarks/last_build.log')
    if not (image/'firmware.hex').exists():raise RuntimeError('Build firmware first')
    stamp=datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f')
    out=BASE/'outputs/workloads'/name/stamp
    out.mkdir(parents=True)
    sim=BASE/'work/workload_sim'/stamp
    sim.mkdir(parents=True)
    manifest=json.loads((image/'manifest.json').read_text())
    if a.no_build:
        expected={'aes_blocks':a.blocks} if name=='aes_like' else {'coremark_iterations':a.iterations} if name=='coremark' else {'embench_local_scale_override':a.local_scale}
        if any(manifest.get(k)!=v for k,v in expected.items()):
            raise RuntimeError('Prebuilt firmware configuration differs; rebuild without --no-build or match its manifest')
    manifest.update({'sets':a.sets,'ways':a.ways,'line_bytes':a.line_bytes,'policy':a.policy,
                     'memory_latency':a.latency,'clock_ns':a.clock_ns,'trace':a.trace,'memory_bytes':524288,
                     'measurement':'start/stop MMIO markers; startup and validation excluded',
                     'simulator':a.simulator,'status':'pending','results':str(out)})
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2))
    shutil.copy2(image/'firmware.hex',out/'firmware.hex')
    rtl=[PROJECT/'rtl'/p for p in ['picorv32.v','backing_memory.v','cache_security_monitor.v','soc_top.v']]
    sources=out/'sources';sources.mkdir()
    for path in [*rtl,PROJECT/'sim/tb_workloads.v']:shutil.copy2(path,sources/path.name)
    manifest['source_sha256']={path.name:hashlib.sha256(path.read_bytes()).hexdigest() for path in sources.iterdir()}
    manifest['rng_seed']='0xace1; advances each clock'
    manifest['cache_initial_condition']='reset at boot; startup/initialization warms cache before measurement'
    rtl=[sources/path.name for path in rtl]
    testbench=sources/'tb_workloads.v'
    try:
        print('Running',name,'=>',out,flush=True)
        parameters=[('SETS',a.sets),('WAYS',a.ways),('LINE_BYTES',a.line_bytes),('POLICY',a.policy),('MEMORY_LATENCY',a.latency),('CLOCK_NS',a.clock_ns)]
        plusargs=['FIRMWARE='+(out/'firmware.hex').as_posix(),'OUTDIR='+out.as_posix(),'TRACE='+str(int(a.trace)),'TIMEOUT='+str(a.timeout)]
        if a.simulator=='iverilog':
            binary=short_path(BASE/'work/toolchain/iverilog/ucrt64/bin')
            os.environ['PATH']=str(binary)+os.pathsep+os.environ.get('PATH','')
            command=[binary/'iverilog.exe','-B',short_path(binary.parent/'lib/ivl'),'-g2001','-s','tb_workloads','-o',short_path(sim)/'workload.vvp']
            for key,value in parameters:command+=['-P',f'tb_workloads.{key}={value}']
            execute([*command,*map(short_path,rtl),short_path(testbench)],sim,out/'compile.log')
            execute([binary/'vvp.exe','-M',binary.parent/'lib/ivl',sim/'workload.vvp',*['+'+arg for arg in plusargs]],sim,out/'simulation_stdout.log')
        else:
            execute([a.vivado/'xvlog.bat',*rtl,testbench],sim,out/'compile.log')
            command=[a.vivado/'xelab.bat','work.tb_workloads','-s','workload_sim']
            for key,value in parameters:command+=['-generic_top',f'{key}={value}']
            execute(command,sim,out/'elaborate.log')
            args=[]
            for arg in plusargs:args+=['-testplusarg',arg]
            execute([a.vivado/'xsim.bat','workload_sim','-runall',*args,'-log','simulation.log'],sim,out/'simulation_stdout.log')
        content=(out/'simulation_stdout.log').read_text(errors='replace')
        if 'PASS: workload validated and metrics exported' not in content or 'FAIL:' in content:
            raise RuntimeError('Workload did not pass; inspect simulation_stdout.log')
        with (out/'metrics.csv').open() as f:metrics=dict(list(csv.reader(f))[1:])
        if metrics.get('validation_pass')!='1':raise RuntimeError('No validated metrics')
        manifest['status']='passed'
        combined=BASE/'outputs/workloads/comparison.csv'
        keys=['workload','run','sets','ways','line_bytes','policy','measured_cycles','native_instruction_count','hits','misses','evictions','reference_conflict_misses','cache_stall_cycles','logical_refill_bursts','logical_writeback_bursts','hit_rate','native_counter_cpi']
        exists=combined.exists()
        with combined.open('a',newline='') as f:
            writer=csv.DictWriter(f,fieldnames=keys)
            if not exists:writer.writeheader()
            row={key:metrics.get(key,'') for key in keys};row.update(workload=name,run=stamp);writer.writerow(row)
        print('PASS:',out)
    except BaseException as error:
        manifest['status']='failed';manifest['error']=str(error)
        (out/'manifest.json').write_text(json.dumps(manifest,indent=2))
        raise
    finally:
        (out/'manifest.json').write_text(json.dumps(manifest,indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('workload',choices=['aes_like','coremark','embench','all'])
    p.add_argument('--kernel',default='crc32');p.add_argument('--sets',type=int,default=16);p.add_argument('--ways',type=int,default=4)
    p.add_argument('--line-bytes',type=int,default=16);p.add_argument('--policy',type=int,choices=[0,1,2],default=0)
    p.add_argument('--latency',type=int,default=10);p.add_argument('--clock-ns',type=int,default=10)
    p.add_argument('--iterations',type=int,default=1);p.add_argument('--blocks',type=int,default=64)
    p.add_argument('--local-scale',type=int,help='Explicit Embench calibration-repeat override for shorter cache experiments')
    p.add_argument('--timeout',type=int,default=500000000);p.add_argument('--trace',action='store_true');p.add_argument('--no-build',action='store_true')
    p.add_argument('--simulator',choices=['vivado','iverilog'],default='vivado')
    p.add_argument('--vivado',type=Path,default=Path(r'C:\Xilinx\Vivado\2021.1\bin'))
    a=p.parse_args()
    if a.sets<1 or a.sets&(a.sets-1) or a.line_bytes<4 or a.line_bytes&(a.line_bytes-1) or min(a.ways,a.latency,a.clock_ns,a.iterations,a.blocks)<1:
        p.error('Positive values required; sets and line bytes must be powers of two')
    if a.sets*a.ways*a.line_bytes>524288:p.error('Cache exceeds modeled memory')
    if a.local_scale is not None and a.local_scale<1:p.error('local-scale must be >=1')
    names=['aes_like','coremark','embench_'+a.kernel] if a.workload=='all' else ['embench_'+a.kernel if a.workload=='embench' else a.workload]
    if a.kernel=='all':names=[n for n in names if n!='embench_all']+['embench_'+d.name for d in sorted((ROOT/'vendor/embench/src').iterdir()) if d.is_dir()]
    failed=[]
    # Icarus's Windows driver does not quote spaces in its helper paths.
    # A temporary drive alias avoids that without relocating any project files.
    if a.simulator=='iverilog' and os.name=='nt':
        for letter in 'RSTUVWY':
            if not Path(letter+':/').exists():
                MAPPED_DRIVE=letter+':'
                subprocess.run(['subst',MAPPED_DRIVE,str(BASE)],check=True)
                break
        if not MAPPED_DRIVE:raise SystemExit('No free drive letter for portable simulator alias')
    try:
        for name in names:
            try:run_one(name,a)
            except Exception as e:print('FAILED:',name,e);failed.append(name)
    finally:
        if MAPPED_DRIVE:subprocess.run(['subst',MAPPED_DRIVE,'/d'],check=True)
    sys.exit(1 if failed else 0)

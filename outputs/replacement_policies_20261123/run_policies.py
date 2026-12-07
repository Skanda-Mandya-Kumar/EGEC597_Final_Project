from pathlib import Path
import importlib.util,subprocess,csv,json,hashlib,shutil,concurrent.futures
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
spec=importlib.util.spec_from_file_location('runner',ROOT/'outputs/adaptive_scenarios_20261121/run_scenarios.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
OUT=HERE/'runs';OUT.mkdir(exist_ok=True);POLICIES=['LRU','FIFO','Random','LIFO']
def compile_top(policy):
 top=f'tb_replacement_{policy}';pp=OUT/f'{top}.pp.v';cfg=OUT/f'{top}.cfg';target=OUT/f'{top}.vvp'
 with pp.open('w')as f:subprocess.run([str(m.LIB/'ivlpp.exe'),'-L',*map(str,m.FILES),str(m.SIM/'tb_replacement_benchmarks.v')],stdout=f,check=True)
 cfg.write_text(f'root:{top}\nbasedir:{m.LIB.as_posix()}\nmodule:{m.LIB.as_posix()}/system.vpi\ngeneration:2005\nout:{target.as_posix()}\niwidth:32\nwidthcap:65536\n')
 subprocess.run([str(m.LIB/'ivl.exe'),'-C',str(cfg),'-C',str(m.LIB/'vvp.conf'),'--',str(pp)],cwd=m.LIB,check=True);return target
def execute(workload,p,target):
 folder=OUT/f'{workload}_{POLICIES[p]}';folder.mkdir(exist_ok=True)
 firmware=ROOT/f'PicoRV32_Project/benchmarks/fpga_images/{workload}/firmware.mem';shutil.copyfile(firmware,folder/'firmware.mem')
 with (folder/'run.log').open('w')as log:
  result=subprocess.run([str(m.BIN/'vvp.exe'),'-M',str(m.LIB),str(target),'+FIRMWARE=firmware.mem'],cwd=folder,stdout=log,stderr=subprocess.STDOUT,timeout=2400)
 text=(folder/'run.log').read_text()
 if result.returncode or 'PASS'not in text:raise RuntimeError(f'{workload} {POLICIES[p]}: {text[-1800:]}')
 r=dict(next(csv.DictReader((folder/'metrics.csv').open())));r={k:int(v)if k!='checksum_hex'else v for k,v in r.items()}
 r.update(workload=workload,policy=POLICIES[p],firmware_sha256=hashlib.sha256(firmware.read_bytes()).hexdigest(),source=str(folder/'metrics.csv'))
 print(workload,POLICIES[p],r['hits'],r['misses'],r['cycles'],flush=True);return r
if __name__=='__main__':
 targets=[compile_top(i)for i in range(4)];rows=[]
 with concurrent.futures.ThreadPoolExecutor(max_workers=4)as pool:
  futures=[pool.submit(execute,w,p,targets[p])for w in ['aes_like','coremark','embench_crc32']for p in range(4)]
  for future in concurrent.futures.as_completed(futures):rows.append(future.result());(OUT/'progress.json').write_text(json.dumps(rows,indent=2))
 for w in ['aes_like','coremark','embench_crc32']:
  rr=[r for r in rows if r['workload']==w]
  assert len({r['checksum_hex']for r in rr})==1 and len({r['firmware_sha256']for r in rr})==1
  assert len({r['accesses']for r in rr})==1 and len({r['native_instructions']for r in rr})==1
 result={'method':'Verilog RTL execution of PicoRV32 benchmark firmware','settings':{'sets':16,'ways':4,'line_bytes':16,'capacity_bytes':1024,'memory_bytes':131072,'memory_latency_cycles':10,'clock_hz':50000000,'security_mode':0,'random_seed_hex':'ACE1'},'rtl_sha256':{p.name:hashlib.sha256(p.read_bytes()).hexdigest()for p in m.FILES+[m.SIM/'tb_replacement_benchmarks.v']},'rows':sorted(rows,key=lambda r:(r['workload'],r['policy_id']))}
 (HERE/'results.json').write_text(json.dumps(result,indent=2));print('PASS all 12 replacement-policy benchmarks and counter identities',flush=True)

from pathlib import Path
import importlib.util,subprocess,csv,json,hashlib,shutil,concurrent.futures
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
spec=importlib.util.spec_from_file_location('runner',ROOT/'outputs/adaptive_scenarios_20261121/run_scenarios.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
OUT=HERE/'level_runs';OUT.mkdir(exist_ok=True)
def compile_top(mode):
 top=f'tb_levels_{mode}';pp=OUT/f'{top}.pp.v';cfg=OUT/f'{top}.cfg';target=OUT/f'{top}.vvp'
 with pp.open('w')as f:subprocess.run([str(m.LIB/'ivlpp.exe'),'-L',*map(str,m.FILES),str(m.SIM/'tb_cache_level_benchmarks.v')],stdout=f,check=True)
 cfg.write_text(f'root:{top}\nbasedir:{m.LIB.as_posix()}\nmodule:{m.LIB.as_posix()}/system.vpi\ngeneration:2005\nout:{target.as_posix()}\niwidth:32\nwidthcap:65536\n')
 subprocess.run([str(m.LIB/'ivl.exe'),'-C',str(cfg),'-C',str(m.LIB/'vvp.conf'),'--',str(pp)],cwd=m.LIB,check=True)
 return target
def execute(workload,mode,target):
 folder=OUT/f'{workload}_{mode}';folder.mkdir(exist_ok=True)
 firmware=ROOT/f'PicoRV32_Project/benchmarks/fpga_images/{workload}/firmware.mem';shutil.copyfile(firmware,folder/'firmware.mem')
 with (folder/'run.log').open('w')as f:
  p=subprocess.run([str(m.BIN/'vvp.exe'),'-M',str(m.LIB),str(target),'+FIRMWARE=firmware.mem'],cwd=folder,stdout=f,stderr=subprocess.STDOUT,timeout=1800)
 log=(folder/'run.log').read_text()
 if p.returncode or 'PASS'not in log:raise RuntimeError(f'{workload} mode {mode}: {log[-1000:]}')
 row=dict(next(csv.DictReader((folder/'metrics.csv').open())))
 row={k:int(v)if k!='checksum_hex'else v for k,v in row.items()}
 row.update(workload=workload,policy=['Normal','Alert','Hardened','Adaptive'][mode],source=str(folder/'metrics.csv'),firmware_sha256=hashlib.sha256(firmware.read_bytes()).hexdigest())
 print(workload,row['policy'],row['hits'],row['misses'],flush=True);return row
if __name__=='__main__':
 targets=[compile_top(i)for i in range(4)];rows=[]
 with concurrent.futures.ThreadPoolExecutor(max_workers=4)as pool:
  pending=[pool.submit(execute,w,i,targets[i])for w in ['aes_like','coremark','embench_crc32']for i in range(4)]
  for done in concurrent.futures.as_completed(pending):
   rows.append(done.result());(OUT/'progress.json').write_text(json.dumps(rows,indent=2))
 for workload in ['aes_like','coremark','embench_crc32']:
  records=[r for r in rows if r['workload']==workload]
  assert len({r['checksum_hex']for r in records})==1,(workload,'checksum mismatch')
  assert len({r['firmware_sha256']for r in records})==1
 result={'method':'RTL simulation of actual PicoRV32 benchmark firmware','settings':{'sets':16,'ways':4,'line_bytes':16,'memory_latency_cycles':10,'clock_hz':50000000,'window':128,'miss_limit':64,'evict_limit':16,'quiet_windows':3},'policies':{'Normal':'LRU, four available ways','Alert':'Random replacement, four ways','Hardened':'Random replacement plus two ways per address domain','Adaptive':'LRU normally; random in Alert; random plus partition in Hardened'},'rows':sorted(rows,key=lambda r:(r['workload'],r['config']))}
 (OUT/'results.json').write_text(json.dumps(result,indent=2));print('PASS all 12 workload/policy comparisons',flush=True)

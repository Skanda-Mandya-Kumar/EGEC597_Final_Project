from pathlib import Path
import importlib.util,csv,json,hashlib,subprocess,concurrent.futures
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
spec=importlib.util.spec_from_file_location('runner',ROOT/'outputs/adaptive_scenarios_20261121/run_scenarios.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
OUT=HERE/'level_traces';OUT.mkdir(exist_ok=True)
SOURCE=ROOT/'outputs/adaptive_scenarios_20261121/run_20261122T024343_812766Z'
def execute(source,target):
 folder=OUT/source.name;folder.mkdir(exist_ok=True);rows=list(csv.DictReader((source/'accesses.csv').open()))
 words=[]
 for r in rows:words.append(f"{int(r['phase']):08x}{r['address_hex']}{r['write_data_hex']}{int(r['write_mask_hex'],16):08x}{r['read_data_hex']}")
 (folder/'trace.mem').write_text('\n'.join(words)+'\n')
 with (folder/'run.log').open('w')as f:
  p=subprocess.run([str(m.BIN/'vvp.exe'),'-M',str(m.LIB),str(target),f'+COUNT={len(rows)}',f'+IDLE={int(source.name.startswith("sustained_then_idle"))}'],cwd=folder,stdout=f,stderr=subprocess.STDOUT,timeout=300)
 log=(folder/'run.log').read_text()
 if p.returncode or 'PASS'not in log:raise RuntimeError(log[-2000:])
 result=[]
 for r in csv.DictReader((folder/'metrics.csv').open()):
  r={k:int(v)for k,v in r.items()};r.update(scenario=source.name.split('_seed')[0],seed=int(source.name.split('_seed')[1]),policy=['Normal','Alert','Hardened','Adaptive'][r['config']],accesses=len(rows),trace_sha256=hashlib.sha256((folder/'trace.mem').read_bytes()).hexdigest(),source=str(folder/'metrics.csv'));result.append(r)
 print('PASS',source.name,len(rows),flush=True);return result
if __name__=='__main__':
 target=m.compile_sim('tb_cache_level_trace',OUT);sources=[p for p in SOURCE.iterdir()if p.is_dir()and p.name.startswith(('normal_locality_seed','sustained_then_quiet_seed','sustained_then_idle_seed'))]
 result=[]
 with concurrent.futures.ThreadPoolExecutor(max_workers=2)as pool:
  for done in concurrent.futures.as_completed([pool.submit(execute,s,target)for s in sources]):result+=done.result()
 for name in {r['scenario']for r in result}:
  for seed in {r['seed']for r in result if r['scenario']==name}:
   paired=[r for r in result if r['scenario']==name and r['seed']==seed];assert len(paired)==4 and len({r['trace_sha256']for r in paired})==1
 (OUT/'results.json').write_text(json.dumps({'method':'Matched access-trace RTL replay; identical inputs in all four policies','rows':result},indent=2));print('PASS 36 paired cache comparisons',flush=True)

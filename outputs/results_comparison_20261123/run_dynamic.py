from pathlib import Path
import importlib.util,random,csv,json,subprocess,hashlib,concurrent.futures
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
spec=importlib.util.spec_from_file_location('runner',ROOT/'outputs/adaptive_scenarios_20261121/run_scenarios.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
OUT=HERE/'dynamic_runs';OUT.mkdir(exist_ok=True)
PHASES=[(0,'Quiet warmup',1024,0),(1,'Short probes',128,.95),(2,'Quiet recovery',768,0),
 (3,'Rising pressure',128,.75),(4,'Sustained pressure',640,.95),(5,'Recovery after pressure',1152,0),
 (6,'Intermittent probes',256,.30),(7,'Repeated pressure',768,.95),(8,'Second recovery',1152,0),
 (9,'Final pressure',512,.95),(10,'Idle recovery',0,0),(11,'Quiet return',768,0)]
def execute(seed,target):
 folder=OUT/f'seed_{seed}';folder.mkdir(exist_ok=True);rng=random.Random(seed);expected=list(range(32768));words=[];trace_rows=[]
 for phase,label,count,pressure in PHASES:
  if phase==10:
   words.append(f'{phase:08x}ffffffff000000000000000000000000');continue
  for _ in range(count):
   attacker=rng.random()<pressure
   if attacker:addr=0x12000+rng.randrange(32)*256+rng.randrange(4)*4
   else:addr=0x8000+rng.randrange(8)*16+rng.randrange(3)*256+rng.randrange(4)*4
   data=rng.getrandbits(32);mask=rng.choice([5,15])if rng.random()<.17 else 0;want=expected[addr//4]
   words.append(f'{phase:08x}{addr:08x}{data:08x}{mask:08x}{want:08x}')
   trace_rows.append({'phase':phase,'actor':'probe'if attacker else'background','address':hex(addr),'write_mask':mask,'data':data})
   for b in range(4):
    if mask&(1<<b):expected[addr//4]=(expected[addr//4]&~(255<<(b*8)))|(data&(255<<(b*8)))
 (folder/'trace.mem').write_text('\n'.join(words)+'\n')
 with (folder/'run.log').open('w')as f:
  p=subprocess.run([str(m.BIN/'vvp.exe'),'-M',str(m.LIB),str(target),f'+COUNT={len(words)}'],cwd=folder,stdout=f,stderr=subprocess.STDOUT,timeout=400)
 log=(folder/'run.log').read_text()
 if p.returncode or 'PASS'not in log:raise RuntimeError(log[-2000:])
 def read(name):return [{k:int(v)for k,v in r.items()}for r in csv.DictReader((folder/name).open())]
 rows=read('intervals.csv');events=read('transitions.csv');accesses=read('adaptive_accesses.csv')
 for i in {r['interval']for r in rows}:
  paired=[r for r in rows if r['interval']==i];assert len(paired)==4
  assert len({r['hits']+r['misses']for r in paired})==1
  assert all(r['hits']+r['misses']in(0,128)for r in paired)
 adaptive=[r for r in rows if r['config']==3]
 assert {r['mode_end']for r in adaptive}=={0,1,2}
 assert adaptive[-1]['mode_end']==0
 mode_stats=[]
 for mode in range(3):
  selected=[a for a in accesses if a['mode_used']==mode]
  mode_stats.append({'mode':mode,'accesses':len(selected),**{k:sum(a[k]for a in selected)for k in ['hits','misses','evictions','writebacks','stalls']}})
 assert sum(a['hits']+a['misses']for a in accesses)==len(trace_rows)
 assert sum(r['hits']for r in adaptive)==sum(a['hits']for a in accesses)
 assert sum(r['misses']for r in adaptive)==sum(a['misses']for a in accesses)
 for r in rows:r.update(seed=seed,policy=['Normal','Alert','Hardened','Adaptive'][r['config']],phase_name=PHASES[r['phase']][1])
 for r in events:r.update(seed=seed,phase_name=PHASES[r['phase']][1])
 print('PASS',seed,'intervals',len(adaptive),'mode transitions',events[-1]['transition_count'],flush=True)
 return {'seed':seed,'rows':rows,'events':events,'mode_stats':mode_stats,'trace_sha256':hashlib.sha256((folder/'trace.mem').read_bytes()).hexdigest(),'accesses':len(trace_rows),'source':str(folder)}
if __name__=='__main__':
 target=m.compile_sim('tb_dynamic_cache_levels',OUT)
 with concurrent.futures.ThreadPoolExecutor(max_workers=2)as pool:runs=list(pool.map(lambda seed:execute(seed,target),[20261123,20269042,20276961]))
 result={'method':'Verilog RTL simulation of the integrated cache and monitor; identical seeded traffic for all policies','phases':PHASES,'window':128,'miss_threshold':64,'eviction_threshold':16,'quiet_windows':3,'idle_cycles':4096,'clock_hz':50000000,'rtl_sha256':{p.name:hashlib.sha256(p.read_bytes()).hexdigest()for p in m.FILES+[m.SIM/'tb_dynamic_cache_levels.v']},'runs':runs}
 (OUT/'results.json').write_text(json.dumps(result,indent=2));print('PASS all dynamic scenarios',flush=True)

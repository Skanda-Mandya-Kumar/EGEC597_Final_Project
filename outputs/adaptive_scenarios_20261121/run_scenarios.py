"""Seeded adaptive-cache RTL experiments. These are simulation, not FPGA captures."""
from pathlib import Path
from datetime import datetime,timezone
import argparse,csv,hashlib,json,os,random,secrets,subprocess,sys
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
RTL=ROOT/'PicoRV32_Project/rtl';SIM=ROOT/'PicoRV32_Project/sim'
LIB=ROOT/'work/toolchain/iverilog/ucrt64/lib/ivl';BIN=LIB.parents[1]/'bin'
os.environ['PATH']=str(BIN)+os.pathsep+os.environ.get('PATH','')
CASES=['normal_locality','alert_then_recovery','sustained_then_quiet','sustained_then_idle','separated_bursts','benign_stream_false_positive']
FILES=[RTL/x for x in ['cache_security_monitor.v','picorv32.v','backing_memory.v','soc_top.v']]
def compile_sim(top,out):
 pp=out/(top+'.pp.v');cfg=out/(top+'.cfg');target=out/(top+'.vvp')
 with pp.open('w')as f:subprocess.run([str(LIB/'ivlpp.exe'),'-L',*map(str,FILES),str(SIM/(top+'.v'))],stdout=f,check=True)
 cfg.write_text(f'root:{top}\nbasedir:{LIB.as_posix()}\nmodule:{LIB.as_posix()}/system.vpi\ngeneration:2005\nout:{target.as_posix()}\niwidth:32\nwidthcap:65536\n')
 subprocess.run([str(LIB/'ivl.exe'),'-C',str(cfg),'-C',str(LIB/'vvp.conf'),'--',str(pp)],cwd=LIB,check=True)
 return target
def execute(target,folder,args=()):
 folder.mkdir(parents=True,exist_ok=True)
 with (folder/'simulation.log').open('w')as f:
  p=subprocess.run([str(BIN/'vvp.exe'),'-M',str(LIB),str(target),*args],cwd=folder,stdout=f,stderr=subprocess.STDOUT,timeout=180)
 text=(folder/'simulation.log').read_text()
 if p.returncode or 'PASS'not in text:raise RuntimeError(text[-5000:])
 print(next(x for x in text.splitlines()if x.startswith('PASS')),flush=True)
 return text
def firmware(seed,folder):
 words=[0x00000013]*32768;pc=0;labels={};patches=[];rng=random.Random(seed)
 def emit(word):
  nonlocal pc
  words[pc//4]=word&0xffffffff;pc+=4
 def label(name):labels[name]=pc
 def ins_i(rd,rs,imm,funct=0,opcode=0x13):emit(((imm&4095)<<20)|(rs<<15)|(funct<<12)|(rd<<7)|opcode)
 def li(rd,value):
  value&=0xffffffff;s=value if value<2**31 else value-2**32;hi=(s+2048)>>12;lo=s-(hi<<12)
  emit(((hi&0xfffff)<<12)|(rd<<7)|0x37);ins_i(rd,rd,lo)
 def sw(rs,base,off):emit((((off&4095)>>5)<<25)|(rs<<20)|(base<<15)|(2<<12)|((off&31)<<7)|0x23)
 def bne(rs,rt,target):patches.append((pc,'b',target,rs,rt));emit(0)
 def jump(target):patches.append((pc,'j',target,0,0));emit(0)
 def phase(n):li(1,n);sw(1,20,4)
 li(20,0x10000000);li(21,0x10000+(seed%32)*4);li(3,seed^0x12345);sw(3,21,0)
 li(1,1);sw(1,20,8);phase(1);li(2,1200+seed%200);label('quiet1')
 ins_i(4,21,0,2,3);bne(4,3,'fail');ins_i(2,2,-1);bne(2,0,'quiet1')
 phase(2);li(10,64+seed%32);order=list(range(16));rng.shuffle(order);jump('node'+str(order[0]))
 label('after_storm');phase(3);li(1,2);sw(1,20,8);li(2,2200+seed%200);label('quiet2')
 ins_i(4,21,0,2,3);bne(4,3,'fail');ins_i(2,2,-1);bne(2,0,'quiet2')
 phase(9);li(1,2);sw(1,20,8);sw(0,20,0);label('halt');jump('halt')
 label('fail');li(1,1);sw(1,20,0);label('fail_halt');jump('fail_halt')
 for n,node in enumerate(order):
  pc=0x2000+node*256+12;label('node'+str(node))
  if n<len(order)-1:jump('node'+str(order[n+1]))
  else:ins_i(10,10,-1);bne(10,0,'node'+str(order[0]));jump('after_storm')
 for address,kind,target,rs,rt in patches:
  off=labels[target]-address
  if kind=='j':
   assert off%2==0 and -2**20<=off<2**20
   b=off&0x1fffff;word=((b>>20)<<31)|(((b>>1)&1023)<<21)|(((b>>11)&1)<<20)|(((b>>12)&255)<<12)|0x6f
  else:
   assert off%2==0 and -4096<=off<=4094
   b=off&8191;word=((b>>12)<<31)|(((b>>5)&63)<<25)|(rt<<20)|(rs<<15)|(1<<12)|(((b>>1)&15)<<8)|(((b>>11)&1)<<7)|0x63
  words[address//4]=word
 (folder/'firmware.mem').write_text('\n'.join(f'{x:08x}'for x in words)+'\n')
 (folder/'firmware_manifest.json').write_text(json.dumps({'seed':seed,'measurement_stops_before_recovery':True,'node_order':order,'node_address_rule':'0x2000 + node*256 + 12','quiet_loops':[1200+seed%200,2200+seed%200],'storm_sweeps':64+seed%32,'data_address':0x10000+(seed%32)*4,'labels':labels},indent=2))
def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--seed',type=int,help='Omit for a fresh random traffic seed; the chosen value is recorded.')
 parser.add_argument('--seeds',type=int,default=3);parser.add_argument('--cases',nargs='+',type=int,default=list(range(6)),choices=range(6))
 parser.add_argument('--no-cpu',action='store_true');parser.add_argument('--vcd',action='store_true')
 a=parser.parse_args();base=(a.seed if a.seed is not None else secrets.randbits(31))&0x7fffffff
 if a.seeds<1:parser.error('--seeds must be positive')
 out=HERE/('run_'+datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ'));out.mkdir(parents=True)
 print('RTL simulation only. Seed:',base,'Output:',out,flush=True)
 manifest={'source':'RTL simulation, synthetic traffic','base_seed':base,'clock_hz':50000000,'parameters':{'sets':16,'ways':4,'line_bytes':16,'latency':10,'window':128,'miss_limit':64,'evict_limit':16,'quiet_windows':3,'simulation_idle_cycles':4096,'hardware_default_idle_cycles':50000000},'rtl_sha256':{f.name:hashlib.sha256(f.read_bytes()).hexdigest()for f in FILES},'cases':[]}
 unit=compile_sim('tb_monitor_boundaries',out);execute(unit,out/'threshold_boundaries')
 native=compile_sim('tb_adaptive_scenarios',out)
 for case in a.cases:
  for n in range(a.seeds):
   seed=(base+case*10007+n*7919)&0x7fffffff
   folder=out/f'{CASES[case]}_seed{seed}'
   args=[f'+CASE={case}',f'+SEED={seed}']
   if a.vcd and case==2 and n==0:args+=['+DUMP']
   execute(native,folder,args)
   record=dict(next(csv.DictReader((folder/'summary.csv').open())))
   record.update(scenario=CASES[case],folder=folder.name,traffic_sha256=hashlib.sha256((folder/'accesses.csv').read_bytes()).hexdigest())
   manifest['cases'].append(record)
 if not a.no_cpu:
  cpu=compile_sim('tb_adaptive_cpu_stress',out)
  for n in range(a.seeds):
   seed=(base+n*7919)&0x7fffffff;folder=out/f'actual_picorv32_seed{seed}';folder.mkdir()
   firmware(seed,folder);execute(cpu,folder,['+FIRMWARE=firmware.mem'])
   record=dict(next(csv.DictReader((folder/'summary.csv').open())))
   record.update(scenario='actual_picorv32',seed=seed,folder=folder.name,traffic_sha256=hashlib.sha256((folder/'accesses.csv').read_bytes()).hexdigest())
   manifest['cases'].append(record)
 for name in {r['scenario']for r in manifest['cases']}:
  records=[r for r in manifest['cases']if r['scenario']==name]
  if len(records)>1:assert len({r['traffic_sha256']for r in records})>1,(name,'traffic did not vary across seeds')
 (out/'manifest.json').write_text(json.dumps(manifest,indent=2))
 fields=sorted({k for r in manifest['cases']for k in r})
 with (out/'scenario_comparison.csv').open('w',newline='')as f:
  w=csv.DictWriter(f,fieldnames=fields);w.writeheader();w.writerows(manifest['cases'])
 (HERE/'latest_run.txt').write_text(str(out))
 print('PASS all selected scenarios; independent traffic traces differ across seeds. Results:',out,flush=True)
if __name__=='__main__':main()

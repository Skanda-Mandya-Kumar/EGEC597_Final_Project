"""Synthetic verification only; never added to the real 12-run results dataset."""
from pathlib import Path
import os,subprocess,sys,importlib.util,json,tempfile
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
RTL=ROOT/'PicoRV32_Project/rtl';SIM=ROOT/'PicoRV32_Project/sim'
LIB=ROOT/'work/toolchain/iverilog/ucrt64/lib/ivl';BIN=LIB.parents[1]/'bin'
os.environ['PATH']=str(BIN)+os.pathsep+os.environ.get('PATH','')
QA=HERE/'test_artifacts';QA.mkdir(exist_ok=True)
def simulate(top,files):
 pp=QA/(top+'.pp.v');cfg=QA/(top+'.cfg');vvp=QA/(top+'.vvp')
 with pp.open('w')as f:subprocess.run([str(LIB/'ivlpp.exe'),'-L',*map(str,files)],stdout=f,check=True)
 cfg.write_text(f'root:{top}\nbasedir:{LIB.as_posix()}\nmodule:{LIB.as_posix()}/system.vpi\ngeneration:2005\nout:{vvp.as_posix()}\niwidth:32\nwidthcap:65536\n')
 subprocess.run([str(LIB/'ivl.exe'),'-C',str(cfg),'-C',str(LIB/'vvp.conf'),'--',str(pp)],cwd=LIB,check=True)
 result=subprocess.run([str(BIN/'vvp.exe'),'-M',str(LIB),str(vvp)],capture_output=True,text=True,timeout=30)
 (QA/(top+'.log')).write_text(result.stdout+result.stderr)
 assert result.returncode==0 and 'PASS' in result.stdout,result.stdout+result.stderr
 print(result.stdout);return result.stdout
simulate('tb_repeat_memory',[RTL/'backing_memory.v',SIM/'tb_repeat_memory.v'])
simulate('tb_repeat_cpu',[RTL/f for f in ['benchmark_repeat.v','cache_security_monitor.v','picorv32.v','backing_memory.v','soc_top.v']]+[SIM/'tb_repeat_cpu.v'])
simulate('tb_bram_reset',[RTL/f for f in ['benchmark_repeat.v','cache_security_monitor.v','picorv32.v','backing_memory.v','soc_top.v','uart_tx.v','uart_metrics.v','nexys4ddr_uart_top.v']]+[SIM/'tb_bram_reset.v'])
for name in ['tb_security_monitor','tb_security_cache','tb_security_adaptive']:
 simulate(name,[RTL/f for f in ['cache_security_monitor.v','picorv32.v','backing_memory.v','soc_top.v']]+[SIM/(name+'.v')])
# Build a v3 serial test from the existing v2 fixture; all counters are synthetic.
t=(SIM/'tb_security_uart.v').read_text().replace('tb_security_uart','tb_experiment_uart').replace('.SECURITY_REPORT(1)', '.SECURITY_REPORT(2),.MODE_ID(3)').replace('.clk(clk),.resetn(resetn),.status', '.run_id(32\'d123),.clk(clk),.resetn(resetn),.status').replace('n<172','n<184')
tb=QA/'tb_experiment_uart.v';tb.write_text(t)
wire=simulate('tb_experiment_uart',[RTL/'uart_tx.v',RTL/'uart_metrics.v',tb])
sys.path.insert(0,str(ROOT/'outputs/uart'))
from capture_uart import parse_frame,HEADERS
row=parse_frame(next(x for x in wire.splitlines()if x.startswith('PICO3,')))
assert row[22:]==[3,123] and row[18:22]==[4,2,2,5],row
spec=importlib.util.spec_from_file_location('experiment',HERE/'experiment.py');exp=importlib.util.module_from_spec(spec);spec.loader.exec_module(exp)
rows=[]
for run in [0,0,1,1,2,2]:
 d=dict(zip(HEADERS,row));d.update(run_id=run,status='PASS');rows.append(d)
assert [r['run_id'] for r in exp.summarize(rows,0)]==[1,2]
with tempfile.TemporaryDirectory(dir=QA)as temp:
 base=Path(temp)
 for n,complete in [(1,True),(2,False)]:
  folder=base/'sessions'/str(n);folder.mkdir(parents=True)
  (folder/'session.json').write_text(json.dumps({'workload':'aes','mode':0,'complete':complete}))
 assert exp.latest_sessions(base)[0]['complete'] is True
print('PASS PICO3 mode/run identity, distinct-run deduplication, incomplete-retry selection')
import types,contextlib,io
def fake_frame(sequence,mode=3):
 values=[sequence,1,0xdd,1000,90,10,3,2,500,50000000,4,2,2,5,mode,sequence//2]
 widths=[8,2,2,16,16,16,16,16,16,8,8,8,8,8,2,8]
 payload='PICO3,'+','.join(f'{v:0{w}X}' for v,w in zip(values,widths));check=0
 for b in payload.encode():check^=b
 return f'{payload},{check:02X}\r\n'.encode()
class FakePort:
 now=0;sequence=0;mode=3
 def __init__(self,*args,**kwargs):self.now=0;self.sequence=0;FakePort.current=self
 def __enter__(self):return self
 def __exit__(self,*args):pass
 def readline(self,*args):
  self.now+=1;data=fake_frame(self.sequence,self.mode);self.sequence+=1;return data
original_here,original_report,original_clock=exp.HERE,exp.report,exp.time.monotonic
old_serial=sys.modules.get('serial')
try:
 sys.modules['serial']=types.SimpleNamespace(Serial=FakePort,SerialException=OSError)
 exp.report=lambda *args:None
 exp.time.monotonic=lambda:getattr(getattr(FakePort,'current',None),'now',0)
 with tempfile.TemporaryDirectory(dir=QA)as temp:
  exp.HERE=Path(temp)
  args=types.SimpleNamespace(seconds=120,workload='aes',mode=3,port='UNIT_TEST')
  with contextlib.redirect_stdout(io.StringIO()):code=exp.collect(args)
  capture=exp.latest_sessions(exp.HERE)[0]
  assert code==0 and capture['complete'] and capture['capture_seconds']>=120
  assert len(capture['trials'])==60 and capture['trials'][0]['run_id']==1
  FakePort.mode=1
  with contextlib.redirect_stdout(io.StringIO()):code=exp.collect(args)
  failed=[json.loads(f.read_text())for f in exp.HERE.glob('sessions/*/session.json')if 'Wrong bitstream' in f.read_text()]
  assert code==1 and failed and not failed[0]['complete']
finally:
 exp.HERE,exp.report,exp.time.monotonic=original_here,original_report,original_clock
 if old_serial is None:sys.modules.pop('serial',None)
 else:sys.modules['serial']=old_serial
print('PASS simulated-clock 120-second coverage, 60 unique executions, wrong-mode rejection (no device data)')

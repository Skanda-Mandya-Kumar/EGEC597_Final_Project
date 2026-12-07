from pathlib import Path
import importlib.util,subprocess
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
spec=importlib.util.spec_from_file_location('runner',ROOT/'outputs/adaptive_scenarios_20261121/run_scenarios.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
OUT=HERE/'validation';OUT.mkdir(exist_ok=True)
def instruction_i(rd,rs,imm,funct=0,op=0x13):return ((imm&4095)<<20)|(rs<<15)|(funct<<12)|(rd<<7)|op
def store(rs,base,off):return (((off&4095)>>5)<<25)|(rs<<20)|(base<<15)|(2<<12)|((off&31)<<7)|0x23
def branch(rs,rt,off):
 v=off&8191;return ((v>>12)<<31)|(((v>>5)&63)<<25)|(rt<<20)|(rs<<15)|(1<<12)|(((v>>1)&15)<<8)|(((v>>11)&1)<<7)|0x63
if __name__=='__main__':
 target=m.compile_sim('tb_replacement_rules',OUT);m.execute(target,OUT/'rules')
 code=[(0x10000<<12)|(20<<7)|0x37,instruction_i(1,0,1),store(1,20,8),instruction_i(2,0,20),(2<<12)|(21<<7)|0x37,instruction_i(3,0,12),store(3,21,0),instruction_i(4,21,0,2,3),branch(4,3,32),instruction_i(21,21,256),instruction_i(2,2,-1),branch(2,0,-20),instruction_i(1,0,2),store(1,20,8),store(0,20,0),0x6f,store(1,20,0),0x6f]
 words=list(range(32768));words[:len(code)]=code
 for policy in range(4):
  folder=OUT/f'counters_{policy}';folder.mkdir(exist_ok=True);(folder/'firmware.mem').write_text('\n'.join(f'{w:08x}'for w in words)+'\n')
  binary=HERE/f'runs/tb_replacement_{policy}.vvp'
  with (folder/'run.log').open('w')as f:p=subprocess.run([str(m.BIN/'vvp.exe'),'-M',str(m.LIB),str(binary),'+FIRMWARE=firmware.mem'],cwd=folder,stdout=f,stderr=subprocess.STDOUT,timeout=60)
  text=(folder/'run.log').read_text();assert p.returncode==0 and 'PASS'in text,text
  print(text.strip(),flush=True)
 print('PASS four-policy profiling counter smoke tests',flush=True)

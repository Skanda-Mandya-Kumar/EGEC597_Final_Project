"""Use portable Icarus helpers directly, avoiding its Windows space-in-path driver bug."""
from pathlib import Path
import subprocess
import os
import sys
root=Path(__file__).resolve().parents[2]
out=Path(__file__).resolve().parent
lib=root/'work/toolchain/iverilog/ucrt64/lib/ivl'
binary=root/'work/toolchain/iverilog/ucrt64/bin'
os.environ['PATH']=str(binary)+os.pathsep+os.environ.get('PATH','')
rtl=root/'PicoRV32_Project/rtl';sim=root/'PicoRV32_Project/sim'
def run(top,sources):
    pp=out/(top+'.pp.v');target=out/(top+'.vvp');config=out/(top+'.cfg')
    with pp.open('w') as f:
        subprocess.run([str(lib/'ivlpp.exe'),'-L',*map(str,sources)],stdout=f,check=True)
    config.write_text(f'root:{top}\nbasedir:{lib.as_posix()}\nmodule:{lib.as_posix()}/system.vpi\ngeneration:2005\nout:{target.as_posix()}\niwidth:32\nwidthcap:65536\n')
    subprocess.run([str(lib/'ivl.exe'),'-C',str(config),'-C',str(lib/'vvp.conf'),'--',str(pp)],check=True,cwd=lib)
    result=subprocess.run([str(binary/'vvp.exe'),'-M',str(lib),str(target)],capture_output=True,text=True,timeout=600)
    (out/(top+'.log')).write_text(result.stdout+result.stderr)
    print(result.stdout,result.stderr)
    if result.returncode or not ('PASS' in result.stdout or 'UART_TEST_COMPLETE' in result.stdout):raise RuntimeError(top+' failed')
    return result.stdout
run('tb_security_monitor',[rtl/'cache_security_monitor.v',sim/'tb_security_monitor.v'])
run('tb_security_fixed',[rtl/'cache_security_monitor.v',sim/'tb_security_fixed.v'])
run('tb_security_cache',[rtl/f for f in ['cache_security_monitor.v','picorv32.v','backing_memory.v','soc_top.v']]+[sim/'tb_security_cache.v'])
run('tb_security_adaptive',[rtl/f for f in ['cache_security_monitor.v','picorv32.v','backing_memory.v','soc_top.v']]+[sim/'tb_security_adaptive.v'])
text=run('tb_security_uart',[rtl/'uart_tx.v',rtl/'uart_metrics.v',sim/'tb_security_uart.v'])
sys.path.insert(0,str(root/'outputs'/'uart'))
from capture_uart import parse_frame
row=parse_frame(next(line for line in text.splitlines() if line.startswith('PICO2,')))
assert row[5:10]==[90,10,3,2,500] and row[16:]==[True,True,4,2,2,5,None,None],row
text=run('tb_uart',[rtl/'uart_tx.v',rtl/'uart_metrics.v',root/'outputs'/'uart'/'tb_uart.v'])
row=parse_frame(next(line for line in text.splitlines() if line.startswith('PICO1,')))
assert row[5:10]==[90,10,3,2,500] and row[18:]==[None]*6,row
print('PASS actual simulated UART bitstreams decoded by PC parser (PICO1 and PICO2)')
run('tb_security_aes',[rtl/f for f in ['cache_security_monitor.v','picorv32.v','backing_memory.v','soc_top.v']]+[sim/'tb_security_aes.v'])

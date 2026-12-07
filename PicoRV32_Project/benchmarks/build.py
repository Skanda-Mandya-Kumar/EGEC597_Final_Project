"""Build RV32I firmware, preserving upstream algorithms and source revisions."""
import argparse, hashlib, json, shutil, struct, subprocess, re
from pathlib import Path
ROOT=Path(__file__).resolve().parent
WORK=ROOT.parents[1]/'work/toolchain'
def compiler():
    p=shutil.which('riscv-none-elf-gcc') or shutil.which('riscv32-unknown-elf-gcc') or shutil.which('riscv64-unknown-elf-gcc')
    if p:return Path(p)
    matches=list(WORK.glob('*/bin/riscv-none-elf-gcc.exe'))
    if not matches:raise SystemExit('RISC-V compiler missing; see benchmarks README.')
    return matches[0]
def aes_expected(blocks):
    table=[((i*29+37)^((i<<3)|(i>>5)))&255 for i in range(256)]
    a=[[(b*17+i*11)&255 for i in range(16)] for b in range(blocks)]
    for r in range(10):
        for b in range(blocks):
            t=[table[a[b][(i+r)%16]^((r*13+i)&255)] for i in range(16)]
            a[b]=[(t[i]^t[(i+1)%16]^((t[(i+4)%16]<<1)|(t[(i+4)%16]>>7)))&255 for i in range(16)]
    h=2166136261
    for block in a:
        for v in block:h=((h^v)*16777619)&0xffffffff
    return h
def run(args):
    print(' '.join(map(str,args)),flush=True)
    subprocess.run(list(map(str,args)),check=True)

def upstream_revisions():
    """Do not mistake this project's HEAD for a vendored benchmark revision."""
    pinned=json.loads((ROOT/'vendor/UPSTREAM_REVISIONS.json').read_text())
    commits={}
    for name in ['coremark','embench']:
        directory=ROOT/'vendor'/name
        if (directory/'.git').exists():
            commits[name]=subprocess.check_output(['git','-C',str(directory),'rev-parse','HEAD'],text=True).strip()
        else:
            commits[name]=pinned[name]
    return commits
def build(name,iterations=1,blocks=64,local_scale=None,memory_bytes=524288,profile='simulation'):
    cc=compiler();out=ROOT/('fpga_images' if profile=='fpga' else 'images')/name;out.mkdir(parents=True,exist_ok=True)
    flags=['-march=rv32i_zicsr_zicntr','-mabi=ilp32','-O2','-std=gnu11','-g','-ffreestanding','-fno-builtin','-ffunction-sections','-fdata-sections','-msmall-data-limit=0','-mno-relax']
    includes=['-I'+str(ROOT/'common')];defines=[]
    sources=[ROOT/'common/start.S',ROOT/'common/syscalls.c']
    if name=='aes_like':
        sources += [ROOT/'aes_like/main.c'];defines += [f'-DAES_BLOCKS={blocks}',f'-DAES_EXPECTED={aes_expected(blocks)}u']
    elif name=='coremark':
        up=ROOT/'vendor/coremark';port=ROOT/'coremark'
        shutil.copy2(up/'barebones/core_portme.h',port/'core_portme.h')
        includes += ['-I'+str(port),'-I'+str(up)]
        defines += ['-DHAS_FLOAT=0','-DHAS_TIME_H=0','-DUSE_CLOCK=0','-DHAS_STDIO=0','-DHAS_PRINTF=0','-DMAIN_HAS_NOARGC=1','-DMEM_METHOD=MEM_STATIC','-DTOTAL_DATA_SIZE=2000',f'-DITERATIONS={iterations}','-DFLAGS_STR="RV32I O2 cache experiment"']
        sources += [up/p for p in ['core_main.c','core_list_join.c','core_matrix.c','core_state.c','core_util.c']]+[port/'port.c']
    else:
        kernel=name.removeprefix('embench_');up=ROOT/'vendor/embench'
        directory=up/'src'/kernel
        if not directory.is_dir():raise SystemExit('Unknown Embench kernel: '+kernel)
        includes += ['-I'+str(up/'support'),'-I'+str(directory)]
        defines += ['-DCPU_MHZ=1','-DGLOBAL_SCALE_FACTOR=1']
        kernel_sources=list(directory.glob('*.c'))
        if local_scale is not None:
            generated=out/'scaled_sources';generated.mkdir(exist_ok=True)
            scaled=[]
            for source in kernel_sources:
                target=generated/source.name
                target.write_text(re.sub(r'(#define\s+LOCAL_SCALE_FACTOR\s+)\d+',lambda m:m.group(1)+str(local_scale),source.read_text()))
                scaled.append(target)
            kernel_sources=scaled
        sources += kernel_sources+[up/'support/beebsc.c',ROOT/'embench/main.c']
    objects=[]
    for i,source in enumerate(sources):
        obj=out/f'{i}_{source.stem}.o';extra=['-Dmain=coremark_main'] if source.name=='core_main.c' else []
        run([cc,*flags,*includes,*defines,*extra,*(['-include','stddef.h'] if source.suffix=='.c' else []),'-c',source,'-o',obj]);objects.append(obj)
    elf=out/'firmware.elf'
    run([cc,*flags,'-nostartfiles','-Wl,--gc-sections','-Wl,-Map='+str(out/'firmware.map'),'-Wl,--defsym=__ram_bytes='+str(memory_bytes),'-T',ROOT/'common/link.ld',*objects,'-Wl,--start-group','-lc','-lm','-lgcc','-Wl,--end-group','-o',elf])
    objcopy=cc.with_name(cc.name.replace('gcc','objcopy'));size=cc.with_name(cc.name.replace('gcc','size'))
    run([objcopy,'-O','binary',elf,out/'firmware.bin']);run([size,elf])
    binary=(out/'firmware.bin').read_bytes();binary+=bytes((-len(binary))%4)
    if len(binary)>memory_bytes:raise SystemExit('Firmware exceeds backing memory')
    with (out/'firmware.hex').open('w') as f:
        for (word,) in struct.iter_unpack('<I',binary):f.write(f'{word:08x}\n')
    if profile=='fpga':
        # Full initialization avoids unspecified contents and short-file warnings.
        with (out/'firmware.mem').open('w') as f:
            for (word,) in struct.iter_unpack('<I',binary+bytes(memory_bytes-len(binary))):f.write(f'{word:08x}\n')
    commits=upstream_revisions()
    manifest={'workload':name,'compiler':subprocess.check_output([str(cc),'--version'],text=True).splitlines()[0],'flags':flags,'definitions':defines,'upstream_commits':commits,'binary_bytes':len(binary),'elf_sha256':hashlib.sha256(elf.read_bytes()).hexdigest(),'aes_blocks':blocks if name=='aes_like' else None,'coremark_iterations':iterations if name=='coremark' else None,'official_score':False,'embench_global_scale':1 if name.startswith('embench_') else None,'embench_local_scale_override':local_scale if name.startswith('embench_') else None}
    manifest.update(profile=profile,memory_bytes=memory_bytes)
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2))
    return out
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('workload',choices=['aes_like','coremark','embench','all']);p.add_argument('--kernel',default='crc32');p.add_argument('--iterations',type=int,default=1);p.add_argument('--blocks',type=int,default=64);p.add_argument('--local-scale',type=int)
    p.add_argument('--profile',choices=['simulation','fpga'],default='simulation');p.add_argument('--memory-bytes',type=int)
    a=p.parse_args()
    if a.memory_bytes is None:a.memory_bytes=131072 if a.profile=='fpga' else 524288
    if a.iterations<1 or a.blocks<1:p.error('iterations/blocks must be >=1')
    names=['aes_like','coremark','embench_'+a.kernel] if a.workload=='all' else ['embench_'+a.kernel if a.workload=='embench' else a.workload]
    if a.kernel=='all':names=[n for n in names if n!='embench_all']+['embench_'+d.name for d in sorted((ROOT/'vendor/embench/src').iterdir()) if d.is_dir()]
    if a.local_scale is not None and a.local_scale<1:p.error('local-scale must be >=1')
    for name in names:build(name,a.iterations,a.blocks,a.local_scale,a.memory_bytes,a.profile)




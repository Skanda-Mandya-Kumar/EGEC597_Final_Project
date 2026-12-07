"""Program and capture selected previously built images; resume completed sessions."""
import argparse,hashlib,json,os,subprocess,sys
from pathlib import Path
from experiment import HERE,WORKLOADS,MODES,latest_sessions,report

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port',default='COM10')
    parser.add_argument('--seconds',type=float,default=120)
    parser.add_argument('--vivado',type=Path,default=Path(r'C:\Xilinx\Vivado\2021.1\bin\vivado.bat'))
    parser.add_argument('--fresh',action='store_true',help='Do not skip already completed matching captures')
    parser.add_argument('--skip',action='append',default=[],metavar='WORKLOAD:MODE',help='Omit a combination, e.g. --skip embench:3')
    parser.add_argument('--dry-run',action='store_true',help='Check bitstreams and list the plan without programming')
    args=parser.parse_args()
    if args.seconds<120:parser.error('--seconds must be at least 120')
    allowed={f'{w}:{m}' for w in WORKLOADS for m in range(4)}
    if set(args.skip)-allowed:parser.error('Invalid --skip selection: '+', '.join(sorted(set(args.skip)-allowed)))
    selected=[(w,m) for w in WORKLOADS for m in range(4) if f'{w}:{m}' not in args.skip]
    if not selected:parser.error('No experiments selected.')
    missing=[f'{w}_m{m}.bit' for w,m in selected if not (HERE/'bitstreams'/f'{w}_m{m}.bit').exists()]
    if missing:parser.error('Build all images with build_all.tcl first. Missing: '+', '.join(missing))
    if not args.vivado.exists():parser.error('Vivado launcher not found; supply --vivado.')
    print(f'Selected {len(selected)} experiments; minimum recording time {len(selected)*args.seconds/60:.1f} minutes.',flush=True)
    if args.dry_run:
        for w,m in selected:print(f'{w}_m{m}.bit')
        return
    logs=HERE/'programming_logs';logs.mkdir(exist_ok=True)
    runtime_temp=HERE/'runtime_temp';runtime_temp.mkdir(exist_ok=True)
    programming_env={**os.environ,'TEMP':str(runtime_temp),'TMP':str(runtime_temp)}
    sessions={(s['workload'],s['mode']):s for s in latest_sessions(HERE)}
    for w in WORKLOADS:
        for mode in range(4):
            if (w,mode) not in selected:continue
            bit=HERE/'bitstreams'/f'{w}_m{mode}.bit'
            digest=hashlib.sha256(bit.read_bytes()).hexdigest();previous=sessions.get((w,mode),{})
            if not args.fresh and previous.get('complete') and previous.get('capture_seconds',0)>=args.seconds and previous.get('bitstream_sha256')==digest:
                print(f'Skipping completed {w}, mode {mode}.');continue
            print(f'Programming {w}, mode {mode} ({MODES[mode]})',flush=True)
            cmd=[str(args.vivado),'-mode','batch','-nojournal','-nolog','-source',str(HERE/'program_batch.tcl'),'-tclargs',w,str(mode)]
            with (logs/f'{w}_m{mode}.log').open('w') as log:
                result=subprocess.run(subprocess.list2cmdline(cmd),shell=True,cwd=args.vivado.parent,env=programming_env,stdout=log,stderr=subprocess.STDOUT)
            if result.returncode:raise SystemExit(f'Programming failed. See programming_logs/{w}_m{mode}.log. Close the GUI hardware target if it holds the device.')
            result=subprocess.run([sys.executable,str(HERE/'experiment.py'),'collect','--port',args.port,'--workload',w,'--mode',str(mode),'--seconds',str(args.seconds)],cwd=HERE)
            if result.returncode:raise SystemExit('Capture incomplete. Fix the reported issue and rerun this same command to resume.')
    report()
    print(f'All {len(selected)} selected sessions complete. Open Cache_Security_Comparison.xlsx.')
if __name__=='__main__':main()

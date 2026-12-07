"""Collect genuine PICO3 FPGA repeated-run sessions and rebuild the Excel comparison."""
import argparse,csv,hashlib,json,os,subprocess,sys,time
from datetime import datetime,timezone
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'outputs'/'uart'))
from capture_uart import parse_frame,HEADERS
WORKLOADS={'aes':'aes_like','coremark':'coremark','embench':'embench_crc32'}
MODES=['baseline','random','partition','adaptive']

def latest_sessions(folder):
    selected={}
    for f in sorted(folder.glob('sessions/*/session.json')):
        session=json.loads(f.read_text())
        key=(session['workload'],session['mode'])
        # An interrupted retry must not displace an earlier completed recording.
        old=selected.get(key)
        if old is None or session.get('complete') or not old.get('complete'):
            selected[key]=session
    return [selected[k] for k in sorted(selected)]

def report(folder=HERE):
    dataset={'sessions':latest_sessions(folder),'required_seconds':120,
             'workloads':WORKLOADS,'modes':MODES}
    (folder/'dataset.json').write_text(json.dumps(dataset,indent=2))
    runtime=json.loads((HERE/'runtime.json').read_text())
    result=subprocess.run([runtime['node'],str(HERE/'build_report.mjs'),str(folder)],cwd=HERE)
    if result.returncode:raise RuntimeError('Workbook generation failed. CSV and session JSON are retained.')

def summarize(rows,first_run):
    # Final snapshots of one run are retransmissions, not additional executions.
    finals={}
    for row in rows:
        if row['status']=='PASS' and row['run_id']>first_run:
            finals[row['run_id']]=row
    return [finals[k] for k in sorted(finals)]

def collect(args):
    import serial
    if args.seconds<120:raise ValueError('Each session must be at least 120 seconds.')
    stamp=datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
    dest=HERE/'sessions'/f'{args.workload}_m{args.mode}_{stamp}';dest.mkdir(parents=True)
    session={'workload':args.workload,'wire_workload':WORKLOADS[args.workload],
             'mode':args.mode,'mode_name':MODES[args.mode],'port':args.port,
             'requested_seconds':args.seconds,'started_utc':datetime.now(timezone.utc).isoformat(),
             'complete':False,'capture_seconds':0,'first_observed_run':None,
             'rows':[],'trials':[],'rejected_frames':0,'max_gap_seconds':0,
             'source_csv':str((dest/'frames.csv').relative_to(HERE)).replace('\\','/'),
             'settings':{'clock_hz':50000000,'sets':16,'ways':4,'line_bytes':16,
                         'policy':0,'partition_ways':2,'memory_latency':10,
                         'window':128,'miss_limit':64,'evict_limit':16,'quiet_windows':3,
                         'auto_repeat':True,'restored_memory':True},'error':None}
    bit=HERE/'bitstreams'/f'{args.workload}_m{args.mode}.bit'
    if bit.exists():session['bitstream_sha256']=hashlib.sha256(bit.read_bytes()).hexdigest()
    def save():
        temp=dest/'session.tmp';temp.write_text(json.dumps(session,indent=2));temp.replace(dest/'session.json')
    save(); first=None;last_time=None;last_seq=None;last_run=None;last_print=None
    print(f'Expecting {args.workload}, mode {args.mode} ({MODES[args.mode]}), 50 MHz, PICO3.')
    print('Automatic repeats must be enabled. Do not press CPU RESET during collection.')
    try:
        with serial.Serial(args.port,115200,timeout=1,rtscts=False,dsrdtr=False) as port, \
             (dest/'frames.csv').open('w',newline='',encoding='utf-8') as csvfile, \
             (dest/'uart.raw.txt').open('w',encoding='utf-8') as raw:
            writer=csv.DictWriter(csvfile,fieldnames=[*HEADERS,'host_elapsed_s','protocol'])
            writer.writeheader();csvfile.flush();opened=time.monotonic()
            while True:
                line=port.readline(2048);now=time.monotonic()
                if not line:
                    if now-(last_time if last_time is not None else opened)>10:
                        raise RuntimeError('No valid UART report for 10 seconds. Check bitstream, cable and COM port.')
                    continue
                raw.write(line.decode('ascii',errors='replace'));raw.flush()
                try:
                    text=line.decode('ascii');values=parse_frame(text)
                except (ValueError,UnicodeError):
                    session['rejected_frames']+=1
                    if now-(last_time if last_time is not None else opened)>10:
                        raise RuntimeError('Only invalid frames received for 10 seconds.')
                    continue
                if not text.startswith('PICO3,'):
                    raise RuntimeError('Old UART firmware. Rebuild/program the repeated-run PICO3 design first.')
                row=dict(zip(HEADERS,values))
                if row['workload']!=WORKLOADS[args.workload] or row['security_mode']!=args.mode:
                    raise RuntimeError(f'Wrong bitstream: FPGA reports {row["workload"]}, mode {row["security_mode"]}.')
                if row['clock_hz']!=50000000:raise RuntimeError('Clock does not match the 50 MHz experiment plan.')
                if last_seq is not None and (row['sequence']<=last_seq or row['run_id']<last_run):
                    raise RuntimeError('FPGA reset/sequence restart detected. Start a new uninterrupted capture.')
                if first is None:
                    first=now;session['first_observed_run']=row['run_id']
                    print('First valid frame received; starting the 120-second observation window.')
                if last_time is not None:session['max_gap_seconds']=max(session['max_gap_seconds'],now-last_time)
                last_time=now;last_seq=row['sequence'];last_run=row['run_id']
                row.update(host_elapsed_s=now-first,protocol='PICO3')
                writer.writerow(row);csvfile.flush();session['rows'].append(row)
                session['capture_seconds']=now-first
                session['trials']=summarize(session['rows'],session['first_observed_run'])
                save()
                if row['status'] in ('FAIL','TRAP'):raise RuntimeError(f'FPGA benchmark {row["status"]}; session excluded from comparison.')
                if row['status']=='PASS':
                    expected={0:(False,False),1:(True,False),2:(False,True)}.get(args.mode)
                    if expected is not None and (row['random_enabled'],row['partition_enabled'])!=expected:
                        raise RuntimeError('Observed defense flags do not match this fixed mode.')
                    if row['run_id']!=last_print:
                        last_print=row['run_id']
                        print(f'{now-first:6.1f}s run={last_run} PASS cycles={row["cycles"]} hits={row["hits"]} misses={row["misses"]}')
                if now-first>=args.seconds:
                    if len(session['trials'])<2:raise RuntimeError('Fewer than two new completed runs: AUTO_REPEAT may be disabled.')
                    if session['max_gap_seconds']>5:raise RuntimeError('UART coverage contains a gap over five seconds; repeat session.')
                    session['complete']=True;break
    except KeyboardInterrupt:session['error']='Interrupted before completion.'
    except (serial.SerialException,RuntimeError) as exc:session['error']=str(exc);print('Capture incomplete:',exc)
    finally:
        session['finished_utc']=datetime.now(timezone.utc).isoformat();save()
    print(f'{len(session["trials"])} unique completed runs over {session["capture_seconds"]:.1f} seconds. Complete={session["complete"]}')
    report()
    return 0 if session['complete'] else 1

def main():
    parser=argparse.ArgumentParser(description=__doc__);sub=parser.add_subparsers(dest='command',required=True)
    c=sub.add_parser('collect');c.add_argument('--port',default='COM10')
    c.add_argument('--workload',choices=WORKLOADS,required=True);c.add_argument('--mode',type=int,choices=range(4),required=True)
    c.add_argument('--seconds',type=float,default=120)
    sub.add_parser('report');sub.add_parser('ports')
    args=parser.parse_args()
    if args.command=='collect':return collect(args)
    if args.command=='report':report();return 0
    from serial.tools import list_ports
    for port in list_ports.comports():print(port.device,port.description)
    return 0
if __name__=='__main__':sys.exit(main())

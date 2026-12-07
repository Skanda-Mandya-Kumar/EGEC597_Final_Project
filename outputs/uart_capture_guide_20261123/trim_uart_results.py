"""Keep one final PASS row per benchmark execution in an uninterrupted UART CSV."""
import argparse,csv,hashlib,json
from pathlib import Path

def select_final_runs(rows,include_first=False):
    finals={};first_run=None;last_seq=None;last_run=None;configuration=None
    pass_rows=0;frames=0
    for line,row in enumerate(rows,2):
        frames+=1
        if row.get('status') in ('FAIL','TRAP'):
            raise ValueError(f'Line {line}: benchmark reported {row["status"]}; investigate before comparing results.')
        if row.get('run_id') in ('',None) or row.get('security_mode') in ('',None):
            raise ValueError(f'Line {line}: PICO3 run/configuration fields are required.')
        seq=int(row['sequence']);run=int(row['run_id'])
        identity=(row['workload'],int(row['security_mode']))
        if configuration is None:configuration=identity
        if identity!=configuration:
            raise ValueError('Mixed workload/security configurations. Use a separate capture file for each.')
        if last_seq is not None and (seq<=last_seq or run<last_run):
            raise ValueError('Sequence/run ID restarted. Split the recording into separate sessions or recapture.')
        last_seq,last_run=seq,run
        if first_run is None:first_run=run
        if row['status']!='PASS':continue
        if not include_first and run==first_run:continue
        if int(row['cycles'])<=0 or int(row['hits'])+int(row['misses'])<=0:
            raise ValueError('PASS row has no measured execution/cache activity.')
        pass_rows+=1
        finals[run]=row  # Later PASS snapshots replace earlier ones from this same execution.
    return [finals[k]for k in sorted(finals)],{'frames_read':frames,'first_observed_run':first_run,
        'first_observed_run_included':include_first,'repeated_pass_snapshots_removed':pass_rows-len(finals)}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    parser.add_argument('--policy',required=True,choices=['LRU','FIFO','LIFO','Random'],help='Actual programmed POLICY; host metadata, not transmitted by PICO3.')
    parser.add_argument('--output',type=Path)
    parser.add_argument('--include-first',action='store_true',help='Include the first observed run, e.g. an intentional single-run capture.')
    args=parser.parse_args();source=args.source.resolve()
    output=(args.output or source.with_name(source.stem+'_important.csv')).resolve()
    if source==output:parser.error('Choose a new output file; the original capture is preserved.')
    try:
        with source.open(newline='',encoding='utf-8-sig')as f:rows,info=select_final_runs(csv.DictReader(f),args.include_first)
    except (ValueError,KeyError,OSError)as error:parser.error(str(error))
    if not rows:parser.error('No new completed runs remain. Enable AUTO_REPEAT and record longer, or use --include-first for an intentional single-run capture.')
    columns=['workload','replacement_policy','security_mode','run_id','cycles','hits','misses','hit_rate_percent',
        'evictions','writebacks','cache_stall_cycles','stall_percent','elapsed_ms','security_transitions',
        'partition_flushes','flush_writeback_lines','source_sequence']
    cleaned=[]
    for row in rows:
        hits=int(row['hits']);misses=int(row['misses']);cycles=int(row['cycles']);hz=int(row['clock_hz']);stalls=int(row['cache_stall_cycles'])
        if hz<=0:parser.error('Invalid clock frequency.')
        out={k:row[k]for k in ['workload','security_mode','run_id','cycles','hits','misses','evictions','writebacks','cache_stall_cycles','security_transitions','partition_flushes','flush_writeback_lines']}
        out.update(replacement_policy=args.policy,hit_rate_percent=100*hits/(hits+misses),stall_percent=100*stalls/cycles,
            elapsed_ms=1000*cycles/hz,source_sequence=row['sequence']);cleaned.append(out)
    output.parent.mkdir(parents=True,exist_ok=True)
    with output.open('w',newline='',encoding='utf-8')as f:
        writer=csv.DictWriter(f,fieldnames=columns);writer.writeheader();writer.writerows(cleaned)
    info.update(completed_runs=len(rows),source=str(source),source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
        replacement_policy=args.policy,policy_note='Host-supplied label; PICO3 does not transmit replacement policy ID.')
    output.with_suffix('.meta.json').write_text(json.dumps(info,indent=2),encoding='utf-8')
    print(f'Saved {len(rows)} distinct completed runs to {output}')
    print('Original capture unchanged. Open the important CSV in Excel.')
if __name__=='__main__':main()

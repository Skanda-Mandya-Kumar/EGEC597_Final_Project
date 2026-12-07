"""Aggregate only stable intervals for Excel; preserve all raw CSVs."""
from pathlib import Path
import json,copy
HERE=Path(__file__).resolve().parent
original=json.loads((HERE/'results.json').read_text());d=copy.deepcopy(original)
summable=['elapsed_cycles','hits','misses','evictions','writebacks','stalls','transitions','flushes','flush_writebacks']
for w in ['coremark','embench_crc32']:
    adaptive=next(r for r in original['runs']if r['workload']==w and r['config']==3)
    groups=[];current=[]
    def stable(r):return r['mode_start']==0 and r['mode_end']==0 and r['transitions']==0 and r['flushes']==0 and r['phase']not in [2,4]
    for i,r in enumerate(adaptive['rows']):
        limit=32 if r['phase']==3 else 4
        if current and (not stable(r) or not stable(adaptive['rows'][current[0]]) or r['phase']!=adaptive['rows'][current[0]]['phase'] or len(current)>=limit):
            groups.append(current);current=[]
        current.append(i)
        if not stable(r):groups.append(current);current=[]
    if current:groups.append(current)
    for run in [x for x in d['runs']if x['workload']==w]:
        rows=run['rows'];prepared=[]
        for n,indices in enumerate(groups,1):
            first=rows[indices[0]];last=rows[indices[-1]];out=dict(last)
            out.update(interval=n,mode_start=first['mode_start'],raw_interval_first=first['interval'],raw_interval_last=last['interval'])
            for key in summable:out[key]=sum(rows[i][key]for i in indices)
            prepared.append(out)
        for key in summable:assert sum(x[key]for x in prepared)==sum(x[key]for x in rows)
        run['rows']=prepared
    print(w,'original',len(adaptive['rows']),'display',len(groups))
d['display_aggregation']='Stable benchmark intervals combine up to 32 original 128-request records. Stable warmup/final recovery combine up to four. Every pressure or mode-changing interval remains separate. All raw records are in the CSV archive.'
(HERE/'results_display.json').write_text(json.dumps(d))

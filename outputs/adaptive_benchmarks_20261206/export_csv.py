"""Export the same timeline fields as the comparison workbook."""
from pathlib import Path
import csv,json,zipfile
HERE=Path(__file__).resolve().parent
d=json.loads((HERE/'results.json').read_text())
policies=['Normal','Alert','Hardened','Adaptive']
headers=['Interval','Activity','Mode start','Mode end','Hits','Misses','Accesses','Hit rate','Miss rate','Stall cycles','Evictions','Regular writebacks','Flush writebacks','Transitions','Partition applied','Pressure threshold met','Mode code','Source row','Normal','Alert','Hardened','Adaptive','Elapsed cycles']
for workload in ['coremark','embench_crc32']:
    runs=[r for r in d['runs']if r['workload']==workload]
    by_config={r['config']:{x['interval']:x for x in r['rows']}for r in runs}
    source_row=2  # Line in raw/<workload>_3/intervals.csv, including its header.
    with (HERE/f'{workload}_adaptive_timeline.csv').open('w',newline='',encoding='utf-8-sig')as f:
        writer=csv.writer(f);writer.writerow(headers)
        for i,r in enumerate(by_config[3].values()):
            n=r['hits']+r['misses']
            writer.writerow([r['interval'],d['phases'][str(r['phase'])],policies[r['mode_start']],policies[r['mode_end']],r['hits'],r['misses'],n,
                r['hits']/n,r['misses']/n,r['stalls'],r['evictions'],r['writebacks']-r['flush_writebacks'],r['flush_writebacks'],r['transitions'],r['partition'],
                int(n==128 and r['misses']>=64 and r['evictions']>=16),r['mode_end'],source_row+i,
                *[by_config[p][r['interval']]['misses']/(by_config[p][r['interval']]['hits']+by_config[p][r['interval']]['misses'])for p in range(4)],r['elapsed_cycles']])
    adaptive=next(r for r in runs if r['config']==3)
    assert sum(x['hits']for x in adaptive['rows'])==adaptive['summary']['hits']
    assert {x['mode']for x in adaptive['mode_stats']if x['hits']+x['misses']>0}=={0,1,2}
    print(workload,'rows',len(adaptive['rows']),'transitions',adaptive['summary']['transitions'],'final level',adaptive['rows'][-1]['mode_end'])
columns=['workload','policy','cycles','hits','misses','accesses','evictions','writebacks','stalls','transitions','flushes','flush_writebacks','hit_rate','miss_rate','elapsed_ms','cycle_overhead_vs_normal']
with (HERE/'comparison.csv').open('w',newline='',encoding='utf-8-sig')as f:
    writer=csv.DictWriter(f,fieldnames=columns);writer.writeheader()
    for run in d['runs']:
        s=run['summary'];normal=next(x for x in d['runs']if x['workload']==run['workload']and x['config']==0)['summary']
        writer.writerow({**{k:s[k]for k in columns if k in s},'workload':run['workload'],'policy':run['policy'],
            'hit_rate':s['hits']/s['accesses'],'miss_rate':s['misses']/s['accesses'],'elapsed_ms':s['cycles']/50000,
            'cycle_overhead_vs_normal':s['cycles']/normal['cycles']-1})
readme='''COREMARK AND EMBENCH ADAPTIVE CACHE DATA

The benchmark kernels execute on PicoRV32 RTL, with CPU-executed pressure and
quiet recovery hooks inside the measured interval. These are instrumented
experiments. Both kernels pass their existing correctness checks.

Each workload has an Adaptive timeline CSV with the previous interval fields.
Rates in CSV files are fractions: 0.95 means 95 percent. Summary timing includes
the pressure and recovery code. The clock is 50 MHz.

The CSV Source row points to the corresponding line of
raw/<workload>_3/intervals.csv. In Excel, Source row points to All Intervals.
Excel combines stable intervals for readability. Its First raw interval and
Last raw interval columns map each display group to the full CSV records.

Both Adaptive runs have eight mode transitions and four measured partition
changes, and finish in Normal with partitioning disabled. The 128-request
display intervals and the monitor lookup windows can be offset. The display
threshold flag is an interval pressure indicator, not a substitute for the
exact transitions.csv records. The last interval can contain fewer requests.

comparison.csv contains all four security configurations for both workloads.
raw folders retain every interval and transition record from each configuration.
The fixed-mode monitor level register remains zero; the prepared timeline
labels identify the forced replacement and partition policy for those modes.

Total writebacks already includes partition-flush writebacks. Regular
writebacks equals total minus flush. Startup partition allocation is excluded
from measured flush totals. Timing uses independent CPU cycle counts, so the
previous common elapsed cycles field is named Elapsed cycles here.

Each configuration receives the same firmware for that workload. Source hashes
and compiled Verilog hashes are recorded in results.json beside this archive.
No rows are randomly perturbed to create variation. The pressure traffic and
the cache state determine the changing counters. These counters demonstrate
response and recovery, and do not establish attack prevention.
'''
(HERE/'DATA_README.txt').write_text(readme,encoding='utf-8')
with zipfile.ZipFile(HERE/'CoreMark_Embench_Adaptive_CSV.zip','w',zipfile.ZIP_DEFLATED)as archive:
    for name in ['coremark_adaptive_timeline.csv','embench_crc32_adaptive_timeline.csv','comparison.csv','DATA_README.txt','validation.json']:
        if (HERE/name).exists():archive.write(HERE/name,name)
    for run in d['runs']:
        folder=Path(run['source'])
        for name in ['intervals.csv','transitions.csv','mode_stats.csv','summary.csv']:
            archive.write(folder/name,'raw/'+folder.name+'/'+name)
print('Saved CSV archive with all raw records')

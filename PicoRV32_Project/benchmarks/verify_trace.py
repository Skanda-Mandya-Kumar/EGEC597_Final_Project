"""Independent software LRU replay to audit a validated default-policy RTL run."""
import argparse,csv,json
from pathlib import Path
from collections import OrderedDict
def verify(path):
    config=json.loads((path/'manifest.json').read_text())
    if config['status']!='passed' or config['policy']!=0:raise ValueError('Requires validated LRU run')
    with (path/'metrics.csv').open() as f:measured=dict(list(csv.reader(f))[1:])
    sets=config['sets'];ways=config['ways'];line=config['line_bytes'];memory=config['memory_bytes']
    cache=[OrderedDict() for _ in range(sets)];fa=OrderedDict();seen=set()
    totals={k:0 for k in ['accesses','hits','misses','evictions','dirty_evictions','clean_evictions','compulsory_misses','reference_conflict_misses','reference_capacity_misses','instruction_hits','instruction_misses','data_hits','data_misses']}
    with (path/'memory_transactions.csv').open() as f:
        for row in csv.DictReader(f):
            address=int(row['address_hex'],16)
            if address>=memory:continue
            block=address//line;entries=cache[block%sets];hit=block in entries
            timed=row['measured']=='1';write=int(row['write_strobes_hex'],16)!=0
            kind='instruction' if row['instruction']=='1' else 'data'
            if timed:
                totals['accesses']+=1;totals['hits' if hit else 'misses']+=1
                totals[kind+('_hits' if hit else '_misses')]+=1
            if hit:dirty=entries.pop(block)
            else:
                dirty=False
                if timed:totals['compulsory_misses' if block not in seen else 'reference_conflict_misses' if block in fa else 'reference_capacity_misses']+=1
                if len(entries)==ways:
                    old,was_dirty=entries.popitem(last=False)
                    if timed:totals['evictions']+=1;totals['dirty_evictions' if was_dirty else 'clean_evictions']+=1
            entries[block]=dirty or write
            seen.add(block)
            if block in fa:fa.move_to_end(block)
            else:
                if len(fa)==sets*ways:fa.popitem(last=False)
                fa[block]=True
    differences={k:{'RTL':int(measured[k]),'software':v} for k,v in totals.items() if int(measured[k])!=v}
    report={'independent_lru_trace_replay_pass':not differences,'counters':totals,'differences':differences}
    (path/'trace_audit.json').write_text(json.dumps(report,indent=2))
    if differences:raise RuntimeError(differences)
    print('Independent LRU replay PASS:',path)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('run_directory',type=Path);a=p.parse_args();verify(a.run_directory)

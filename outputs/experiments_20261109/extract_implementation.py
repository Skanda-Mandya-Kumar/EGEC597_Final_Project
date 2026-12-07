"""Extract the exported per-run Vivado reports without substituting other runs."""
from pathlib import Path
import csv,hashlib,json,re,shutil
HERE=Path(__file__).resolve().parent
OUT=HERE/'implementation_results';OUT.mkdir(exist_ok=True)
REPORTS=HERE/'reports'
KEYS=['wns_ns','tns_ns','setup_failing','setup_endpoints','whs_ns','ths_ns','hold_failing',
      'hold_endpoints','wpws_ns','tpws_ns','pulse_failing','pulse_endpoints']
RESOURCE_NAMES={'luts':'Slice LUTs','logic_luts':'LUT as Logic','memory_luts':'LUT as Memory',
 'distributed_luts':'LUT as Distributed RAM','registers':'Slice Registers','flip_flops':'Register as Flip Flop',
 'latches':'Register as Latch','slices':'Slice','bram_tiles':'Block RAM Tile','ramb36':'RAMB36/FIFO',
 'ramb18':'RAMB18','dsps':'DSPs','io':'Bonded IOB','bufg':'BUFGCTRL','mmcm':'MMCME2_ADV','pll':'PLLE2_ADV'}
def metadata(text):
 result={}
 for k in ['Tool Version','Date','Design','Device','Design State']:
  m=re.search(r'^\|\s*'+re.escape(k)+r'\s*:\s*(.*?)\s*\|?$',text,re.M)
  result[k]=m.group(1).rstrip('|').strip() if m else None
 return result
def number(value):
 try:return float(value.replace(',',''))
 except ValueError:return None
def utilization(text):
 rows={}
 for line in text.splitlines():
  if not line.startswith('|'):continue
  cells=[x.strip()for x in line.split('|')[1:-1]]
  if len(cells)<6:continue
  name=cells[0].rstrip('*').strip()
  if name not in rows and number(cells[1]) is not None:
   rows[name]={'used':number(cells[1]),'capacity':number(cells[4]),'percent':number(cells[5])}
 return {k:rows.get(name)for k,name in RESOURCE_NAMES.items()}
def timing(text):
 chunk=text.split('| Design Timing Summary',1)[1].split('| Clock Summary',1)[0]
 values=next((line.split() for line in chunk.splitlines()if re.match(r'^\s*[-+]?\d+\.\d+',line)),None)
 if values is None or len(values)!=12:raise ValueError('Timing summary is missing or has unexpected columns')
 result={k:float(v) if k.endswith('_ns')else int(v)for k,v in zip(KEYS,values)}
 clocks=[]
 for m in re.finditer(r'^\s*(\S+)\s+\{[^}]+\}\s+([\d.]+)\s+([\d.]+)\s*$',text,re.M):
  clocks.append({'name':m[1],'period_ns':float(m[2]),'mhz':float(m[3])})
 result['clocks']=clocks
 core=next((c for c in clocks if c['name'].startswith('clk_out1')),None)
 if core is None:raise ValueError('CPU generated clock not found')
 result.update(clock_mhz=core['mhz'],period_ns=core['period_ns'])
 result['met']=all(result[k]>=0 for k in ['wns_ns','whs_ns','wpws_ns']) and all(result[k]==0 for k in ['setup_failing','hold_failing','pulse_failing'])
 if ('All user specified timing constraints are met.'in text)!=result['met']:raise ValueError('Timing status disagrees with numeric summary')
 def first(pattern):
  m=re.search(pattern,text,re.M);return m[1].strip()if m else None
 result['critical_source']=first(r'^\s*Source:\s*(.+)$')
 result['critical_destination']=first(r'^\s*Destination:\s*(.+)$')
 m=re.search(r'Data Path Delay:\s*([\d.]+)ns\s*\(logic\s+([\d.]+)ns[^\n]*route\s+([\d.]+)ns',text)
 if m:result.update(path_delay_ns=float(m[1]),logic_delay_ns=float(m[2]),route_delay_ns=float(m[3]))
 m=re.search(r'Logic Levels:\s*(\d+)',text);result['logic_levels']=int(m[1])if m else None
 for label,key in [('no_clock','unclocked'),('unconstrained_internal_endpoints','unconstrained_internal')]:
  m=re.search(r'checking '+label+r' \((\d+)\)',text);result[key]=int(m[1])if m else None
 for pattern,key in [(r'(\d+) input port[s]? with no input delay but user has a false path','false_path_inputs'),
                     (r'(\d+) ports with no output delay but user has a false path','false_path_outputs')]:
  m=re.search(pattern,text);result[key]=int(m[1])if m else None
 return result
def drc(text):
 rules=[]
 for line in text.splitlines():
  cells=[x.strip()for x in line.split('|')[1:-1]]
  if len(cells)==4 and re.fullmatch(r'\d+',cells[3]):
   rules.append(dict(rule=cells[0],severity=cells[1],description=cells[2],count=int(cells[3])))
 return {'rules':rules,'errors':sum(r['count']for r in rules if 'error'in r['severity'].lower()),
         'warnings':sum(r['count']for r in rules if 'warning'in r['severity'].lower())}
records=[]
for workload in ['aes','coremark','embench']:
 for mode in range(4):
  name=f'{workload}_m{mode}'
  record={'id':name,'workload':workload,'mode':mode,'sources':{},'metadata':{},'timing':None,'routed':None,'synthesis':None,'drc':None}
  dest=OUT/'original_reports'/name;dest.mkdir(parents=True,exist_ok=True)
  for kind,suffix in [('timing','timing'),('routed','utilization'),('synthesis','synth_utilization'),('drc','drc')]:
   f=REPORTS/f'{name}_{suffix}.rpt'
   if not f.exists():continue
   raw=f.read_bytes();text=raw.decode(errors='replace');shutil.copy2(f,dest/f.name)
   record['sources'][kind]={'file':f.name,'sha256':hashlib.sha256(raw).hexdigest()}
   record['metadata'][kind]=metadata(text)
   record[kind]=timing(text)if kind=='timing'else drc(text)if kind=='drc'else utilization(text)
  record['implemented']=all(record[k]is not None for k in ['timing','routed','drc'])
  record['state']='Routed'if record['implemented']else'Synthesis only'
  if record['implemented']:
   assert record['metadata']['routed']['Design State']=='Routed',name
   assert record['routed']['luts']and record['routed']['bram_tiles'],name
  records.append(record)
(OUT/'implementation_data.json').write_text(json.dumps({'runs':records},indent=2))
fields=['run','state','timing_status','clock_mhz','period_ns',*KEYS,'path_delay_ns','logic_delay_ns','route_delay_ns','logic_levels',
        'critical_source','critical_destination','unclocked','unconstrained_internal','false_path_inputs','false_path_outputs',
        *RESOURCE_NAMES,'drc_errors','drc_warnings']
with (OUT/'implementation_comparison.csv').open('w',newline='')as f:
 writer=csv.DictWriter(f,fieldnames=fields);writer.writeheader()
 for r in records:
  row=dict(run=r['id'],state=r['state'],timing_status=('PASS'if r['timing']['met']else'FAIL')if r['timing']else'Unavailable')
  row.update({k:v for k,v in (r['timing']or{}).items()if k in fields})
  row.update({k:(r['routed'][k]['used']if r['routed']and r['routed'][k]else None)for k in RESOURCE_NAMES})
  row.update(drc_errors=r['drc']['errors']if r['drc']else None,drc_warnings=r['drc']['warnings']if r['drc']else None)
  writer.writerow(row)
print(f'Extracted {sum(r["implemented"]for r in records)} routed runs and {sum(not r["implemented"]for r in records)} synthesis-only run.')
for r in records:
 if r['timing']:print(r['id'],'WNS',r['timing']['wns_ns'],'WHS',r['timing']['whs_ns'],'LUT',r['routed']['luts']['used'])

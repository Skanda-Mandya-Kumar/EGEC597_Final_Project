from pathlib import Path
import json,csv,zipfile,xml.etree.ElementTree as ET,ast,hashlib
ROOT=Path(__file__).resolve().parents[2]
OUT=Path(__file__).resolve().parent
EXP=ROOT/'outputs/experiments_20261109'
SIM=ROOT/'outputs/adaptive_scenarios_20261121/run_20261122T024343_812766Z'
BOARD=ROOT/'outputs/adaptive_scenarios_20261121/board_reports'
NS={'m':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
def read_xlsx(path):
 with zipfile.ZipFile(path) as z:
  strings=[]
  if 'xl/sharedStrings.xml' in z.namelist():
   strings=[''.join(s.itertext()) for s in ET.fromstring(z.read('xl/sharedStrings.xml'))]
  rels={r.attrib['Id']:r.attrib['Target'] for r in ET.fromstring(z.read('xl/_rels/workbook.xml.rels'))}
  result={}
  for s in ET.fromstring(z.read('xl/workbook.xml')).find('m:sheets',NS):
   target=rels[s.attrib['{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id']]
   name=target.lstrip('/') if target.startswith('/') else 'xl/'+target
   rows=[]
   for row in ET.fromstring(z.read(name)).findall('.//m:sheetData/m:row',NS):
    vals={}
    for c in row:
     v=c.find('m:v',NS);t=c.attrib.get('t');value=v.text if v is not None else None
     if t=='s' and value is not None:value=strings[int(value)]
     elif t=='inlineStr':value=''.join(c.find('m:is',NS).itertext())
     elif value is not None and t not in ('str','e'):
      try:value=float(value);value=int(value) if value.is_integer() else value
      except ValueError:pass
     if value is not None:vals[c.attrib['r']]=value
    if vals:rows.append(vals)
   result[s.attrib['name']]=rows
  return result

# Reuse parser definitions without executing its historical report-writing loop.
code=(EXP/'extract_implementation.py').read_text();tree=ast.parse(code)
nodes=[n for n in tree.body if isinstance(n,(ast.Import,ast.ImportFrom,ast.FunctionDef)) or isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id in ('KEYS','RESOURCE_NAMES') for t in n.targets)]
env={};exec(compile(ast.Module(body=nodes,type_ignores=[]),'<report definitions>','exec'),env)
prior=json.loads((EXP/'implementation_results/implementation_data.json').read_text())['runs']
new={'id':'adaptive_demo','workload':'hardware_traffic','mode':3,'state':'Fully Routed','implemented':True,
 'timing':env['timing']((BOARD/'timing.rpt').read_text()),'routed':env['utilization']((BOARD/'utilization.rpt').read_text()),
 'drc':env['drc']((BOARD/'drc.rpt').read_text()),'metadata':{'routed':env['metadata']((BOARD/'utilization.rpt').read_text())},
 'synthesis':None,'sources':{'timing':str(BOARD/'timing.rpt'),'routed':str(BOARD/'utilization.rpt'),'drc':str(BOARD/'drc.rpt')}}
sessions=json.loads((EXP/'dataset.json').read_text())['sessions']
print('Session keys:',list(sessions[0]));print('Trial example:',sessions[0].get('trials',[{}])[0])
workbooks={}
for p in [EXP/'Cache_Security_Comparison.xlsx',EXP/'implementation_results/Implementation_Comparison.xlsx']:
 workbooks[str(p)]=read_xlsx(p)
 print(p.name,[(k,len(v)) for k,v in workbooks[str(p)].items()])
 print('Main sheet sample:',list(workbooks[str(p)].values())[0][:10])
def typed_csv(path):
 rows=list(csv.DictReader(path.open()))
 for r in rows:
  for k,v in r.items():
   if v=='':r[k]=None
   else:
    try:r[k]=int(v)
    except ValueError:
     try:r[k]=float(v)
     except ValueError:pass
 return rows
scenarios=typed_csv(SIM/'scenario_comparison.csv');windows=[];transitions=[]
for s in scenarios:
 folder=SIM/s['folder'];s['source']=str(folder/'summary.csv')
 for r in typed_csv(folder/'windows.csv'):windows.append({'scenario':s['scenario'],'seed':s['seed'],**r})
 states=typed_csv(folder/'states.csv');previous=None
 for r in states:
  marker=(r.get('level'),r.get('partition'))
  # Header variants are preserved in source rather than inventing a state.
  marker=(r.get('level',r.get('security_level')),r.get('partition_actual'))
  if marker!=previous:transitions.append({'scenario':s['scenario'],'seed':s['seed'],**r});previous=marker
payload={'prior_implementation':prior,'new_implementation':new,'sessions':sessions,'previous_workbooks':workbooks,
 'scenarios':scenarios,'windows':windows,'transitions':transitions,'resource_keys':env['RESOURCE_NAMES'],
 'physical_demo_captures':[],'sources':{'simulation_run':str(SIM),'board_reports':str(BOARD),'previous_cache':str(EXP/'Cache_Security_Comparison.xlsx'),'previous_implementation':str(EXP/'implementation_results/Implementation_Comparison.xlsx')}}
(OUT/'data.json').write_text(json.dumps(payload,indent=2))
print('Sessions',len(sessions),'scenario summaries',len(scenarios),'windows',len(windows),'transitions',len(transitions))
print('State header',list(states[0]))

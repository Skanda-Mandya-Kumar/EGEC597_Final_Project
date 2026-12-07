import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {createRequire} from 'node:module';
const req=createRequire('C:/Program Files/WindowsApps/OpenAI.CodexPrimaryRuntime.v26-1119-907-0_26.1119.907.0_x64__3k8sg7r9htsxt/dependencies/node/anchor.cjs');
const {Workbook,SpreadsheetFile}=await import(pathToFileURL(req.resolve('@oai/artifact-tool')).href);
const OUT=path.dirname(fileURLToPath(import.meta.url));
const bench=JSON.parse(await fs.readFile(path.join(OUT,'level_runs/results.json'),'utf8'));
const pressure=JSON.parse(await fs.readFile(path.join(OUT,'level_traces/results.json'),'utf8'));
const previous=JSON.parse(await fs.readFile(path.join(OUT,'data.json'),'utf8'));
const wb=Workbook.create();
const sheets=Object.fromEntries(['Hits and Misses','Pressure Tests','Measurements','Method'].map(n=>[n,wb.worksheets.add(n)]));
const policies=['Normal','Alert','Hardened','Adaptive'];
const workloads=[['aes_like','AES'],['coremark','CoreMark'],['embench_crc32','Embench']];
const cases=[['normal_locality','Locality'],['sustained_then_quiet','Pressure then recovery'],['sustained_then_idle','Pressure then idle']];
function col(n){let s='';for(n++;n;n=Math.floor((n-1)/26))s=String.fromCharCode(65+(n-1)%26)+s;return s;}
function style(s,rows,columns){s.showGridLines=false;const r=s.getRange(`A1:${col(columns-1)}${rows}`);r.format.font={name:'Arial',size:10,color:'#22334A'};r.format.columnWidth=20;r.format.rowHeight=24;r.format.verticalAlignment='center';s.getRange(`A1:A${rows}`).format.columnWidth=31;}
function heading(s,range){s.getRange(range).format={fill:'#273E61',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},rowHeight:32,wrapText:true,horizontalAlignment:'center',verticalAlignment:'center'};}
function title(s,text,end='E'){s.getRange(`A2:${end}2`).merge();s.getRange('A2').values=[[text]];s.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#273E61'};}
function formula(s,cell,text,format='#,##0'){s.getRange(cell).formulas=[[text]];s.getRange(cell).setNumberFormat(format);s.getRange(cell).format.horizontalAlignment='right';}
const measurements=[];
for(const r of bench.rows)measurements.push({...r,group:'Workload',case_name:r.workload,seed:'n.a.',accesses:r.hits+r.misses});
for(const r of pressure.rows)measurements.push({...r,group:'Pressure test',case_name:r.scenario,cycles:'n.a.',checksum_hex:'n.a.'});
const keys=['group','case_name','policy','seed','accesses','hits','misses','evictions','writebacks','stalls','cycles','transitions','flushes','max_level','final_level','checksum_hex','source'];
const raw=sheets.Measurements;style(raw,measurements.length+8,keys.length);title(raw,'Individual cache measurements','H');
raw.getRange('A6:Q6').values=[['Group','Workload / traffic','Cache policy','Seed','Accesses','Hits','Misses','Evictions','Writebacks','Stall cycles','Clock cycles','Transitions','Partition flushes','Max adaptive level','Final adaptive level','Checksum','Source file']];heading(raw,'A6:Q6');
raw.getRange(`A7:Q${measurements.length+6}`).values=measurements.map(r=>keys.map(k=>r.config!==3&&['max_level','final_level'].includes(k)?null:r[k]==='n.a.'?null:r[k]??null));
raw.getRange(`D7:O${measurements.length+6}`).setNumberFormat('#,##0');raw.getRange(`D7:O${measurements.length+6}`).format.horizontalAlignment='right';
raw.getRange(`B1:B${measurements.length+8}`).format.columnWidth=31;raw.tables.add(`A6:Q${measurements.length+6}`,true,'CacheMeasurements');raw.freezePanes.freezeRows(6);raw.freezePanes.freezeColumns(3);
const rowFor=r=>measurements.indexOf(r)+7;
const main=sheets['Hits and Misses'];style(main,63,15);title(main,'Cache hits and misses','E');main.tabColor='#273E61';
main.getRange('A4:E4').merge();main.getRange('A4').values=[['Same firmware and cache geometry for each four-policy comparison.']];
const metricRows=[['Accesses','E'],['Hits','F'],['Misses','G'],['Hit rate',null],['Miss rate',null],['Evictions','H'],['Writebacks','I'],['Stall cycles','J'],['Clock cycles','K'],['Stall / clock cycles',null],['Runtime change vs Normal',null],['Security transitions','L'],['Extra misses vs Normal',null],['Extra stall cycles vs Normal',null]];
for(let wi=0;wi<workloads.length;wi++){
 const [key,label]=workloads[wi],start=6+wi*16;
 main.getRange(`A${start}:E${start}`).values=[[label,...policies]];heading(main,`A${start}:E${start}`);
 metricRows.forEach(([name],i)=>main.getRange(`A${start+i+1}`).values=[[name]]);
 for(let pi=0;pi<4;pi++){
  const record=measurements.find(r=>r.group==='Workload'&&r.case_name===key&&r.config===pi);const rr=rowFor(record),c=col(pi+1);
  metricRows.forEach(([,src],i)=>{if(src)formula(main,`${c}${start+i+1}`,`='Measurements'!${src}${rr}`);});
  formula(main,`${c}${start+4}`,`=${c}${start+2}/${c}${start+1}`,'0.00%');
  formula(main,`${c}${start+5}`,`=${c}${start+3}/${c}${start+1}`,'0.00%');
  formula(main,`${c}${start+10}`,`=${c}${start+8}/${c}${start+9}`,'0.00%');
  formula(main,`${c}${start+11}`,`=${c}${start+9}/$B${start+9}-1`,'+0.00%;-0.00%;0.00%');
  formula(main,`${c}${start+13}`,`=${c}${start+3}-$B${start+3}`,'+#,##0;-#,##0;0');
  formula(main,`${c}${start+14}`,`=${c}${start+8}-$B${start+8}`,'+#,##0;-#,##0;0');
 }
}
// Chart uses the finished miss-count outputs rather than independent values.
main.getRange('G27:K27').values=[['Workload',...policies]];heading(main,'G27:K27');
workloads.forEach(([,label],i)=>{const r=28+i;main.getRange(`G${r}`).values=[[label]];for(let p=0;p<4;p++)formula(main,`${col(7+p)}${r}`,`=${col(1+p)}${9+i*16}`);});
const chart=main.charts.add('bar',main.getRange('G27:K30'));chart.title='Misses by workload';chart.titleTextStyle.typeface='Arial';chart.titleTextStyle.fontSize=12;chart.setPosition('G6','O23');chart.legend={position:'bottom',textStyle:{typeface:'Arial',fontSize:10}};chart.xAxis={axisType:'textAxis',textStyle:{typeface:'Arial',fontSize:10}};chart.yAxis={numberFormatCode:'#,##0',numberFormatSourceLinked:false,textStyle:{typeface:'Arial',fontSize:10}};
['#879AB1','#377DC0','#9A6ABA','#D18138'].forEach((color,i)=>chart.series.items[i].fill=color);
main.getRange('G33:O33').merge();main.getRange('G33').values=[['Policy definitions']];main.getRange('G33').format.font.bold=true;
for(let i=0;i<4;i++){main.getRange(`G${35+i}:O${35+i}`).merge();main.getRange(`G${35+i}`).values=[[`${policies[i]}: ${bench.policies[policies[i]]}`]];}
main.getRange('G41:O41').merge();main.getRange('G41').values=[['Pressure Tests compares the same access sequences across all four policies.']];
main.getRange('G43:O43').merge();main.getRange('G43').values=[['Adaptive is automatic. It can remain Normal when a workload does not cross the thresholds.']];

const ps=sheets['Pressure Tests'];style(ps,26,12);title(ps,'Hits and misses under cache pressure','J');
ps.getRange('A4:J4').merge();ps.getRange('A4').values=[['Totals across three matched traces per condition. Each policy receives exactly the same accesses.']];
ps.getRange('A6:L6').values=[['Traffic condition','Cache policy','Accesses','Hits','Misses','Hit rate','Miss rate','Evictions','Writebacks','Stall cycles','Transitions','Recovered traces']];heading(ps,'A6:L6');
for(let ci=0;ci<cases.length;ci++)for(let pi=0;pi<4;pi++){
 const [key,label]=cases[ci],r=7+ci*4+pi;ps.getRange(`A${r}:B${r}`).values=[[label,policies[pi]]];
 const records=measurements.filter(x=>x.group==='Pressure test'&&x.case_name===key&&x.config===pi);
 for(const [dst,src]of [['C','E'],['D','F'],['E','G'],['H','H'],['I','I'],['J','J'],['K','L']])formula(ps,`${dst}${r}`,`=SUM(${records.map(x=>`'Measurements'!${src}${rowFor(x)}`).join(',')})`);
 formula(ps,`F${r}`,`=D${r}/C${r}`,'0.00%');formula(ps,`G${r}`,`=E${r}/C${r}`,'0.00%');
 if(pi===3)ps.getRange(`L${r}`).values=[[records.filter(x=>x.final_level===0).length]];
}
ps.tables.add('A6:L18',true,'PressureComparison');ps.freezePanes.freezeRows(6);ps.freezePanes.freezeColumns(2);
ps.getRange('A21:L21').merge();ps.getRange('A21').values=[['Recovered traces counts Adaptive runs that finished back in Normal. Fixed policies do not change level.']];
const method=sheets.Method;style(method,27,12);title(method,'Collection and comparison notes','H');
const notes=[
 ['Collection','Icarus Verilog RTL execution of PicoRV32 benchmark firmware and matched native-cache trace replay.'],
 ['Workloads','Existing AES workalike, CoreMark and Embench CRC32 firmware images; the same image is used for all four policies.'],
 ['Geometry','16 sets, 4 ways, 16-byte lines: 1024 bytes total; fixed 10-cycle backing-memory model.'],
 ['Clock','50 MHz for clock-cycle conversions.'],
 ['Normal','Fixed LRU replacement with four eligible ways.'],
 ['Alert','Fixed random replacement with four eligible ways.'],
 ['Hardened','Fixed random replacement plus two ways per address domain. The previous Partition configuration used LRU and is different.'],
 ['Adaptive','Normal -> Alert -> Hardened based on pressure; quiet activity reduces protection one level at a time.'],
 ['Thresholds','128 lookups per window; suspicious iff misses >=64 AND evictions >=16. Three quiet windows lower one level.'],
 ['Firmware measurement','Hits, misses, evictions, writebacks, stalls and clock cycles cover firmware start/stop markers.'],
 ['Security counters','Transitions and flushes cover reset through completion, including any startup activity.'],
 ['Pressure measurement','Identical address, write mask, data and access order for all policies in each paired trace. Every read is checked.'],
 ['Idle recovery','4096 idle cycles per step in the pressure replay to accelerate recovery. CPU tests retain the 50-million-cycle default.'],
 ['Pressure stall interpretation','Per-cache stalled-request cycles. Lockstep trace replay is not a CPU runtime-overhead measurement.'],
 ['Variation','One firmware execution per workload/policy, plus three independently seeded traces per pressure condition. Seeds and CSV sources are retained.'],
 ['Definitions','Hit rate = hits / (hits + misses). Miss rate = misses / (hits + misses). No miss type is inferred from eviction count.'],
 ['Fairness','No conclusion about extra security is inferred from hit rate. Random replacement can improve or worsen counts on a particular trace.'],
 ['Verification','All firmware runs pass their result/measurement checks. Workload checksums match across policies. Replayed reads are verified.'],
 ['Previous reference',previous.sources.previous_cache],
 ['Detailed sources','Full CSV paths appear on Measurements. Source firmware and trace hashes are retained in the companion result JSON files.']
];
method.getRange('A5:A24').values=notes.map(x=>[x[0]]);for(let i=0;i<notes.length;i++){method.getRange(`B${i+5}:L${i+5}`).merge();method.getRange(`B${i+5}`).values=[[notes[i][1]]];}method.getRange('A5:A24').format.font.bold=true;
for(const s of [main,ps]){const area=s===main?'B7:E52':'C7:L18';s.getRange(area).format.horizontalAlignment='right';}
wb.recalculate();
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:100}});await fs.writeFile(path.join(OUT,'levels_formula_scan.ndjson'),errors.ndjson);console.log(errors.ndjson);
for(const [i,[workload]]of workloads.entries()){
 const rows=bench.rows.filter(r=>r.workload===workload);if(rows.length!==4||new Set(rows.map(r=>r.checksum_hex)).size!==1)throw new Error('Firmware comparison failed');
 const workloadOld=workload==='aes_like'?'aes':workload==='embench_crc32'?'embench':workload;
 const old=previous.sessions.find(s=>s.workload===workloadOld&&s.mode===0).trials[0];const normal=rows.find(r=>r.config===0);
 for(const k of ['hits','misses','cycles'])if(old[k]!==normal[k])throw new Error(`Normal differs from prior baseline ${workload} ${k}`);
 if(main.getRange(`B${9+i*16}`).values[0][0]!==normal.misses)throw new Error('Miss comparison cell mismatch');
}
for(const ci of [1,2]){const adaptive=pressure.rows.filter(r=>r.scenario===cases[ci][0]&&r.config===3);if(adaptive.length!==3||adaptive.some(r=>r.max_level!==2||r.final_level!==0))throw new Error('Adaptive escalation/recovery check failed');}
const target=raw.getRange('G7');const original=target.values[0][0];target.values=[[original+1]];if(main.getRange('B9').values[0][0]!==original+1)throw new Error('Formula dependency failed');target.values=[[original]];wb.recalculate();
const file=await SpreadsheetFile.exportXlsx(wb);await file.save(path.join(OUT,'Normal_Alert_Hardened_Adaptive.xlsx'));
await fs.mkdir(path.join(OUT,'level_previews'),{recursive:true});
for(const [name,range]of [['Hits and Misses','A1:E52'],['Hits and Misses','G5:O30'],['Pressure Tests','A1:L21'],['Measurements','A5:K16'],['Method','A1:L24']]){
 const png=await wb.render({sheetName:name,range,scale:1,format:'png'});await fs.writeFile(path.join(OUT,'level_previews',name.replaceAll(' ','_')+'_'+range.replaceAll(':','_')+'.png'),new Uint8Array(await png.arrayBuffer()));
}
await fs.writeFile(path.join(OUT,'level_verification.json'),JSON.stringify({workload_comparisons:bench.rows.length,paired_trace_results:pressure.rows.length,prior_baselines_match:true,read_checks_passed:true,adaptive_recovery_checked:true,formula_dependency_checked:true},null,2));console.log('EXPORTED Normal_Alert_Hardened_Adaptive.xlsx');

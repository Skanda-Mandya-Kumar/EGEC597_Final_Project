import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {createRequire} from 'node:module';
const req=createRequire('C:/Program Files/WindowsApps/OpenAI.CodexPrimaryRuntime.v26-1119-907-0_26.1119.907.0_x64__3k8sg7r9htsxt/dependencies/node/anchor.cjs');
const {Workbook,SpreadsheetFile}=await import(pathToFileURL(req.resolve('@oai/artifact-tool')).href);
const out=path.dirname(fileURLToPath(import.meta.url));
const d=JSON.parse(await fs.readFile(path.join(out,'results_display.json'),'utf8'));
const wb=Workbook.create(), policies=['Normal','Alert','Hardened','Adaptive'];
const names=['Summary','CoreMark','Embench','Adaptive Modes','All Intervals','State Events','Method'];
const sheets=Object.fromEntries(names.map(n=>[n,wb.worksheets.add(n)]));
const label=w=>w==='coremark'?'CoreMark':'Embench CRC32';
const mode=m=>policies[m];
const col=n=>{let s='';for(n++;n;n=Math.floor((n-1)/26))s=String.fromCharCode(65+(n-1)%26)+s;return s;};
function style(s,rows,cols){s.showGridLines=false;const r=s.getRange(`A1:${col(cols-1)}${rows}`);r.format.font={name:'Arial',size:10,color:'#23364C'};r.format.rowHeight=23;r.format.columnWidth=18;r.format.verticalAlignment='center';s.getRange(`A1:A${rows}`).format.columnWidth=30;}
function title(s,text,last='H'){s.getRange(`A2:${last}2`).merge();s.getRange('A2').values=[[text]];s.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#273E61'};}
function header(s,address){s.getRange(address).format={fill:'#273E61',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},wrapText:true,rowHeight:42,horizontalAlignment:'center',verticalAlignment:'center'};}
function table(s,headers,rows,start=6){const last=start+rows.length;style(s,last+2,headers.length);s.getRange(`A${start}:${col(headers.length-1)}${start}`).values=[headers];header(s,`A${start}:${col(headers.length-1)}${start}`);if(rows.length)s.getRange(`A${start+1}:${col(headers.length-1)}${last}`).values=rows;s.getRange(`A${start}:${col(headers.length-1)}${last}`).setNumberFormat('#,##0');s.freezePanes.freezeRows(start);s.freezePanes.freezeColumns(2);return last;}
const raw=d.runs.flatMap(run=>run.rows.map(r=>[`${r.workload}_${r.interval}_${r.config}`,label(r.workload),r.interval,d.phases[r.phase],r.config,r.policy,mode(r.mode_start),mode(r.mode_end),r.partition,r.hits,r.misses,r.hits+r.misses,r.evictions,r.writebacks-r.flush_writebacks,r.flush_writebacks,r.stalls,r.transitions,r.flushes,r.mode_end,r.elapsed_cycles,r.request_end,r.raw_interval_first,r.raw_interval_last]));
const sourceRows=new Map(raw.map((r,i)=>[r[0],i+7]));
const rawEnd=table(sheets['All Intervals'],['Key','Workload','Interval','Activity','Config','Policy','Mode start','Mode end','Partition applied','Hits','Misses','Accesses','Evictions','Regular writebacks','Flush writebacks','Stall cycles','Transitions','Partition flushes','Mode end code','Elapsed cycles','Request end','First raw interval','Last raw interval'],raw);
title(sheets['All Intervals'],'Interval measurements for all four policies');sheets['All Intervals'].getRange(`D1:D${rawEnd}`).format.columnWidth=30;
const eventRows=d.runs.filter(r=>r.config===3).flatMap(run=>run.events.map(r=>[label(run.workload),r.cycle,r.request,d.phases[r.phase],mode(r.old_level),mode(r.new_level),r.old_partition,r.new_partition,r.transition_count]));
table(sheets['State Events'],['Workload','Clock cycle','Request index','Activity','Previous level','New level','Previous partition','New partition','Transition count'],eventRows);title(sheets['State Events'],'Exact Adaptive state and partition changes');sheets['State Events'].getRange(`D1:D${eventRows.length+8}`).format.columnWidth=30;
const modeRows=d.runs.filter(r=>r.config===3).flatMap(run=>run.mode_stats.map(r=>[label(run.workload),mode(r.mode),r.hits+r.misses,r.hits,r.misses,null,null,r.evictions,r.writebacks,r.stalls,run.source+'/mode_stats.csv']));
const me=table(sheets['Adaptive Modes'],['Workload','Actual mode used','Accesses','Hits','Misses','Hit rate','Miss rate','Evictions','Writebacks during requests','Stall cycles','Source'],modeRows);title(sheets['Adaptive Modes'],'Adaptive accesses grouped by the policy actually used');
for(let r=7;r<=me;r++)sheets['Adaptive Modes'].getRange(`F${r}:G${r}`).formulas=[[`=IF(C${r}=0,"",D${r}/C${r})`,`=IF(C${r}=0,"",E${r}/C${r})`]];
sheets['Adaptive Modes'].getRange(`F7:G${me}`).setNumberFormat('0.00%');
const metrics=[['Accesses','accesses'],['Hits','hits'],['Misses','misses'],['Hit rate',null],['Miss rate',null],['Evictions','evictions'],['Regular writebacks',null],['Partition-flush writebacks','flush_writebacks'],['Total memory writebacks','writebacks'],['Stall cycles','stalls'],['Stall cycles per access',null],['Mode transitions','transitions'],['Partition changes','flushes'],['Measured CPU cycles','cycles'],['Elapsed milliseconds',null],['Cycle overhead versus Normal',null]];
style(sheets.Summary,50,12);title(sheets.Summary,'CoreMark and Embench Adaptive cache comparison','E');
sheets.Summary.getRange('A4:E4').merge();sheets.Summary.getRange('A4').values=[['Benchmark kernels with CPU-executed pressure and quiet recovery phases. Cache and monitor settings match the earlier dynamic study.']];sheets.Summary.getRange('A4').format.wrapText=true;sheets.Summary.getRange('A4').format.rowHeight=44;
for(let wi=0;wi<2;wi++){
 const w=['coremark','embench_crc32'][wi],start=wi===0?7:28,s=sheets.Summary;
 s.getRange(`A${start}:E${start}`).values=[[label(w),...policies]];header(s,`A${start}:E${start}`);
 for(let p=0;p<4;p++){
  const run=d.runs.find(r=>r.workload===w&&r.config===p),c=col(p+1),first=start+1;
  const values=metrics.map(([name,key])=>[key?run.summary[key]:null]);s.getRange(`${c}${first}:${c}${first+15}`).values=values;
  const F=(offset,formula)=>s.getRange(`${c}${first+offset}`).formulas=[[formula]];
  F(3,`=${c}${first+1}/${c}${first}`);F(4,`=${c}${first+2}/${c}${first}`);F(6,`=${c}${first+8}-${c}${first+7}`);F(10,`=${c}${first+9}/${c}${first}`);F(14,`=1000*${c}${first+13}/50000000`);F(15,`=${c}${first+13}/$B${first+13}-1`);
  s.getRange(`${c}${first}:${c}${first+15}`).setNumberFormat('#,##0');for(const i of [3,4])s.getRange(`${c}${first+i}`).setNumberFormat('0.00%');s.getRange(`${c}${first+15}`).setNumberFormat('0.000%');for(const i of [10,14])s.getRange(`${c}${first+i}`).setNumberFormat('0.000');
 }
 s.getRange(`A${start+1}:A${start+16}`).values=metrics.map(r=>[r[0]]);
}
const timelineHeaders=['Interval','Activity','Mode start','Mode end','Hits','Misses','Accesses','Hit rate','Miss rate','Stall cycles','Evictions','Regular writebacks','Flush writebacks','Transitions','Partition applied','Pressure threshold met','Mode code','Source row','Normal','Alert','Hardened','Adaptive','Elapsed cycles'];
for(const [w,sn]of [['coremark','CoreMark'],['embench_crc32','Embench']]){
 const s=sheets[sn],run=d.runs.find(r=>r.workload===w&&r.config===3),rows=run.rows;
 const byConfig=policies.map((_,p)=>new Map(d.runs.find(r=>r.workload===w&&r.config===p).rows.map(r=>[r.interval,r])));
 const data=rows.map((r,i)=>[r.interval,d.phases[r.phase],mode(r.mode_start),mode(r.mode_end),r.hits,r.misses,r.hits+r.misses,null,null,r.stalls,r.evictions,r.writebacks-r.flush_writebacks,r.flush_writebacks,r.transitions,r.partition,null,r.mode_end,sourceRows.get(`${w}_${r.interval}_3`),...policies.map((_,p)=>{const x=byConfig[p].get(r.interval);return x.misses/(x.hits+x.misses);}),r.elapsed_cycles]);
 const end=table(s,timelineHeaders,data);title(s,`${label(w)} Adaptive mode and interval statistics`);s.getRange('A4:W4').merge();s.getRange('A4').values=[['Stable intervals are combined for readability. Pressure and changing-mode intervals remain separate. Full 128-request records are retained in the CSV archive.']];s.getRange('A4').format.wrapText=true;s.getRange('A4').format.rowHeight=32;
 const formulas=rows.map((r,i)=>{const n=i+7;return [`=IF(G${n}=0,"",E${n}/G${n})`,`=IF(G${n}=0,"",F${n}/G${n})`];});s.getRange(`H7:I${end}`).formulas=formulas;s.getRange(`V7:V${end}`).formulas=rows.map((_,i)=>[`=I${i+7}`]);
 // A display interval may straddle the monitor's independent 128-lookup windows.
 s.getRange(`P7:P${end}`).formulas=rows.map((_,i)=>{const n=i+7;return [`=IF(AND(G${n}=128,F${n}>=64,K${n}>=16),1,0)`];});
 s.getRange(`H7:I${end}`).setNumberFormat('0.00%');s.getRange(`S7:V${end}`).setNumberFormat('0.00%');s.getRange(`B1:B${end}`).format.columnWidth=31;s.getRange(`C1:D${end}`).format.columnWidth=19;
 for(const [name,color]of [['Normal','#EDF2F8'],['Alert','#FFF0CE'],['Hardened','#F5DDE5']])s.getRange(`C7:D${end}`).conditionalFormats.add('containsText',{text:name,format:{fill:color}});
 const ev=run.events.filter((r,i,a)=>i===0||r.new_level!==r.old_level);const curve=[[0,0],...ev.map((r,i)=>[i+1,r.new_level])];
 s.getRange('Y44:Z44').values=[['Transition order','Adaptive level']];s.getRange(`Y45:Z${44+curve.length}`).values=curve;
 // Aggregate the entire run for chart readability. Keep bursts at full resolution.
 const groups=[];let current=[];
 for(const r of rows){if(current.length){groups.push(current);current=[];}current.push(r);}if(current.length)groups.push(current);
 s.getRange('AB44:AF44').values=[['Chart interval','Normal','Alert','Hardened','Adaptive']];
 const chartRows=groups.map((group,i)=>[i+1,...policies.map((_,p)=>{const a=group.map(r=>byConfig[p].get(r.interval));return a.reduce((z,r)=>z+r.misses,0)/a.reduce((z,r)=>z+r.hits+r.misses,0);})]);
 s.getRange(`AB45:AF${44+groups.length}`).values=chartRows;s.getRange(`AC45:AF${44+groups.length}`).setNumberFormat('0.00%');
 s.getRange('Y1:AL200').format.font={name:'Arial',size:10,color:'#23364C'};s.getRange('Y1:AL200').format.columnWidth=18;
 const c=s.charts.add('line',s.getRange(`Y44:Z${44+curve.length}`));c.title='Levels by transition order 0 Normal 1 Alert 2 Hardened';c.titleTextStyle.fontSize=12;c.titleTextStyle.typeface='Arial';c.hasLegend=false;c.xAxis={axisType:'textAxis',textStyle:{typeface:'Arial',fontSize:10}};c.yAxis={min:0,max:2,majorUnit:1,numberFormatCode:'0',textStyle:{typeface:'Arial',fontSize:10}};c.series.items[0].line={fill:'#D18138',style:'solid',width:2};c.setPosition('Y6','AL19');
 const rates=s.charts.add('line',s.getRange(`AB44:AF${44+groups.length}`));rates.title='Interval miss rate across all phases';rates.titleTextStyle.fontSize=12;rates.titleTextStyle.typeface='Arial';rates.xAxis={axisType:'textAxis',tickLabelInterval:20,textStyle:{typeface:'Arial',fontSize:10}};rates.yAxis={min:0,max:1,majorUnit:.2,numberFormatCode:'0%',textStyle:{typeface:'Arial',fontSize:10}};rates.legend={position:'bottom',textStyle:{typeface:'Arial',fontSize:10}};['#879AB1','#377DC0','#9A6ABA','#D18138'].forEach((color,i)=>rates.series.items[i].line={fill:color,style:'solid',width:i===3?3:1.5});rates.setPosition('Y22','AL39');
 s.getRange('Y41:AL42').merge();s.getRange('Y41').values=[['Stable benchmark points combine up to 32 raw intervals. Pressure and state changes stay at full resolution. All counts are retained, with no dropped observations.']];s.getRange('Y41').format.wrapText=true;
}
const notes=[
 ['Collection',d.method],['Benchmark scope','CoreMark uses the existing 2000-byte, one-iteration port. Embench uses the existing CRC32 kernel. Kernel objects and correctness checks are retained.'],
 ['Added workload','Both programs execute quiet warmup, a 16-node conflicting instruction-fetch burst, the benchmark and recovery, another longer burst, and final quiet recovery. The added hooks are included in the reported cycles.'],
 ['Continuity','Interval and mode fields follow the earlier Dynamic Adaptive workbook. Workload replaces trace seed. Elapsed cycles are independently measured CPU cycles rather than lockstep common elapsed cycles.'],
 ['Security modes','Normal uses LRU. Alert forces random. Hardened forces random plus two ways per address domain. Adaptive selects its level from observed activity.'],
 ['Thresholds','128 cache lookups per monitor window. At least 64 misses AND 16 evictions makes a suspicious window. Three quiet windows lower one level. Idle threshold is 4096 cycles.'],
 ['Cache and memory','16 sets, 4 ways, 16-byte line, 1024-byte cache. Backing memory is 128 KiB with 10-cycle access latency. Clock is 50 MHz.'],
 ['Sampling',d.display_aggregation],
 ['Raw interval mapping','All Intervals includes First raw interval and Last raw interval. These identify the matching records in the full CSV archive. Display group totals reconcile exactly to the raw totals.'],
 ['Threshold field','Pressure threshold met is 1 when an uncombined 128-request display interval has at least 64 misses and 16 evictions. Combined stable rows are zero. Monitor window alignment can differ. Exact state changes are logged separately.'],
 ['Timing','Time in milliseconds = measured cycles / 50000. Comparisons include the same added pressure and quiet code in all configurations. These are instrumented experiments rather than official benchmark scores.'],
 ['Writebacks','Total memory writebacks already includes partition-flush writebacks. Regular writebacks = total minus flush. Do not add flush twice. Startup partition allocation is excluded from measured flush totals.'],
 ['Mode grouping','Adaptive Modes uses the policy flags latched on each request. Request-time writebacks/stalls can include waiting for a preceding partition flush.'],
 ['Matched traffic','Completed access counts and firmware hashes must match across all four policies for each workload. Differences in cycles, hits and misses are outcomes of cache behavior.'],
 ['Security interpretation','These tests demonstrate escalation and recovery under pressure. Hit and miss data alone does not establish attack prevention.'],
 ['Source records',path.join(out,'results.json')],['Reproduce','Run run.py, prepare_display.py, export_csv.py, then build.mjs. Firmware sources, Verilog testbench, source hashes and raw CSVs are retained beside this workbook.']
];
const method=sheets.Method;style(method,notes.length+7,13);title(method,'Experiment method and field continuity');for(let i=0;i<notes.length;i++){const r=i+5;method.getRange(`A${r}`).values=[[notes[i][0]]];method.getRange(`B${r}:M${r}`).merge();method.getRange(`B${r}`).values=[[notes[i][1]]];}method.getRange(`B5:M${notes.length+4}`).format.wrapText=true;method.getRange(`A5:M${notes.length+4}`).format.rowHeight=43;
wb.recalculate();
for(const [wi,w]of ['coremark','embench_crc32'].entries()){const r=wi===0?8:29;for(let p=0;p<4;p++){const run=d.runs.find(x=>x.workload===w&&x.config===p);if(sheets.Summary.getRange(`${col(p+1)}${r+1}`).values[0][0]!==run.summary.hits)throw new Error('summary hits mismatch');}}
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:30}});await fs.writeFile(path.join(out,'formula_scan.ndjson'),errors.ndjson);console.log(errors.ndjson);
await fs.writeFile(path.join(out,'summary_inspect.ndjson'),(await wb.inspect({kind:'table',range:'Summary!A7:E23',include:'values,formulas',tableMaxRows:17,tableMaxCols:5,maxChars:5000})).ndjson);
await (await SpreadsheetFile.exportXlsx(wb)).save(path.join(out,'CoreMark_Embench_Adaptive_Comparison.xlsx'));
await fs.mkdir(path.join(out,'previews'),{recursive:true});
for(const [name,range]of [['Summary','A1:E45'],['CoreMark','A1:P24'],['CoreMark','Y5:AL42'],['Embench','A1:P24'],['Embench','Y5:AL42'],['Adaptive Modes','A1:J14'],['All Intervals','A5:M17'],['State Events','A1:I23'],['Method','A1:M21']]){const png=await wb.render({sheetName:name,range,scale:1,format:'png'});await fs.writeFile(path.join(out,'previews',name.replaceAll(' ','_')+'_'+range.replace(':','_')+'.png'),new Uint8Array(await png.arrayBuffer()));}
console.log('EXPORTED CoreMark_Embench_Adaptive_Comparison.xlsx');

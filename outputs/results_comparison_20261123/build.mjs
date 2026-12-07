import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {createRequire} from 'node:module';
const require=createRequire('C:/Program Files/WindowsApps/OpenAI.CodexPrimaryRuntime.v26-1119-907-0_26.1119.907.0_x64__3k8sg7r9htsxt/dependencies/node/anchor.cjs');
const {Workbook,SpreadsheetFile,FileBlob}=await import(pathToFileURL(require.resolve('@oai/artifact-tool')).href);
const OUT=path.dirname(fileURLToPath(import.meta.url));
const d=JSON.parse(await fs.readFile(path.join(OUT,'data.json'),'utf8'));
const wb=Workbook.create();
const names=['Comparison','Implementation','Resource Detail','FPGA Summary','FPGA Runs','UART Frames','Simulation','Window Decisions','State Changes','Previous Cache','Previous Implementation'];
const sheets=Object.fromEntries(names.map(n=>[n,wb.worksheets.add(n)]));
const na='n.a.';
const col=n=>{let s='';for(n++;n;n=Math.floor((n-1)/26))s=String.fromCharCode(65+(n-1)%26)+s;return s;};
function base(s,rows,columns){
 s.showGridLines=false;const a=s.getRange(`A1:${col(columns-1)}${rows}`);
 a.format.font={name:'Arial',size:10,color:'#203247'};a.format.columnWidth=18;a.format.rowHeight=23;a.format.verticalAlignment='center';
 s.getRange(`A1:A${rows}`).format.columnWidth=29;
}
function header(s,range){s.getRange(range).format={fill:'#253F62',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},wrapText:true,rowHeight:44,verticalAlignment:'center',horizontalAlignment:'center'};}
function title(s,text,last='H'){s.getRange('A2').values=[[text]];s.getRange(`A2:${last}2`).merge();s.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#253F62'};}
function table(s,headers,rows,start=6){
 const end=start+rows.length; base(s,Math.max(end+2,12),headers.length);
 s.getRange(`A${start}:${col(headers.length-1)}${start}`).values=[headers];header(s,`A${start}:${col(headers.length-1)}${start}`);
 if(rows.length)s.getRange(`A${start+1}:${col(headers.length-1)}${end}`).values=rows.map(r=>r.map(x=>x??na));
 if(rows.length)s.getRange(`B${start+1}:${col(headers.length-1)}${end}`).setNumberFormat('#,##0');
 for(let c=0;c<headers.length;c++)if(rows.some(r=>typeof r[c]==='number'))s.getRange(`${col(c)}${start+1}:${col(c)}${end}`).format.horizontalAlignment='right';
 if(rows.length)s.tables.add(`A${start}:${col(headers.length-1)}${end}`,true,'T'+s.name.replace(/[^A-Za-z]/g,''));
 s.freezePanes.freezeRows(start);s.freezePanes.freezeColumns(1);
 for(let r=start+1;r<=end;r++)if(r%2)s.getRange(`A${r}:${col(headers.length-1)}${r}`).format.fill='#F1F5FA';
 return end;
}
function note(s,text,last='N'){s.getRange(`A4:${last}4`).merge();s.getRange('A4').values=[[text]];s.getRange('A4').format.font={name:'Arial',size:10,italic:true,color:'#596579'};}
function formula(s,cell,f,fmt){s.getRange(cell).formulas=[[f]];if(fmt)s.getRange(cell).setNumberFormat(fmt);}
const modes=['Baseline','Random','Partition','Adaptive'];
const impl=[...d.prior_implementation,d.new_implementation];
const timing=[['clock_mhz','Clock MHz'],['period_ns','Clock period ns'],['wns_ns','Setup WNS ns'],['tns_ns','Setup TNS ns'],['setup_failing','Setup failing endpoints'],['setup_endpoints','Setup total endpoints'],['whs_ns','Hold WHS ns'],['ths_ns','Hold THS ns'],['hold_failing','Hold failing endpoints'],['hold_endpoints','Hold total endpoints'],['wpws_ns','Pulse WPWS ns'],['tpws_ns','Pulse TPWS ns'],['pulse_failing','Pulse failing endpoints'],['pulse_endpoints','Pulse total endpoints'],['unclocked','Unclocked endpoints'],['unconstrained_internal','Unconstrained internal'],['false_path_inputs','False-path inputs'],['false_path_outputs','False-path outputs'],['path_delay_ns','Worst path delay ns'],['logic_delay_ns','Worst logic delay ns'],['route_delay_ns','Worst route delay ns'],['logic_levels','Worst path logic levels']];
const resources=Object.entries(d.resource_keys);
const ih=['Run','Design scope','Implementation state','Timing status',...timing.map(x=>x[1]),...resources.map(x=>`${x[1]} used`),'DRC errors','DRC warnings','Worst path source','Worst path destination','Report date','Timing source','Utilization source','DRC source'];
const ir=impl.map(r=>[r.id,r.id==='adaptive_demo'?'CPU disabled; native hardware traffic':'CPU benchmark',r.state,r.timing?(r.timing.met?'PASS':'FAIL'):'Unavailable',...timing.map(([k])=>r.timing?.[k]),...resources.map(([k])=>r.routed?.[k]?.used),r.drc?.errors,r.drc?.warnings,r.timing?.critical_source,r.timing?.critical_destination,r.metadata?.routed?.Date,typeof r.sources.timing==='string'?r.sources.timing:r.sources.timing?.file,typeof r.sources.routed==='string'?r.sources.routed:r.sources.routed?.file,typeof r.sources.drc==='string'?r.sources.drc:r.sources.drc?.file]);
table(sheets.Implementation,ih,ir);title(sheets.Implementation,'Routed implementation results');note(sheets.Implementation,'Embench M3 has no routed result. Demo area excludes an executing CPU and firmware restore ROM.');
sheets.Implementation.getRange('B1:B19').format.columnWidth=40;
const resourceRows=[];
for(const r of impl)for(const [k,label]of resources)resourceRows.push([r.id,label,r.synthesis?.[k]?.used,r.routed?.[k]?.used,r.routed?.[k]?.capacity??r.synthesis?.[k]?.capacity,null,r.state,r.id==='adaptive_demo'?d.sources.board_reports:'Historical November 9 implementation workbook and reports']);
table(sheets['Resource Detail'],['Run','Resource','Synthesis used','Routed used','Device capacity','Routed utilization','Design state','Source'],resourceRows);
title(sheets['Resource Detail'],'Synthesis and routed resource utilization');note(sheets['Resource Detail'],'Missing synthesis values for the direct demo build are unavailable; routed values remain fully reported.');
for(let r=7;r<7+resourceRows.length;r++)formula(sheets['Resource Detail'],`F${r}`,`=IF(AND(ISNUMBER(D${r}),ISNUMBER(E${r}),E${r}>0),D${r}/E${r},"n.a.")`,'0.00%');
const implColumn=key=>col(4+timing.findIndex(x=>x[0]===key));
const resColumn=key=>col(4+timing.length+resources.findIndex(x=>x[0]===key));
for(const [key]of timing)if(key.endsWith('_ns')||key==='clock_mhz')sheets.Implementation.getRange(`${implColumn(key)}7:${implColumn(key)}19`).setNumberFormat('0.000');
for(const k of ['wns_ns','tns_ns','whs_ns','ths_ns','wpws_ns','tpws_ns'])sheets.Implementation.getRange(`${implColumn(k)}7:${implColumn(k)}19`).conditionalFormats.add('cellIs',{operator:'lessThan',formula:0,format:{fill:'#FCE6E6',font:{color:'#A12626',bold:true}}});

// Preserve every accepted historical final run and every UART snapshot separately.
const trialHeaders=['workload','mode','mode_name','run_id','cycles','hits','misses','evictions','writebacks','cache_stall_cycles','clock_hz','accesses','hit_rate_percent','miss_rate_percent','elapsed_ms','stall_percent','security_transitions','suspicious_windows','partition_flushes','flush_writeback_lines','random_enabled','partition_enabled','status','received_utc','host_elapsed_s','sequence','protocol','source_csv'];
const trials=[],frames=[],bounds=new Map();
for(const s of d.sessions){
 const begin=trials.length+7;
 for(const t of s.trials)trials.push(trialHeaders.map(k=>k==='workload'?s.workload:k==='mode'?s.mode:k==='mode_name'?s.mode_name:k==='source_csv'?s.source_csv:t[k]));
 bounds.set(`${s.workload}_${s.mode}`,[begin,trials.length+6]);
 for(const t of s.rows)frames.push(trialHeaders.map(k=>k==='workload'?s.workload:k==='mode'?s.mode:k==='mode_name'?s.mode_name:k==='source_csv'?s.source_csv:t[k]));
}
table(sheets['FPGA Runs'],trialHeaders,trials);title(sheets['FPGA Runs'],'Historical completed FPGA executions');note(sheets['FPGA Runs'],'One final PASS row per independent run; first observed run excluded, matching the previous workbook.');
table(sheets['UART Frames'],trialHeaders,frames);title(sheets['UART Frames'],'Historical raw UART snapshots');note(sheets['UART Frames'],'Includes repeated snapshots. Do not sum these as separate benchmark executions.');
const sumHeaders=['Workload','Mode','Source type','Capture seconds','Completed runs','Mean cycles','Mean time ms','Mean hits','Mean misses','Mean evictions','Mean writebacks','Mean stall cycles','Weighted hit rate','Weighted miss rate','Stall / cycles','Mean transitions','Max transitions','Mean suspicious windows','Mean partition flushes','Mean flush writebacks','SD cycles','Runtime overhead vs M0','Previous mean cycles','Cycles difference','Collection status','Source'];
const sums=[];const summaryRows=new Map();
for(const workload of ['aes','coremark','embench'])for(let mode=0;mode<4;mode++){
 const s=d.sessions.find(s=>s.workload===workload&&s.mode===mode);const row=sums.length+7;
 summaryRows.set(`${workload}_${mode}`,row);
 sums.push([workload,modes[mode],'FPGA UART',s?.capture_seconds,s?.trials.length,...Array(19).fill(null),s?'Historical capture complete':'Not collected (Embench M3 skipped)',s?.source_csv]);
}
sums.push(['adaptive_demo','Adaptive','FPGA UART',...Array(21).fill(null),'No physical demo capture found',d.sources.board_reports]);
table(sheets['FPGA Summary'],sumHeaders,sums);title(sheets['FPGA Summary'],'FPGA cache and runtime measurements');note(sheets['FPGA Summary'],'November 9 recordings reproduced from original final runs. No new demo hit/miss recording is available.');
const prevCache=d.previous_workbooks[d.sources.previous_cache].Comparison;
const cacheReconciliation=[];
for(const [key,row]of summaryRows){
 const b=bounds.get(key);if(!b)continue;
 const [lo,hi]=b;const ref=c=>`'FPGA Runs'!${c}${lo}:${c}${hi}`;
 const s=sheets['FPGA Summary'];
 for(const [dest,src]of [['F','E'],['G','O'],['H','F'],['I','G'],['J','H'],['K','I'],['L','J'],['P','Q'],['R','R'],['S','S'],['T','T']])formula(s,`${dest}${row}`,`=AVERAGE(${ref(src)})`,'#,##0.000');
 formula(s,`M${row}`,`=SUM(${ref('F')})/(SUM(${ref('F')})+SUM(${ref('G')}))`,'0.000%');
 formula(s,`N${row}`,`=1-M${row}`,'0.000%');formula(s,`O${row}`,`=SUM(${ref('J')})/SUM(${ref('E')})`,'0.000%');
 formula(s,`Q${row}`,`=MAX(${ref('Q')})`,'#,##0');formula(s,`U${row}`,`=STDEV(${ref('E')})`,'#,##0.000');
 const [workload,mode]=key.split('_');const baseline=summaryRows.get(`${workload}_0`);
 formula(s,`V${row}`,`=G${row}/G${baseline}-1`,'0.000%');
 // Read the cached previous mean-cycle cell using its workload heading.
 const heading=workload==='aes'?'AES':workload==='coremark'?'COREMARK':'EMBENCH';let active=false,previous;
 for(const record of prevCache){const a=Object.entries(record).find(([c])=>/^A\d+$/.test(c))?.[1];
  if(typeof a==='string'&&['AES','COREMARK','EMBENCH'].includes(a.toUpperCase()))active=a.toUpperCase()===heading;
  if(active&&a==='Mean cycles')previous=Object.entries(record).find(([c])=>c.startsWith(col(Number(mode)+1)))?.[1];
  const metricColumns={'Mean time (ms)':'G','Mean cycles':'F','Mean hits':'H','Mean misses':'I','Mean evictions':'J','Mean writebacks':'K','Mean stall cycles':'L'};
  if(active&&metricColumns[a]){
   const old=Object.entries(record).find(([c])=>c.startsWith(col(Number(mode)+1)))?.[1];
   const current=s.getRange(`${metricColumns[a]}${row}`).values[0][0];
   if(typeof old!=='number'||typeof current!=='number'||Math.abs(current-old)>1e-7)throw new Error(`Historical metric mismatch ${key} ${a}`);
   cacheReconciliation.push({key,metric:a,difference:current-old});
  }
 }
 s.getRange(`W${row}`).values=[[previous??na]];
 formula(s,`X${row}`,`=IF(ISNUMBER(W${row}),F${row}-W${row},"n.a.")`,'#,##0.000');
}

const sh=['Scenario','Seed','Source type','Cycles measured','Total execution cycles','Hits','Misses','Evictions','Writebacks','Stall cycles','Hit rate','Miss rate','Stall / measured cycles','Transitions','Partition flushes','Flush writebacks','Max level','Final level','Normal cycles','Alert cycles','Hardened cycles','Scope','Source'];
table(sheets.Simulation,sh,d.scenarios.map(s=>[s.scenario,s.seed,'Icarus RTL simulation',s.cycles,s.total_execution_cycles,s.hits,s.misses,s.evictions,s.writebacks,s.stalls,null,null,null,s.transitions,s.flushes,s.flush_writebacks,s.max_level,s.final_level,s.normal_cycles,s.alert_cycles,s.hardened_cycles,s.scenario==='actual_picorv32'?'Perf counters stop before recovery; security counters continue':'Scenario through recovery; excludes final integrity readback',s.source]));
title(sheets.Simulation,'Adaptive scenarios: simulation results');note(sheets.Simulation,'These are synthetic RTL results, not measurements from a programmed FPGA. Normal=0, Alert=1, Hardened=2.');
for(let r=7;r<7+d.scenarios.length;r++){formula(sheets.Simulation,`K${r}`,`=F${r}/SUM(F${r}:G${r})`,'0.00%');formula(sheets.Simulation,`L${r}`,`=1-K${r}`,'0.00%');formula(sheets.Simulation,`M${r}`,`=J${r}/D${r}`,'0.00%');}
function objectTable(name,rows,text,context){const keys=[...new Set(rows.flatMap(Object.keys))];table(sheets[name],keys,rows.map(r=>keys.map(k=>r[k])));title(sheets[name],text);note(sheets[name],context);}
objectTable('Window Decisions',d.windows,'Per-window monitor decisions','128 accesses per window. Suspicious requires misses >=64 AND evictions >=16.');
objectTable('State Changes',d.transitions,'Monitor and partition state changes','First sample and each level or actual-partition change. Complete traces remain in the source CSV folders.');
// Exact cached prior comparison tables, retained as historical reference inputs.
for(const [name,key]of [['Previous Cache',d.sources.previous_cache],['Previous Implementation',d.sources.previous_implementation]]){
 const records=d.previous_workbooks[key].Comparison;let maxRow=1,maxCol=1;
 for(const record of records)for(const cell of Object.keys(record)){maxRow=Math.max(maxRow,Number(cell.match(/\d+/)[0]));let n=0;for(const c of cell.match(/[A-Z]+/)[0])n=n*26+c.charCodeAt(0)-64;maxCol=Math.max(maxCol,n);}
 const s=sheets[name];base(s,maxRow+5,maxCol);const matrix=Array.from({length:maxRow},()=>Array(maxCol).fill(null));
 for(const record of records)for(const [cell,v]of Object.entries(record)){let n=0;for(const c of cell.match(/[A-Z]+/)[0])n=n*26+c.charCodeAt(0)-64;matrix[Number(cell.match(/\d+/)[0])-1][n-1]=v;}
 s.getRange(`A1:${col(maxCol-1)}${maxRow}`).values=matrix;s.getRange(`B1:${col(maxCol-1)}${maxRow}`).setNumberFormat('#,##0.000');
 s.getRange('A2').format.font={name:'Arial',size:14,bold:true,color:'#253F62'};
 s.getRange(`A${maxRow+2}:J${maxRow+2}`).merge();s.getRange(`A${maxRow+2}`).values=[['Cached values from '+key]];
 s.freezePanes.freezeRows(6);s.freezePanes.freezeColumns(1);
 if(name==='Previous Cache')for(const record of records){
  const entry=Object.entries(record).find(([c])=>/^A\d+$/.test(c));if(!entry)continue;const [cell,label]=entry;const r=Number(cell.match(/\d+/)[0]);
  if(['Runtime overhead vs M0','Hit rate','Miss rate','Stall fraction'].includes(label))s.getRange(`B${r}:E${r}`).setNumberFormat('0.00%');
 }
 if(name==='Previous Implementation')for(const c of ['I','K'])s.getRange(`${c}7:${c}17`).setNumberFormat('0.00%');
}

const s=sheets.Comparison;base(s,46,10);s.tabColor='#253F62';title(s,'PicoRV32: implementation and cache comparison','J');
s.getRange('A4:J4').merge();s.getRange('A4').values=[['New demo implementation is complete. Its physical UART cache recording is missing.']];s.getRange('A4').format.font.bold=true;s.getRange('A4').format.font.color='#9C5D16';
s.getRange('A6:F6').values=[['Metric','Previous AES adaptive','New hardware demo','Difference','Unit','Comparison scope']];header(s,'A6:F6');
s.getRange('A7:A20').values=[['Fabric clock'],['Setup WNS'],['Setup TNS'],['Setup failing endpoints'],['Hold WHS'],['Hold THS'],['Hold failing endpoints'],['Pulse WPWS'],['Pulse TPWS'],['Pulse failing endpoints'],['Routed LUTs'],['Registers'],['Block RAM tiles'],['DRC errors']];
const keys=['clock_mhz','wns_ns','tns_ns','setup_failing','whs_ns','ths_ns','hold_failing','wpws_ns','tpws_ns','pulse_failing','luts','registers','bram_tiles','drc'];
const oldRow=impl.findIndex(x=>x.id==='aes_m3')+7,newRow=impl.length+6;
keys.forEach((k,i)=>{const r=i+7;let c=k==='drc'?col(4+timing.length+resources.length):timing.some(x=>x[0]===k)?implColumn(k):resColumn(k);
 const fmt=k.endsWith('_ns')?'0.000':'#,##0';
 formula(s,`B${r}`,`='Implementation'!${c}${oldRow}`,fmt);formula(s,`C${r}`,`='Implementation'!${c}${newRow}`,fmt);formula(s,`D${r}`,`=C${r}-B${r}`,k.endsWith('_ns')?'+0.000;-0.000;0.000':'+#,##0;-#,##0;0');
 s.getRange(`E${r}:F${r}`).values=[[k==='clock_mhz'?'MHz':k.endsWith('_ns')?'ns':'count',i>=10?'Different architectures':'Same target clock; different netlists']];
});
s.getRange('A23:F23').values=[['Data category','Previous data','New data','Availability',null,null]];header(s,'A23:F23');
s.getRange('A24:D29').values=[['Physical benchmark captures','11 sessions, each >=120 s','No new demo capture','Historical only'],['Completed FPGA executions',trials.length,'n.a.','FPGA Runs'],['Adaptive simulations','n.a.',d.scenarios.length,'Simulation'],['Window observations','n.a.',d.windows.length,'Window Decisions'],['State-change samples','n.a.',d.transitions.length,'State Changes'],['Embench M3','Skipped','n.a.','No routed/FPGA result']];
const notes=[
 'The demo disables the CPU and omits the repeated-benchmark image ROM. Area changes do not measure security overhead.',
 'Physical cache counters for the new bitstream require a COM10 UART recording. Simulation cannot fill this gap.',
 'Historical run means are recomputed and reconciled with the previous Excel summary on FPGA Summary.',
 'CPU retired instructions, CPI/IPC, memory-burst/conflict classifications and power are not present in these sources.',
 'Simulation totals use synthetic workloads. Do not compare their runtime with AES/CoreMark/Embench as security overhead.',
 'The monitor is a pressure heuristic. Benign streaming also triggers protection; state transitions do not prove attack prevention.',
 'Raw repeated UART snapshots are retained separately from deduplicated benchmark runs to avoid double-counting.',
 'Asynchronous reset input and nine LED/UART outputs have documented false-path constraints. Internal endpoints are constrained.'
];
s.getRange('A32:J32').merge();s.getRange('A32').values=[['Interpretation and missing measurements']];s.getRange('A32').format.font.bold=true;
notes.forEach((t,i)=>{s.getRange(`A${34+i}:J${34+i}`).merge();s.getRange(`A${34+i}`).values=[[t]];});
s.getRange('A1:A46').format.columnWidth=30;s.getRange('B1:D46').format.columnWidth=23;s.getRange('E1:E46').format.columnWidth=10;s.getRange('F1:F46').format.columnWidth=45;
for(const sheet of Object.values(sheets))if(sheet!==s){sheet.getRange('A1:A4').format.columnWidth=30;}
for(const name of ['FPGA Runs','UART Frames']){
 const end=(name==='FPGA Runs'?trials.length:frames.length)+6;
 for(const range of [`M7:P${end}`,`Y7:Y${end}`])sheets[name].getRange(range).setNumberFormat('0.000');
}
sheets['FPGA Summary'].getRange('D7:D19').setNumberFormat('0.000');
// Full paths are retained as provenance. They may be horizontally scrolled in raw tables.
wb.recalculate();
await fs.writeFile(path.join(OUT,'verification_inspect.ndjson'),(await wb.inspect({kind:'table',range:'Comparison!A6:F20',include:'values,formulas',tableMaxRows:15,tableMaxCols:6,maxChars:9000})).ndjson);
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:100},summary:'Final formula error scan'});
await fs.writeFile(path.join(OUT,'formula_errors.ndjson'),errors.ndjson);
console.log(errors.ndjson);
// Independent reconciliation and dependency checks before export.
const cycleDifferences=sheets['FPGA Summary'].getRange('X7:X18').values.flat().filter(v=>typeof v==='number');
if(cycleDifferences.length!==11||cycleDifferences.some(v=>Math.abs(v)>1e-6))throw new Error('Previous workbook cycle reconciliation failed '+cycleDifferences);
const setup=s.getRange('C8').values[0][0];if(Math.abs(setup-2.932)>1e-9)throw new Error('New WNS mismatch');
// Temporary input change demonstrates live dependencies, then restore.
const target=sheets.Implementation.getRange(`${implColumn('wns_ns')}${newRow}`);const original=target.values[0][0];target.values=[[original+1]];
if(Math.abs(s.getRange('C8').values[0][0]-(original+1))>1e-9)throw new Error('Recalculation dependency failed');target.values=[[original]];wb.recalculate();
const xlsx=await SpreadsheetFile.exportXlsx(wb);await xlsx.save(path.join(OUT,'PicoRV32_All_Results_Comparison.xlsx'));
await fs.mkdir(path.join(OUT,'previews'),{recursive:true});
for(const [name,range]of [['Comparison','A1:J43'],['Implementation','A5:K19'],['Resource Detail','A5:H17'],['FPGA Summary','A5:L19'],['FPGA Runs','A5:L15'],['UART Frames','A5:L15'],['Simulation','A5:J16'],['Window Decisions','A5:J16'],['State Changes','A5:K16'],['Previous Cache','A5:E20'],['Previous Implementation','A5:H18']]){
 const png=await wb.render({sheetName:name,range,scale:1,format:'png'});await fs.writeFile(path.join(OUT,'previews',name.replaceAll(' ','_')+'.png'),new Uint8Array(await png.arrayBuffer()));
}
await fs.writeFile(path.join(OUT,'verification.json'),JSON.stringify({physical_sessions:d.sessions.length,completed_fpga_runs:trials.length,uart_snapshots:frames.length,simulation_scenarios:d.scenarios.length,windows:d.windows.length,state_changes:d.transitions.length,prior_mean_cycle_reconciliation:cycleDifferences,prior_cache_metrics_reconciled:cacheReconciliation.length,new_setup_slack:setup,live_recalculation_checked:true,new_physical_demo_capture:false},null,2));
console.log('EXPORTED',path.join(OUT,'PicoRV32_All_Results_Comparison.xlsx'));

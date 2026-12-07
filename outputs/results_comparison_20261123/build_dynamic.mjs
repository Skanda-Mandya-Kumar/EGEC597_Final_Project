import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {createRequire} from 'node:module';
const req=createRequire('C:/Program Files/WindowsApps/OpenAI.CodexPrimaryRuntime.v26-1119-907-0_26.1119.907.0_x64__3k8sg7r9htsxt/dependencies/node/anchor.cjs');
const {Workbook,SpreadsheetFile}=await import(pathToFileURL(req.resolve('@oai/artifact-tool')).href);
const OUT=path.dirname(fileURLToPath(import.meta.url));
const wb=Workbook.create();
if(process.argv.includes('--help')){console.log(wb.help('chart axis scale',{search:'minimumScale|maximumScale|majorUnit|min|max',include:'index,examples,notes',maxChars:4200}).ndjson);process.exit(0);}
const d=JSON.parse(await fs.readFile(path.join(OUT,'dynamic_runs/results.json'),'utf8'));
const policies=['Normal','Alert','Hardened','Adaptive'];const modes=policies.slice(0,3);
const names=['Summary','Adaptive Timeline','Adaptive Modes','All Intervals','State Events','Method'];
const s=Object.fromEntries(names.map(n=>[n,wb.worksheets.add(n)]));
const intervals=d.runs.flatMap(run=>run.rows),events=d.runs.flatMap(run=>run.events);
const stats=d.runs.flatMap(run=>run.mode_stats.map(r=>({...r,seed:run.seed,source:run.source+'/adaptive_accesses.csv'})));
const end=intervals.length+6,modeEnd=stats.length+6,numIntervals=d.runs[0].rows.length/4;
function col(n){let text='';for(n++;n;n=Math.floor((n-1)/26))text=String.fromCharCode(65+(n-1)%26)+text;return text;}
function base(sheet,rows,cols){sheet.showGridLines=false;const r=sheet.getRange(`A1:${col(cols-1)}${rows}`);r.format.font={name:'Arial',size:10,color:'#23364C'};r.format.rowHeight=24;r.format.columnWidth=19;r.format.verticalAlignment='center';sheet.getRange(`A1:A${rows}`).format.columnWidth=29;}
function title(sheet,text,last='H'){sheet.getRange(`A2:${last}2`).merge();sheet.getRange('A2').values=[[text]];sheet.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#273E61'};}
function header(sheet,range){sheet.getRange(range).format={fill:'#273E61',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},rowHeight:40,wrapText:true,verticalAlignment:'center',horizontalAlignment:'center'};}
function f(sheet,cell,value,fmt='#,##0'){sheet.getRange(cell).formulas=[[value]];sheet.getRange(cell).setNumberFormat(fmt);sheet.getRange(cell).format.horizontalAlignment='right';}
function table(sheet,headers,rows,name){base(sheet,rows.length+9,headers.length);sheet.getRange(`A6:${col(headers.length-1)}6`).values=[headers];header(sheet,`A6:${col(headers.length-1)}6`);sheet.getRange(`A7:${col(headers.length-1)}${rows.length+6}`).values=rows;sheet.tables.add(`A6:${col(headers.length-1)}${rows.length+6}`,true,name);sheet.freezePanes.freezeRows(6);sheet.freezePanes.freezeColumns(2);}
table(s['All Intervals'],['Key','Seed','Interval','Activity','Config','Policy','Mode start','Mode end','Partition applied','Hits','Misses','Accesses','Evictions','Regular writebacks','Flush writebacks','Stall cycles','Transitions','Partition flushes','Mode end code','Common elapsed cycles','Request end'],intervals.map(r=>[`${r.seed}_${r.interval}_${r.config}`,r.seed,r.interval,r.phase_name,r.config,r.policy,modes[r.mode_start],modes[r.mode_end],r.partition,r.hits,r.misses,r.hits+r.misses,r.evictions,r.writebacks-r.flush_writebacks,r.flush_writebacks,r.stalls,r.transitions,r.flushes,r.mode_end,r.elapsed_cycles,r.request_end]),'IntervalRecords');
title(s['All Intervals'],'Interval measurements for all four policies');s['All Intervals'].getRange(`I7:U${end}`).setNumberFormat('#,##0');s['All Intervals'].getRange(`A1:A${end+3}`).format.columnWidth=30;s['All Intervals'].getRange(`D1:D${end+3}`).format.columnWidth=29;
table(s['Adaptive Modes'],['Seed','Actual mode used','Accesses','Hits','Misses','Hit rate','Miss rate','Evictions','Writebacks during requests','Stall cycles','Source'],stats.map(r=>[r.seed,modes[r.mode],r.accesses,r.hits,r.misses,null,null,r.evictions,r.writebacks,r.stalls,r.source]),'ActualAdaptiveModes');title(s['Adaptive Modes'],'Adaptive accesses grouped by the policy actually used');
s['Adaptive Modes'].getRange(`A7:A${modeEnd}`).setNumberFormat('0');s['Adaptive Modes'].getRange(`C7:E${modeEnd}`).setNumberFormat('#,##0');s['Adaptive Modes'].getRange(`H7:J${modeEnd}`).setNumberFormat('#,##0');
for(let r=7;r<=modeEnd;r++){f(s['Adaptive Modes'],`F${r}`,`=D${r}/C${r}`,'0.00%');f(s['Adaptive Modes'],`G${r}`,`=E${r}/C${r}`,'0.00%');}
s['Adaptive Modes'].getRange('A4:K4').merge();s['Adaptive Modes'].getRange('A4').values=[['Assignment uses the request’s latched random/partition flags, including requests that trigger a mode change.']];
table(s['State Events'],['Seed','Clock cycle','Request index','Activity','Previous level','New level','Previous partition','New partition','Transition count'],events.map(r=>[r.seed,r.cycle,r.request,r.phase_name,r.old_level<0?'Initial':modes[r.old_level],modes[r.new_level],r.old_partition<0?'Initial':r.old_partition,r.new_partition,r.transition_count]),'DynamicStateEvents');title(s['State Events'],'Exact Adaptive state and partition changes');s['State Events'].getRange(`D1:D${events.length+9}`).format.columnWidth=30;

const main=s.Summary;base(main,48,18);title(main,'Dynamic Adaptive cache comparison','F');main.tabColor='#273E61';main.getRange('A4').values=[['Trace seed (editable)']];main.getRange('B4').values=[[d.runs[0].seed]];main.getRange('B4').setNumberFormat('0');main.getRange('B4').format.fill='#FFF1CF';main.getRange('B4').dataValidation={rule:{type:'list',values:d.runs.map(r=>String(r.seed))}};
main.getRange('A7:E7').values=[['Metric',...policies]];header(main,'A7:E7');
const metrics=[['Accesses','L'],['Hits','J'],['Misses','K'],['Hit rate',null],['Miss rate',null],['Evictions','M'],['Regular writebacks','N'],['Partition-flush writebacks','O'],['Total memory writebacks',null],['Stall cycles','P'],['Stall cycles per access',null],['Mode transitions','Q'],['Partition changes','R']];
metrics.forEach(([name],i)=>main.getRange(`A${8+i}`).values=[[name]]);
for(let p=0;p<4;p++){
 const c=col(p+1);
 metrics.forEach(([,source],i)=>{if(source)f(main,`${c}${i+8}`,`=SUMIFS('All Intervals'!$${source}$7:$${source}$${end},'All Intervals'!$B$7:$B$${end},$B$4,'All Intervals'!$E$7:$E$${end},${p})`);});
 f(main,`${c}11`,`=${c}9/${c}8`,'0.00%');f(main,`${c}12`,`=${c}10/${c}8`,'0.00%');f(main,`${c}16`,`=SUM(${c}14:${c}15)`);f(main,`${c}18`,`=${c}17/${c}8`,'0.00');
}
main.getRange('A24:F24').values=[['Adaptive state','Accesses','Hits','Misses','Miss rate','Access share']];header(main,'A24:F24');
for(let m=0;m<3;m++){
 const r=25+m;main.getRange(`A${r}`).values=[[modes[m]]];
 for(const [dest,source]of [['B','C'],['C','D'],['D','E']])f(main,`${dest}${r}`,`=SUMIFS('Adaptive Modes'!$${source}$7:$${source}$${modeEnd},'Adaptive Modes'!$A$7:$A$${modeEnd},$B$4,'Adaptive Modes'!$B$7:$B$${modeEnd},$A${r})`);
 f(main,`E${r}`,`=D${r}/B${r}`,'0.00%');f(main,`F${r}`,`=B${r}/$E$8`,'0.00%');
}
const logic=[
 'Adaptive is a changing policy, not a fourth fixed level.',
 'Normal uses LRU and four eligible ways. Alert enables random replacement.',
 'Hardened adds way partitioning: two eligible ways per address domain.',
 'One bad window raises a level. Three quiet windows lower one level.',
 'Each bad window has at least 64 misses AND 16 evictions in 128 accesses.',
 'Quiet working sets and attack-like probes alternate within each trace.',
 'Miss rates are per interval; cumulative counters are not used to show fluctuations.',
 'Per-mode aggregates contain different traffic mixes. Compare matched intervals for policy costs.',
 'These results demonstrate response and recovery, not proof of attack prevention.'
];main.getRange('A31:F31').merge();main.getRange('A31').values=[['How to read the dynamic behavior']];main.getRange('A31').format.font.bold=true;
logic.forEach((text,i)=>{main.getRange(`A${33+i}:F${33+i}`).merge();main.getRange(`A${33+i}`).values=[[text]];});

const tl=s['Adaptive Timeline'];base(tl,numIntervals+9,23);title(tl,'Adaptive mode and interval statistics','K');tl.getRange('A4').values=[['Selected trace seed']];f(tl,'B4',`='Summary'!B4`,'0');
const headers=['Interval','Activity','Mode start','Mode end','Hits','Misses','Accesses','Hit rate','Miss rate','Stall cycles','Evictions','Regular writebacks','Flush writebacks','Transitions','Partition applied','Pressure threshold met','Mode code','Source row','Normal','Alert','Hardened','Adaptive','Common elapsed cycles'];tl.getRange('A6:W6').values=[headers];header(tl,'A6:W6');
for(let i=0;i<numIntervals;i++){
 const r=i+7;tl.getRange(`A${r}`).values=[[i+1]];
 f(tl,`R${r}`,`=MATCH('Summary'!$B$4&"_"&A${r}&"_3",'All Intervals'!$A$7:$A$${end},0)`);
 for(const [dest,source]of [['B','D'],['C','G'],['D','H'],['E','J'],['F','K'],['G','L'],['J','P'],['K','M'],['L','N'],['M','O'],['N','Q'],['O','I'],['Q','S'],['W','T']])f(tl,`${dest}${r}`,`=INDEX('All Intervals'!$${source}$7:$${source}$${end},$R${r})`);
 f(tl,`H${r}`,`=IF(G${r}=0,"",E${r}/G${r})`,'0.00%');f(tl,`I${r}`,`=IF(G${r}=0,"",F${r}/G${r})`,'0.00%');f(tl,`P${r}`,`=IF(AND(G${r}>0,F${r}>=64,K${r}>=16),1,0)`);
 for(let p=0;p<3;p++)f(tl,`${col(18+p)}${r}`,`=IF($G${r}=0,"",INDEX('All Intervals'!$K$7:$K$${end},MATCH('Summary'!$B$4&"_"&$A${r}&"_${p}",'All Intervals'!$A$7:$A$${end},0))/$G${r})`,'0.00%');
 f(tl,`V${r}`,`=IF(G${r}=0,"",I${r})`,'0.00%');
}
tl.getRange(`B1:B${numIntervals+9}`).format.columnWidth=30;tl.getRange(`B7:D${numIntervals+6}`).format.horizontalAlignment='left';tl.freezePanes.freezeRows(6);tl.freezePanes.freezeColumns(4);
for(const [name,color]of [['Normal','#EDF2F8'],['Alert','#FFF0CE'],['Hardened','#F5DDE5']])tl.getRange(`C7:D${numIntervals+6}`).conditionalFormats.add('containsText',{text:name,format:{fill:color}});
const chartStyle=(c,titleText)=>{c.title=titleText;c.titleTextStyle.typeface='Arial';c.titleTextStyle.fontSize=13;c.xAxis={axisType:'textAxis',tickLabelInterval:5,textStyle:{typeface:'Arial',fontSize:11}};c.legend={position:'bottom',textStyle:{typeface:'Arial',fontSize:11}};};
const modeChart=main.charts.add('line',[tl.getRange(`A6:A${numIntervals+6}`),tl.getRange(`Q6:Q${numIntervals+6}`)]);chartStyle(modeChart,'Adaptive: 0 Normal, 1 Alert, 2 Hardened');modeChart.hasLegend=false;modeChart.yAxis={min:0,max:2,majorUnit:1,numberFormatCode:'0',numberFormatSourceLinked:false,textStyle:{typeface:'Arial',fontSize:11}};modeChart.series.items[0].line={fill:'#D18138',style:'solid',width:2};modeChart.setPosition('H6','R19');
const rateChart=main.charts.add('line',[tl.getRange(`A6:A${numIntervals+6}`),tl.getRange(`S6:S${numIntervals+6}`),tl.getRange(`T6:T${numIntervals+6}`),tl.getRange(`U6:U${numIntervals+6}`),tl.getRange(`V6:V${numIntervals+6}`)]);chartStyle(rateChart,'Miss rate per 128-access interval (idle has no rate)');rateChart.yAxis={min:0,max:1,majorUnit:.2,numberFormatCode:'0%',numberFormatSourceLinked:false,textStyle:{typeface:'Arial',fontSize:11}};['#879AB1','#377DC0','#9A6ABA','#D18138'].forEach((color,i)=>rateChart.series.items[i].line={fill:color,style:'solid',width:i===3?3:1.5});rateChart.setPosition('H22','R39');

const method=s.Method;base(method,26,13);title(method,'Simulation method and interpretation','H');
const notes=[
 ['Collection',d.method],['Same inputs','The exact same seeded address, data, byte-mask and access-order trace is replayed in all four configurations.'],
 ['Runs','Three independent seeds. Change Summary B4 to switch both charts and all displayed summary/timeline results.'],
 ['Traffic','Quiet periods use three lower-domain lines per set across eight sets. Probes use upper-domain addresses with many tags in one set.'],
 ['Purpose','This exercises pressure thresholds and capacity effects. It is controlled traffic, not an AES/CoreMark/Embench benchmark or a demonstrated side-channel exploit.'],
 ['Fixed policies','Normal: LRU, four ways. Alert: random, four ways. Hardened: random plus two ways per address domain.'],
 ['Adaptive','Starts Normal, escalates to Alert then Hardened under pressure, and gradually returns when activity quiets or becomes idle.'],
 ['Thresholds','128 lookups per window; misses >=64 AND evictions >=16. Three non-suspicious windows reduce a level.'],
 ['Idle','4096 truly idle cycles per recovery step for this experiment. Outstanding requests and flushes do not count as idle.'],
 ['Cache','16 sets, 4 physical ways, 16 bytes per line, 1024 bytes total. Partitioning retains four physical ways, split between address domains.'],
 ['Memory','128 KiB backing store, 10-cycle memory latency model. Cycle conversions use 50 MHz.'],
 ['Intervals','Each active interval contains exactly 128 accesses. Three idle-check intervals contain zero accesses and have blank hit/miss rates.'],
 ['Timeline','Mode start/end are observed at interval boundaries. State Events contains exact cycle timestamps, including partition-flush delays.'],
 ['Actual mode assignment','Adaptive Modes groups each request by its latched replacement/partition policy, not by a mode inferred from the request’s miss rate.'],
 ['Cycles','Four caches replay inputs in lockstep. Common elapsed cycles are not independent CPU runtimes; use per-cache stalls and matched accesses.'],
 ['Writebacks','The source writeback counter includes partition flushes. Regular = source total minus flush count. Total memory writebacks adds regular and flush counts once.'],
 ['Interpretation','A rising miss rate may be caused by changed traffic, replacement or partitioning. These tests do not measure attack success or prove the cache secure.'],
 ['Validation','All reads are checked against expected memory. Allowed-way checks, exact access counts, per-mode reconciliation and recovery assertions pass.'],
 ['Sources',path.join(OUT,'dynamic_runs/results.json')],['Reproduce','python run_dynamic.py, then run build_dynamic.mjs. The result JSON retains trace hashes and RTL hashes.']
];notes.forEach(([key,value],i)=>{const r=i+5;method.getRange(`A${r}`).values=[[key]];method.getRange(`B${r}:M${r}`).merge();method.getRange(`B${r}`).values=[[value]];});method.getRange('A5:A24').format.font.bold=true;
wb.recalculate();
for(const run of d.runs){
 main.getRange('B4').values=[[run.seed]];
 const expected=run.rows.filter(r=>r.config===3).reduce((a,r)=>a+r.hits,0);
 if(main.getRange('E9').values[0][0]!==expected)throw new Error('Seed-dependent aggregate mismatch');
 if(main.getRange('E16').values[0][0]!==run.rows.filter(r=>r.config===3).reduce((a,r)=>a+r.writebacks,0))throw new Error('Writeback total double-counted');
 const first=run.rows.find(r=>r.interval===1&&r.config===3);if(tl.getRange('E7').values[0][0]!==first.hits)throw new Error('Timeline does not recalculate with seed');
 if(Math.abs(main.getRange('B25:B27').values.flat().reduce((a,b)=>a+b,0)-run.accesses)>0)throw new Error('Adaptive by-mode access reconciliation failed');
 if(run.events.at(-1).transition_count!==14)throw new Error('Unexpected transition sequence');
}
main.getRange('B4').values=[[d.runs[0].seed]];wb.recalculate();
const errorScan=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:100}});await fs.writeFile(path.join(OUT,'dynamic_formula_scan.ndjson'),errorScan.ndjson);console.log(errorScan.ndjson);
await fs.writeFile(path.join(OUT,'dynamic_summary_inspect.ndjson'),(await wb.inspect({kind:'table',range:'Summary!A7:F27',include:'values,formulas',tableMaxRows:21,tableMaxCols:6,maxChars:6500})).ndjson);
const file=await SpreadsheetFile.exportXlsx(wb);await file.save(path.join(OUT,'Dynamic_Adaptive_Cache_Comparison.xlsx'));
await fs.mkdir(path.join(OUT,'dynamic_previews'),{recursive:true});
for(const [name,range]of [['Summary','A1:F42'],['Summary','H5:R40'],['Adaptive Timeline','A1:P26'],['Adaptive Modes','A1:J15'],['All Intervals','A5:L16'],['State Events','A1:I20'],['Method','A1:M24']]){const png=await wb.render({sheetName:name,range,scale:1,format:'png'});await fs.writeFile(path.join(OUT,'dynamic_previews',name.replaceAll(' ','_')+'_'+range.replaceAll(':','_')+'.png'),new Uint8Array(await png.arrayBuffer()));}
await fs.writeFile(path.join(OUT,'dynamic_verification.json'),JSON.stringify({runs:d.runs.length,interval_rows:intervals.length,intervals_per_trace:numIntervals,transitions_each:d.runs.map(r=>r.events.at(-1).transition_count),per_mode_access_reconciled:true,seed_selector_recalculation_checked:true,inputs_equal_all_policies:true},null,2));console.log('EXPORTED Dynamic_Adaptive_Cache_Comparison.xlsx');

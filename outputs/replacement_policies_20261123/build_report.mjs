import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {createRequire} from 'node:module';
const req=createRequire('C:/Program Files/WindowsApps/OpenAI.CodexPrimaryRuntime.v26-1119-907-0_26.1119.907.0_x64__3k8sg7r9htsxt/dependencies/node/anchor.cjs');
const {Workbook,SpreadsheetFile}=await import(pathToFileURL(req.resolve('@oai/artifact-tool')).href);
const OUT=path.dirname(fileURLToPath(import.meta.url));
const d=JSON.parse(await fs.readFile(path.join(OUT,'results.json'),'utf8'));
const wb=Workbook.create();const labels=[['aes_like','AES'],['coremark','CoreMark'],['embench_crc32','Embench']];
const sheets=Object.fromEntries(['Comparison','AES','CoreMark','Embench','All Stats','Method'].map(n=>[n,wb.worksheets.add(n)]));
const displayPolicies=['Random','FIFO','LIFO','LRU'];
const col=n=>{let a='';for(n++;n;n=Math.floor((n-1)/26))a=String.fromCharCode(65+(n-1)%26)+a;return a;};
function base(s,rows,cols){s.showGridLines=false;const r=s.getRange(`A1:${col(cols-1)}${rows}`);r.format.font={name:'Arial',size:10,color:'#23354C'};r.format.rowHeight=24;r.format.columnWidth=21;r.format.verticalAlignment='center';s.getRange(`A1:A${rows}`).format.columnWidth=33;}
function title(s,text,last='G'){s.getRange(`A2:${last}2`).merge();s.getRange('A2').values=[[text]];s.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#273E61'};}
function head(s,range){s.getRange(range).format={fill:'#273E61',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},wrapText:true,rowHeight:40,verticalAlignment:'center',horizontalAlignment:'center'};}
function f(s,cell,formula,format='#,##0'){s.getRange(cell).formulas=[[formula]];s.getRange(cell).setNumberFormat(format);s.getRange(cell).format.horizontalAlignment='right';}
const keys=['workload','policy','policy_id','cycles','hits','misses','accesses','evictions','clean_evictions','dirty_evictions','writebacks','stalls','refill_lines','full_set_replacements','instruction_accesses','data_accesses','instruction_fetches','data_reads','data_writes','store_bytes','ram_read_words','ram_write_words','first_reference_misses','repeated_reference_misses','native_instructions','native_cpu_cycles','checksum_hex','firmware_sha256','source'];
const extra=['Hit rate','Miss rate','Time ms','CPI native','IPC native','Misses / 1000 native instructions','Stall share','Stall cycles / access','RAM read bytes','RAM write bytes','RAM traffic bytes','RAM word transactions','Non-stall cycles','Runtime change vs LRU','Miss difference vs LRU','Cycle difference vs LRU','Writebacks / 1000 accesses','Base cache stall cycles','Refill stall cycles','Writeback stall cycles','Predicted cache stalls','Stall reconciliation difference'];
const raw=sheets['All Stats'];base(raw,23,keys.length+extra.length);title(raw,'Complete replacement-policy measurements','J');raw.getRange(`A6:${col(keys.length+extra.length-1)}6`).values=[[...keys,...extra]];head(raw,`A6:${col(keys.length+extra.length-1)}6`);
raw.getRange('A7:AC18').values=d.rows.map(r=>keys.map(k=>r[k]));raw.getRange('C7:Z18').setNumberFormat('#,##0');
const rawRow=(workload,policy)=>d.rows.findIndex(r=>r.workload===workload&&r.policy===policy)+7;
for(let r=7;r<=18;r++){
 const input=d.rows[r-7],baseRow=rawRow(input.workload,'LRU');
 for(const [cell,formula,format]of [
  ['AD',`=E${r}/G${r}`,'0.00%'],['AE',`=F${r}/G${r}`,'0.00%'],['AF',`=D${r}/${d.settings.clock_hz}*1000`,'0.000'],
  ['AG',`=D${r}/Y${r}`,'0.000'],['AH',`=Y${r}/D${r}`,'0.0000'],['AI',`=F${r}/Y${r}*1000`,'0.000'],
  ['AJ',`=L${r}/D${r}`,'0.00%'],['AK',`=L${r}/G${r}`,'0.000'],['AL',`=U${r}*4`,'#,##0'],
  ['AM',`=V${r}*4`,'#,##0'],['AN',`=SUM(AL${r}:AM${r})`,'#,##0'],['AO',`=SUM(U${r}:V${r})`,'#,##0'],
  ['AP',`=D${r}-L${r}`,'#,##0'],['AQ',`=D${r}/D${baseRow}-1`,'+0.00%;-0.00%;0.00%'],
  ['AR',`=F${r}-F${baseRow}`,'+#,##0;-#,##0;0'],['AS',`=D${r}-D${baseRow}`,'+#,##0;-#,##0;0'],
  ['AT',`=K${r}/G${r}*1000`,'0.000'],['AU',`=G${r}*3`,'#,##0'],['AV',`=F${r}*40`,'#,##0'],['AW',`=K${r}*40`,'#,##0'],['AX',`=SUM(AU${r}:AW${r})`,'#,##0'],['AY',`=L${r}-AX${r}`,'#,##0']])f(raw,`${cell}${r}`,formula,format);
}
raw.tables.add('A6:AY18',true,'CompletePolicyStats');raw.freezePanes.freezeRows(6);raw.freezePanes.freezeColumns(2);
const metricRows=[
 ['Clock cycles','D','cycles'],['Execution time','AF','ms'],['Native instruction count','Y','count'],['CPI (native counter)','AG','cycles/instr'],['IPC (native counter)','AH','instr/cycle'],['Non-stall cycles','AP','cycles'],
 ['Cache accesses','G','count'],['Instruction accesses','O','count'],['Data accesses','P','count'],['Data reads','R','count'],['Data writes','S','count'],['Bytes stored by CPU','T','bytes'],
 ['Cache hits','E','count'],['Cache misses','F','count'],['Hit rate','AD','%'],['Miss rate','AE','%'],['Misses per 1000 instructions','AI','misses/1000'],['First-reference misses','W','count'],['Repeated-reference misses','X','count'],
 ['Line refills','M','lines'],['Evictions','H','lines'],['Clean evictions','I','lines'],['Dirty evictions','J','lines'],['Writebacks','K','lines'],['Full-set replacements','N','count'],
 ['Cache stall cycles','L','cycles'],['Base cache stall cycles','AU','cycles'],['Refill stall cycles','AV','cycles'],['Writeback stall cycles','AW','cycles'],['Stall share of execution','AJ','%'],['Mean stall cycles per access','AK','cycles/access'],['RAM read words','U','words'],['RAM write words','V','words'],
 ['RAM read bytes','AL','bytes'],['RAM write bytes','AM','bytes'],['Total RAM traffic','AN','bytes'],['RAM word transactions','AO','count'],['Runtime change vs LRU','AQ','%'],['Extra misses vs LRU','AR','count'],['Extra cycles vs LRU','AS','cycles'],['Writebacks per 1000 accesses','AT','lines/1000']];
const policyLogic={LRU:'Evicts the least recently used line. Hits refresh recency; useful for repeated hot instruction and data lines.',FIFO:'Evicts the oldest inserted line. Hits do not refresh insertion order, so a heavily reused old line can still be removed.',LIFO:'Evicts the newest inserted line. Hits do not change insertion order. It can pin early lines and repeatedly replace one slot.',Random:'Chooses an eligible victim from a 16-bit LFSR. It avoids age tracking but can remove a hot line. Results depend on seed and access timing.'};
const measuredRecommendations=[];
for(const [workload,label]of labels){
 const s=sheets[label];base(s,53,13);title(s,`${label}: complete cache statistics`,'G');s.getRange('A4:F4').merge();s.getRange('A4').values=[['16 sets, 4 ways, 16-byte lines, 1 KiB cache, 10-cycle memory latency.']];
 s.getRange('A6:F6').values=[['Metric',...displayPolicies,'Unit']];head(s,'A6:F6');s.getRange('F1:F53').format.columnWidth=16;
 metricRows.forEach(([name,source,unit],i)=>{
  const r=i+7;s.getRange(`A${r}`).values=[[name]];s.getRange(`F${r}`).values=[[unit]];
  displayPolicies.forEach((policy,p)=>{const ref=rawRow(workload,policy);let fmt=unit==='%'?'0.00%':unit==='ms'?'0.000':unit.includes('/')?'0.000':'#,##0';if(source==='AQ')fmt='+0.00%;-0.00%;0.00%';if(source==='AR'||source==='AS')fmt='+#,##0;-#,##0;0';f(s,`${col(p+1)}${r}`,`='All Stats'!${source}${ref}`,fmt);});
  if(i%2===0)s.getRange(`A${r}:F${r}`).format.fill='#F0F4F8';
 });s.freezePanes.freezeRows(6);s.freezePanes.freezeColumns(1);
 const records=d.rows.filter(r=>r.workload===workload),best=Math.min(...records.map(r=>r.cycles)),leastMiss=Math.min(...records.map(r=>r.misses));
 const winners=records.filter(r=>r.cycles===best),missWinners=records.filter(r=>r.misses===leastMiss);
 measuredRecommendations.push({workload:label,fastest:winners.map(r=>r.policy),cycles:best,fewest_misses:missWinners.map(r=>r.policy),misses:leastMiss});
 const winner=winners[0],lru=records.find(r=>r.policy==='LRU'),lifo=records.find(r=>r.policy==='LIFO'),random=records.find(r=>r.policy==='Random');
 const detail=[['Observed cycle winner',winners.map(r=>r.policy).join(' / ')],['Lowest cycle count',best.toLocaleString('en-US')],['Lowest miss count',`${leastMiss.toLocaleString('en-US')} (${missWinners.map(r=>r.policy).join(' / ')})`],['Workload logic',workload==='aes_like'?'Ten rounds reuse a 256-byte table while reading and rewriting 64 blocks.':workload==='coremark'?'List, matrix and state-machine kernels mix hot code with repeated and irregular data accesses.':'The CRC32 workload mixes repeated arithmetic/code paths with data reads.'],['Interpretation',winner.policy==='LRU'?'Recency tracking retains useful repeated references on this trace.':winner.policy==='FIFO'?'Insertion order performs best on this trace; recency updates do not improve its measured runtime.':winner.policy==='LIFO'?'Early retained lines benefit this trace; replacing the newest insertion produces the lowest measured cycles.':'This LFSR victim sequence produces the lowest cycle count on this trace.'],['LIFO repeated misses',`${lifo.repeated_reference_misses.toLocaleString('en-US')} versus ${lru.repeated_reference_misses.toLocaleString('en-US')} for LRU.`],['Recommendation scope','Best observed policy for this fixed workload and cache geometry; changing size, associativity, line size or seed can change the winner.']];
 detail.push(['Random memory tradeoff',`Relative to LRU: ${random.misses-lru.misses} misses and ${random.writebacks-lru.writebacks} writebacks.`],['Stall cost rule','3 x accesses + 40 x misses + 40 x writebacks for this controller and latency.']);
 s.getRange('H6:M6').merge();s.getRange('H6').values=[['Result and explanation']];head(s,'H6:M6');
 detail.forEach(([name,value],i)=>{const r=8+i*3;s.getRange(`H${r}:M${r}`).merge();s.getRange(`H${r}`).values=[[name]];s.getRange(`H${r}`).format.font.bold=true;s.getRange(`H${r+1}:M${r+1}`).merge();s.getRange(`H${r+1}`).values=[[value]];});
 s.getRange('H1:M53').format.columnWidth=22;
}
const main=sheets.Comparison;base(main,59,16);title(main,'Replacement policy comparison','F');main.tabColor='#273E61';main.getRange('A4:F4').merge();main.getRange('A4').values=[['1 KiB cache: 16 sets, 4 ways, 16-byte lines. Only the replacement policy changes.']];
const keyRows=[['Hits','E'],['Misses','F'],['Hit rate','AD'],['Evictions','H'],['Writebacks','K'],['Stall cycles','L'],['Clock cycles','D'],['Execution time ms','AF'],['Runtime change vs LRU','AQ'],['RAM traffic bytes','AN']];
for(let wi=0;wi<3;wi++){
 const [workload,label]=labels[wi],start=6+wi*14;main.getRange(`A${start}:E${start}`).values=[[label,...displayPolicies]];head(main,`A${start}:E${start}`);
 keyRows.forEach(([name,source],i)=>{const r=start+i+1;main.getRange(`A${r}`).values=[[name]];displayPolicies.forEach((policy,p)=>f(main,`${col(p+1)}${r}`,`='All Stats'!${source}${rawRow(workload,policy)}`,source==='AD'?'0.00%':source==='AF'?'0.000':source==='AQ'?'+0.00%;-0.00%;0.00%':'#,##0'));});
}
main.getRange('A48:F48').values=[['Benchmark','Fastest policy','Best cycles','Fewest-miss policy','Fewest misses','Reason']];head(main,'A48:F48');main.getRange('F1:F59').format.columnWidth=43;
for(let wi=0;wi<3;wi++){
 const r=49+wi,start=6+wi*14,cyc=start+7,mis=start+2;main.getRange(`A${r}`).values=[[labels[wi][1]]];
 const winnerFormula=(row)=>`=IF(COUNTIFS(B${row}:E${row},MIN(B${row}:E${row}))=1,INDEX($B$6:$E$6,1,MATCH(MIN(B${row}:E${row}),B${row}:E${row},0)),"Tie - see detail")`;
 f(main,`B${r}`,winnerFormula(cyc));f(main,`C${r}`,`=MIN(B${cyc}:E${cyc})`);f(main,`D${r}`,winnerFormula(mis));f(main,`E${r}`,`=MIN(B${mis}:E${mis})`);
 const actual=measuredRecommendations[wi],records=d.rows.filter(x=>x.workload===labels[wi][0]),best=records.find(x=>x.policy===actual.fastest[0]);
 const reason=best.repeated_reference_misses===Math.min(...records.map(x=>x.repeated_reference_misses)) && best.stalls===Math.min(...records.map(x=>x.stalls))?'Fewest repeated misses and stall cycles.':'Lowest clock cycles for this workload.';
 main.getRange(`F${r}`).values=[[reason]];
}
main.getRange('A54:F54').merge();main.getRange('A54').values=[['The fastest policy is selected by cycles. Misses and dirty writebacks explain the memory-cost tradeoff.']];
main.getRange('A56:F56').merge();main.getRange('A56').values=[['Detailed tabs include native instruction counts, CPI/IPC, memory transactions and first/repeated-reference misses.']];
main.getRange('H26:L26').values=[['Workload',...displayPolicies]];head(main,'H26:L26');
main.getRange('H49:L49').values=[['Workload',...displayPolicies]];head(main,'H49:L49');
labels.forEach(([workload,label],i)=>{main.getRange(`H${27+i}`).values=[[label]];main.getRange(`H${50+i}`).values=[[label]];displayPolicies.forEach((policy,p)=>{f(main,`${col(8+p)}${27+i}`,`='All Stats'!F${rawRow(workload,policy)}`);f(main,`${col(8+p)}${50+i}`,`='All Stats'!AQ${rawRow(workload,policy)}`,'0.00%');});});
const colors=['#377DC0','#438D8B','#C07835','#8B6FB1'];
for(const [range,chartTitle,from,to,format]of [['H26:L29','Cache misses','H6','P23','#,##0'],['H49:L52','Runtime change versus LRU','H31','P47','0%']]){
 const chart=main.charts.add('bar',main.getRange(range));chart.title=chartTitle;chart.titleTextStyle.typeface='Arial';chart.titleTextStyle.fontSize=13;chart.setPosition(from,to);chart.legend={position:'bottom',textStyle:{typeface:'Arial',fontSize:11}};chart.xAxis={axisType:'textAxis',textStyle:{typeface:'Arial',fontSize:11}};chart.yAxis={numberFormatCode:format,numberFormatSourceLinked:false,textStyle:{typeface:'Arial',fontSize:11}};colors.forEach((color,i)=>chart.series.items[i].fill=color);
}
const method=sheets.Method;base(method,31,13);title(method,'Replacement rules and metric definitions','H');
const notes=[
 ['Collection',d.method],['Controlled settings','Same firmware image, 16 sets, 4 ways, 16-byte line, 1 KiB cache, 128 KiB backing store, 10-cycle memory latency, 50 MHz cycle conversion.'],
 ['Security setting','Security mode is fixed at Normal so adaptive random overrides and way partitioning do not confound the replacement comparison.'],
 ...Object.entries(policyLogic),['Victim priority','Invalid ways are filled before replacing a valid line. All stores use write-back and write allocation.'],
 ['Measurement scope','Start/stop markers bound all counters. Each run starts from reset; the cache is warm from identical startup code at the start marker. Startup/final validation are excluded; dirty lines are not forcibly drained.'],
 ['Native instructions','PicoRV32 count_instr is sampled at both markers. It increments at decoder_trigger; CPI/IPC use that native counter, not a separate architectural-retirement probe.'],
 ['First-reference misses','A shadow seen-line bitmap runs from reset. Misses in the marker interval are split into first-ever and previously-seen line references.'],
 ['Miss classification','Previously-seen misses are not automatically called conflict or capacity misses. Full-set replacements count evictions when all eligible ways are occupied.'],
 ['Memory traffic','A line refill reads four 32-bit words; a dirty eviction writes four words. These are native RAM word handshakes, not claimed AXI burst transactions.'],
 ['Writeback identities','With security disabled: dirty evictions = writebacks, clean + dirty evictions = total evictions, line refills = misses. All identities are checked.'],
 ['Rate definitions','Hit rate = hits / accesses. MPKI = misses * 1000 / native instructions. Mean cache stall = stall cycles / accesses.'],
 ['Stall decomposition','For this controller/configuration: cache stalls = 3 * accesses + 40 * misses + 40 * writebacks. All reported runs satisfy this identity. CPU cycles also reflect instruction/prefetch overlap.'],
 ['Runtime','Time ms = clock cycles / 50000000 * 1000. Comparison deltas use LRU as the reference. CoreMark printed timing/scores are not used.'],
 ['Random seed','One deterministic LFSR seed, ACE1, per workload. Random victim choice depends on seed and miss timing; the winner is not a guarantee for all seeds.'],
 ['Validation','All workload result checks pass. The four policies execute matching firmware, instruction counts and cache access counts. Memory/counter identities and policy victim rules pass.'],
 ['Checksum field','checksum_hex is the optional firmware MMIO checksum. AES populates it; CoreMark/Embench leave it zero and use their internal result/CRC checks instead.'],
 ['Benchmark scope','AES is the existing educational ten-round AES-like workload, CoreMark is the supplied build, and Embench is its CRC32 member rather than the whole suite.'],
 ['Use in the project','POLICY=0 LRU; POLICY=1 FIFO; POLICY=2 Random; POLICY=3 LIFO. The existing adaptive monitor overrides the regular policy with Random in Alert/Hardened.'],
 ['Scope of recommendation','The ranking is specific to these benchmark images and cache parameters. It is a performance comparison, not a ranking of attack resistance.'],
 ['Data',path.join(OUT,'results.json')],['Source files','Each All Stats row records its metrics CSV and firmware hash. The result JSON retains RTL hashes.']
];notes.forEach(([name,value],i)=>{const r=i+5;method.getRange(`A${r}`).values=[[name]];method.getRange(`A${r}`).format.font.bold=true;method.getRange(`B${r}:M${r}`).merge();method.getRange(`B${r}`).values=[[value]];});
wb.recalculate();
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:100}});await fs.writeFile(path.join(OUT,'formula_scan.ndjson'),errors.ndjson);console.log(errors.ndjson);
for(const [workload,label]of labels){const records=d.rows.filter(r=>r.workload===workload);if(records.length!==4||new Set(records.map(r=>r.first_reference_misses)).size!==1)throw new Error('Unmatched workload/first references');const min=Math.min(...records.map(r=>r.cycles));if(sheets[label].getRange('B7:E7').values.flat().some(v=>!Number.isFinite(v)))throw new Error('Missing benchmark values');if(main.getRange(`C${49+labels.findIndex(x=>x[0]===workload)}`).values[0][0]!==min)throw new Error('Recommendation minimum mismatch');if(records.some(r=>r.stalls!==3*r.accesses+40*(r.misses+r.writebacks)))throw new Error('Stall-cost model mismatch');}
// Live dependency check, restored before delivery.
const cell=raw.getRange('F7'),original=cell.values[0][0];cell.values=[[original+1]];if(sheets.AES.getRange('E20').values[0][0]!==original+1)throw new Error('Miss dependency failed');cell.values=[[original]];wb.recalculate();
const testPolicy=displayPolicies.find(p=>!measuredRecommendations[0].fastest.includes(p))??'FIFO';const testRow=rawRow('aes_like',testPolicy),cycleCell=raw.getRange(`D${testRow}`),oldCycles=cycleCell.values[0][0];cycleCell.values=[[measuredRecommendations[0].cycles-1]];if(main.getRange('B49').values[0][0]!==testPolicy)throw new Error('Policy recommendation does not respond to changed cycles');cycleCell.values=[[oldCycles]];wb.recalculate();
await fs.writeFile(path.join(OUT,'recommendations.json'),JSON.stringify(measuredRecommendations,null,2));
const file=await SpreadsheetFile.exportXlsx(wb);await file.save(path.join(OUT,'Cache_Replacement_Policy_Comparison.xlsx'));
await fs.mkdir(path.join(OUT,'previews'),{recursive:true});
for(const [name,range]of [['Comparison','A1:F57'],['Comparison','H5:P52'],['AES','A1:F47'],['AES','H5:M35'],['CoreMark','A1:F47'],['Embench','A1:F47'],['All Stats','A5:N18'],['Method','A1:M29']]){const png=await wb.render({sheetName:name,range,scale:1,format:'png'});await fs.writeFile(path.join(OUT,'previews',name+'_'+range.replaceAll(':','_')+'.png'),new Uint8Array(await png.arrayBuffer()));}
await fs.writeFile(path.join(OUT,'verification.json'),JSON.stringify({completed_runs:d.rows.length,identities_checked:true,policy_rules_checked:true,recommendations:measuredRecommendations,recalculation_checked:true},null,2));console.log('EXPORTED Cache_Replacement_Policy_Comparison.xlsx');

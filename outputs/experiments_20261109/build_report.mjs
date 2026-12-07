import fs from 'node:fs/promises';
import path from 'node:path';
import {createRequire} from 'node:module';
import {pathToFileURL,fileURLToPath} from 'node:url';
const runtime=JSON.parse(await fs.readFile(new URL('./runtime.json',import.meta.url),'utf8'));
const anchor=path.join(path.dirname(path.dirname(runtime.node)),'artifact-anchor.cjs');
const loader=createRequire(pathToFileURL(anchor));
const {Workbook,SpreadsheetFile}=await import(pathToFileURL(loader.resolve('@oai/artifact-tool')).href);

const output=path.resolve(process.argv[2]||'.');
const dataset=JSON.parse(await fs.readFile(path.join(output,'dataset.json'),'utf8'));
const wb=Workbook.create();
const summary=wb.worksheets.add('Comparison');
const names={aes:'AES',coremark:'CoreMark',embench:'Embench'};
const modes=['Baseline','Random','Partition','Adaptive'];
const all=[];
for(const workload of Object.keys(names))for(let mode=0;mode<4;mode++){
 const sheet=wb.worksheets.add(`${names[workload]}_M${mode}`);
 const session=dataset.sessions.find(s=>s.workload===workload && s.mode===mode);
 all.push({workload,mode,sheet,session});
}
function base(sheet,lastRow,lastCol='O'){
 sheet.showGridLines=false;
 sheet.getRange(`A1:${lastCol}${lastRow}`).format.font={name:'Arial',size:10,color:'#202B3A'};
 sheet.getRange(`A1:${lastCol}${lastRow}`).format.rowHeight=21;
 sheet.getRange(`A1:${lastCol}${lastRow}`).format.verticalAlignment='center';
 sheet.getRange(`A1:${lastCol}${lastRow}`).format.columnWidth=17;
 sheet.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#182F50'};
}
function header(sheet,range){
 sheet.getRange(range).format={fill:'#263F63',font:{name:'Arial',size:10,color:'#FFFFFF',bold:true},
 horizontalAlignment:'center',verticalAlignment:'center',wrapText:true,rowHeight:34};
}
function avg(sheet,cell,range){sheet.getRange(cell).formulas=[[`=IF(COUNT(${range})=0,"n.a.",AVERAGE(${range}))`]];}
const sourceHeaders=['Run ID','Cycles','Time (ms)','Hits','Misses','Evictions','Writebacks','Stall cycles',
 'Transitions','Suspicious windows','Flushes','Flush WB lines','Random (0/1)','Partition (0/1)','Clock (Hz)'];
const rawHeaders=['received_utc','sequence','workload','status','cycles','hits','misses','evictions','writebacks',
 'cache_stall_cycles','clock_hz','accesses','hit_rate_percent','miss_rate_percent','elapsed_ms','stall_percent',
 'random_enabled','partition_enabled','security_transitions','suspicious_windows','partition_flushes',
 'flush_writeback_lines','security_mode','run_id','host_elapsed_s','protocol'];
for(const {workload,mode,sheet,session} of all){
 const trials=session?.trials||[],frames=session?.rows||[];
 const n=Math.max(1,trials.length),end=19+n,rawTitle=end+3,rawHeader=rawTitle+1;
 const unsafe=trials.some(r=>['cycles','hits','misses','evictions','writebacks','cache_stall_cycles'].some(k=>!Number.isSafeInteger(r[k])||r[k]>999999999999999));
 const state=!session?'Missing capture':unsafe?'Precision limit':session.complete?'Complete':'Incomplete';
 base(sheet,Math.max(rawHeader+1,rawHeader+frames.length),'Z');
 sheet.getRange('A2').values=[[`${names[workload]} — ${modes[mode]}`]];
 sheet.getRange('A4:D5').values=[['Capture (s)',session?.capture_seconds??null,'Required (s)',120],
 ['Completed runs',trials.length,'Collection',state]];
 sheet.getRange('B4').setNumberFormat('0.0');
 sheet.getRange('B4:B16').format.horizontalAlignment='center';
 sheet.getRange('D4:D16').format.horizontalAlignment='right';
 sheet.getRange('B5').format.horizontalAlignment='center';
 sheet.getRange('G4').values=[['Source: '+(session?.source_csv||'Awaiting FPGA recording')]];
 sheet.getRange('G5').values=[['First observed run excluded; repeated PASS frames counted once.']];
 sheet.getRange('G6').values=[['Same firmware and 50 MHz settings across modes.']];
 sheet.getRange('A7:A15').values=[['Mean cycles'],['Mean hits'],['Mean misses'],['Mean evictions'],['Mean writebacks'],
 ['Suspicious windows'],['Flush WB lines'],['Random fraction'],['Clock (Hz)']];
 sheet.getRange('C7:C14').values=[['Mean time (ms)'],['Hit rate'],['Miss rate'],['Mean stall cycles'],['Transitions'],
 ['Partition flushes'],['Time SD (ms)'],['Partition fraction']];
 sheet.getRange('A7:D15').format.rowHeight=23;
 sheet.getRange('A7:A15').format.columnWidth=23;sheet.getRange('C7:C15').format.columnWidth=23;
 sheet.getRange('B7:B15').format.columnWidth=19;sheet.getRange('D7:D15').format.columnWidth=19;
 sheet.getRange('B7:B15').setNumberFormat('#,##0.0');sheet.getRange('D7:D15').setNumberFormat('#,##0.000');
 sheet.getRange('B14').setNumberFormat('0.0%');sheet.getRange('D14').setNumberFormat('0.0%');
 sheet.getRange('B15').setNumberFormat('#,##0');
 sheet.getRange('D8:D9').setNumberFormat('0.00%');
 sheet.getRange('A17').values=[['One completed execution per row; time excludes restore/startup/report holds.']];
 sheet.getRange('A19:O19').values=[sourceHeaders];header(sheet,'A19:O19');
 for(let col=0;col<15;col++)sheet.getRangeByIndexes(19,col,n,1).setNumberFormat(col===2?'0.000':'#,##0');
 if(trials.length){
  const matrix=trials.map(r=>[r.run_id,r.cycles,null,r.hits,r.misses,r.evictions,r.writebacks,r.cache_stall_cycles,
   r.security_transitions,r.suspicious_windows,r.partition_flushes,r.flush_writeback_lines,
   Number(r.random_enabled),Number(r.partition_enabled),r.clock_hz]);
  sheet.getRange(`A20:O${end}`).values=matrix;
  sheet.getRange(`C20:C${end}`).formulas=matrix.map((_,i)=>[`=1000*B${20+i}/O${20+i}`]);
 }
 const ranges={B7:'B',D7:'C',B8:'D',B9:'E',B10:'F',B11:'G',D10:'H',D11:'I',B12:'J',D12:'K',B13:'L',B14:'M',D14:'N',B15:'O'};
 for(const [cell,col]of Object.entries(ranges))avg(sheet,cell,`${col}20:${col}${end}`);
 sheet.getRange('D8').formulas=[[`=IF(COUNT(D20:E${end})=0,"n.a.",IF(SUM(D20:E${end})=0,"n.a.",SUM(D20:D${end})/SUM(D20:E${end})))`]];
 sheet.getRange('D9').formulas=[['=IF(ISNUMBER(D8),1-D8,"n.a.")']];
 sheet.getRange('D13').formulas=[[`=IF(COUNT(C20:C${end})<2,"n.a.",STDEV(C20:C${end}))`]];
 sheet.getRange('A16:D16').values=[['Largest report gap (s)',session?.max_gap_seconds??null,'Security mode ID',mode]];
 sheet.getRange('B16').setNumberFormat('0.000');
 sheet.getRange(`A${rawTitle}`).values=[['Raw UART reports (repeated final snapshots retained)']];
 sheet.getRange(`A${rawHeader}:Z${rawHeader}`).values=[rawHeaders];header(sheet,`A${rawHeader}:Z${rawHeader}`);
 sheet.getRange(`A${rawHeader}:Z${rawHeader}`).format.rowHeight=46;
 if(frames.length){
  sheet.getRange(`A${rawHeader+1}:Z${rawHeader+frames.length}`).values=frames.map(r=>rawHeaders.map(k=>k==='received_utc'?new Date(r[k]):r[k]??null));
  sheet.getRange(`A${rawHeader+1}:A${rawHeader+frames.length}`).setNumberFormat('yyyy-mm-dd hh:mm:ss');
  sheet.getRange(`B${rawHeader+1}:L${rawHeader+frames.length}`).setNumberFormat('#,##0');
  sheet.getRange(`M${rawHeader+1}:N${rawHeader+frames.length}`).setNumberFormat('0.00');
  sheet.getRange(`O${rawHeader+1}:O${rawHeader+frames.length}`).setNumberFormat('0.000');
  sheet.getRange(`P${rawHeader+1}:P${rawHeader+frames.length}`).setNumberFormat('0.00');
  sheet.getRange(`S${rawHeader+1}:X${rawHeader+frames.length}`).setNumberFormat('#,##0');
  sheet.getRange(`Y${rawHeader+1}:Y${rawHeader+frames.length}`).setNumberFormat('0.000');
 }
 sheet.getRange('D5').conditionalFormats.add('containsText',{text:'Missing',format:{fill:'#FFF1C7',font:{color:'#8A4B08'}}});
 sheet.getRange('D5').conditionalFormats.add('containsText',{text:'Incomplete',format:{fill:'#FFE4E4',font:{color:'#9B1C1C'}}});
 sheet.freezePanes.freezeRows(19);sheet.freezePanes.freezeColumns(1);
}
base(summary,69,'E');summary.tabColor='#263F63';
summary.getRange('A2').values=[['PicoRV32 cache security comparison']];
summary.getRange('A3').values=[['Repeated executions; minimum 120-second capture per workload and mode.']];
summary.getRange('A4').values=[['Missing or incomplete recordings are excluded. No performance result is assumed.']];
summary.getRange('A1:A69').format.columnWidth=31;
summary.getRange('B1:E69').format.columnWidth=21;
const metricRows=[['Collection','D5'],['Capture (s)','B4'],['Completed runs','B5'],['Mean time (ms)','D7'],
 ['Runtime overhead vs M0',null],['Mean cycles','B7'],['Mean hits','B8'],['Mean misses','B9'],['Hit rate','D8'],
 ['Miss rate','D9'],['Mean evictions','B10'],['Mean stall cycles','D10'],['Mean writebacks','B11'],
 ['Mean transitions','D11'],['Mean suspicious windows','B12'],['Mean partition flushes','D12'],['Mean flush WB lines','B13'],
 ['Time SD (ms)','D13']];
for(const [wi,workload]of Object.keys(names).entries()){
 const start=6+wi*21;
 summary.getRange(`A${start}:E${start}`).values=[[names[workload],...modes]];header(summary,`A${start}:E${start}`);
 for(let j=0;j<metricRows.length;j++){
  const row=start+j+1;const [label,source]=metricRows[j];summary.getRange(`A${row}`).values=[[label]];
  for(let m=0;m<4;m++){
   const col=String.fromCharCode(66+m),tab=`${names[workload]}_M${m}`;
   if(j===0)summary.getRange(`${col}${row}`).formulas=[[`='${tab}'!D5`]];
   else if(source)summary.getRange(`${col}${row}`).formulas=[[`=IF('${tab}'!D5<>"Complete","n.a.",'${tab}'!${source})`]];
   else {
    const timeRow=start+4;
    summary.getRange(`${col}${row}`).formulas=[[`=IF(AND(ISNUMBER(${col}${timeRow}),ISNUMBER($B${timeRow}),$B${timeRow}>0),${col}${timeRow}/$B${timeRow}-1,"n.a.")`]];
   }
  }
  if([4,8,9].includes(j))summary.getRange(`B${row}:E${row}`).setNumberFormat('0.00%');
  else if([1,3,17].includes(j))summary.getRange(`B${row}:E${row}`).setNumberFormat('0.000');
  else summary.getRange(`B${row}:E${row}`).setNumberFormat('#,##0.0');
 }
 summary.getRange(`B${start+1}:E${start+1}`).conditionalFormats.add('notContainsText',
 {text:'Complete',format:{fill:'#FFF1C7',font:{color:'#8A4B08'}}});
}
summary.getRange('A69').values=[['Defense operation is measured here. Attack resistance has not been tested.']];
for(let i=0;i<3;i++)summary.getRange(`B${7+i*21}:E${24+i*21}`).format.horizontalAlignment='right';
// Disposable in-memory boundary checks; restore the empty input cells before export.
const verification=[];
if(dataset.sessions.length===0){
 const zero=all.find(x=>x.workload==='aes'&&x.mode===0).sheet;
 const one=all.find(x=>x.workload==='aes'&&x.mode===1).sheet;
 for(const [s,cycles]of [[zero,1000],[one,1100]]){
  s.getRange('D5').values=[['Complete']];s.getRange('B5').values=[[1]];
  s.getRange('A20:O20').values=[[1,cycles,null,90,10,3,2,500,0,0,0,0,0,0,50000000]];
  s.getRange('C20').formulas=[['=1000*B20/O20']];
 }
 wb.recalculate();
 if(Math.abs(summary.getRange('C11').values[0][0]-0.1)>1e-10)throw Error('Overhead formula check failed');
 one.getRange('B20').values=[[900]];wb.recalculate();
 if(Math.abs(summary.getRange('C11').values[0][0]+0.1)>1e-10)throw Error('Negative overhead check failed');
 zero.getRange('B20').values=[[0]];wb.recalculate();
 if(summary.getRange('C11').values[0][0]!=='n.a.')throw Error('Zero-baseline guard failed');
 for(const s of [zero,one]){
  s.getRange('A20:O20').clear({applyTo:'contents'});
  s.getRange('D5').values=[['Missing capture']];s.getRange('B5').values=[[0]];
 }
 verification.push('Positive/negative overhead recalculated; zero baseline unavailable; synthetic inputs removed.');
}
wb.recalculate();
await fs.writeFile(path.join(output,'verification_tests.json'),JSON.stringify(verification));
const inspect=await wb.inspect({kind:'table',range:'Comparison!A6:E12',include:'values,formulas',tableMaxRows:7,tableMaxCols:5,maxChars:3000});
await fs.writeFile(path.join(output,'verification.json'),inspect.ndjson);
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:20},maxChars:1500});
await fs.writeFile(path.join(output,'formula_scan.json'),errors.ndjson);
const previews=path.join(output,'previews');await fs.mkdir(previews,{recursive:true});
for(const sheet of [summary,...all.map(x=>x.sheet)]){
 const blob=await wb.render({sheetName:sheet.name,range:sheet===summary?'A1:E70':'A1:O23',scale:1,format:'png'});
 await fs.writeFile(path.join(previews,sheet.name+'.png'),new Uint8Array(await blob.arrayBuffer()));
}
const blob=await SpreadsheetFile.exportXlsx(wb);
const temp=path.join(output,'Cache_Security_Comparison.tmp.xlsx');await blob.save(temp);
await fs.rename(temp,path.join(output,'Cache_Security_Comparison.xlsx'));
console.log('Saved workbook with Comparison + 12 workload/mode sheets.');

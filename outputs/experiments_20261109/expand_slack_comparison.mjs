import fs from'node:fs/promises';
import path from'node:path';
import{fileURLToPath,pathToFileURL}from'node:url';
import{createRequire}from'node:module';
const here=path.dirname(fileURLToPath(import.meta.url));
const runtime=JSON.parse(await fs.readFile(path.join(here,'runtime.json'),'utf8'));
const req=createRequire(pathToFileURL(path.join(path.dirname(path.dirname(runtime.node)),'anchor.cjs')));
const{Workbook,SpreadsheetFile,FileBlob}=await import(pathToFileURL(req.resolve('@oai/artifact-tool')).href);
const out=path.join(here,'implementation_results'),target=path.join(out,'Implementation_Comparison.xlsx');
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(target));
const s=wb.worksheets.getItem('Comparison');
const{runs}=JSON.parse(await fs.readFile(path.join(out,'implementation_data.json'),'utf8'));
const names={aes:'AES',coremark:'CoreMark',embench:'Embench'},modes=['Baseline','Random','Partition','Adaptive'];
const originalSummary=JSON.stringify(s.getRange('A1:O26').values);
const originalSheets=runs.filter(r=>r.implemented).map(r=>({name:r.id,values:JSON.stringify(wb.worksheets.getItem(r.id).getRange('A1:H49').values),formulas:JSON.stringify(wb.worksheets.getItem(r.id).getRange('A1:H49').formulas)}));
s.getRange('A28:O173').clear({applyTo:'all'});
s.getRange('A28:O173').format.font={name:'Arial',size:10,color:'#223046'};
s.getRange('A28:O173').format.rowHeight=22;
s.getRange('A28:O173').format.verticalAlignment='center';
function section(row,title){s.getRange(`A${row}`).values=[[title]];s.getRange(`A${row}`).format.font={name:'Arial',size:12,bold:true,color:'#203D64'};}
function column(i){return String.fromCharCode(65+i);}
function table(headerRow,headers,links,resultColumn){
 const last=column(headers.length-1),first=headerRow+1,end=headerRow+12;
 s.getRange(`A${headerRow}:${last}${headerRow}`).values=[headers];
 s.getRange(`A${headerRow}:${last}${headerRow}`).format={fill:'#263F63',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},horizontalAlignment:'center',verticalAlignment:'center',wrapText:true,rowHeight:42};
 for(let i=0;i<runs.length;i++){
  const r=runs[i],row=first+i;
  s.getRange(`A${row}:B${row}`).values=[[names[r.workload],modes[r.mode]]];
  if(!r.implemented){s.getRange(`C${row}:${last}${row}`).values=[Array(headers.length-2).fill('n.a.')];if(resultColumn)s.getRange(`${resultColumn}${row}`).values=[['Unavailable']];continue;}
  for(const[col,cell]of Object.entries(links))s.getRange(`${col}${row}`).formulas=[[`='${r.id}'!${cell}`]];
 }
 s.getRange(`C${first}:${last}${end}`).format.horizontalAlignment='right';
 s.getRange(`C${first}:${last}${end}`).setNumberFormat('#,##0');
 return{first,end};
}
section(28,'Setup timing and total negative slack');
let t=table(29,['Workload','Mode','Period (ns)','WNS (ns)','TNS (ns)','Failing endpoints','Total endpoints','Setup result'],{C:'B20',D:'B8',E:'B9',F:'B10',G:'B11'},'H');
s.getRange('C30:E41').setNumberFormat('0.000');
for(let i=0;i<runs.length;i++)if(runs[i].implemented){const row=30+i;s.getRange(`H${row}`).formulas=[[`=IF(AND(D${row}>=0,E${row}=0,F${row}=0),"PASS","FAIL")`]];}
section(44,'Hold timing and total hold slack');
table(45,['Workload','Mode','WHS (ns)','THS (ns)','Failing endpoints','Total endpoints','Hold result'],{C:'B12',D:'B13',E:'B14',F:'B15'},'G');
s.getRange('C46:D57').setNumberFormat('0.000');
for(let i=0;i<runs.length;i++)if(runs[i].implemented){const row=46+i;s.getRange(`G${row}`).formulas=[[`=IF(AND(C${row}>=0,D${row}=0,E${row}=0),"PASS","FAIL")`]];}
section(60,'Pulse-width timing and total negative pulse-width slack');
table(61,['Workload','Mode','WPWS (ns)','TPWS (ns)','Failing endpoints','Total endpoints','Pulse result'],{C:'B16',D:'B17',E:'B18',F:'B19'},'G');
s.getRange('C62:D73').setNumberFormat('0.000');
for(let i=0;i<runs.length;i++)if(runs[i].implemented){const row=62+i;s.getRange(`G${row}`).formulas=[[`=IF(AND(C${row}>=0,D${row}=0,E${row}=0),"PASS","FAIL")`]];}
section(76,'Constraint coverage and explicitly false-pathed ports');
table(77,['Workload','Mode','Unclocked endpoints','Unconstrained internal','False-pathed inputs','False-pathed outputs'],{C:'B22',D:'B23',E:'B24',F:'B25'});
section(92,'Additional routed resource counts');
table(93,['Workload','Mode','Logic LUTs','Memory LUTs','Distributed RAM LUTs','Flip-flops','Latches','Slices','RAMB36','RAMB18','I/O pins','Clock buffers','MMCM','PLL'],
 {C:'F9',D:'F10',E:'F11',F:'F13',G:'F14',H:'F15',I:'F17',J:'F18',K:'F20',L:'F21',M:'F22',N:'F23'});
section(108,'Worst reported setup-path delays');
table(109,['Workload','Mode','Data delay (ns)','Logic delay (ns)','Routing delay (ns)','Logic levels','Routing share'],{C:'B30',D:'E30',E:'E31',F:'B31'});
s.getRange('C110:E121').setNumberFormat('0.000');s.getRange('G110:G121').setNumberFormat('0.00%');
for(let i=0;i<runs.length;i++)if(runs[i].implemented){const row=110+i;s.getRange(`G${row}`).formulas=[[`=IF(C${row}>0,E${row}/C${row},"n.a.")`]];}
section(124,'Input, CPU and feedback clock definitions');
s.getRange('A125:E125').values=[['Workload','Mode','Clock role','Period (ns)','Frequency (MHz)']];
s.getRange('G125').values=[['Report clock name']];
for(const range of ['A125:E125','G125'])s.getRange(range).format={fill:'#263F63',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},horizontalAlignment:'center',verticalAlignment:'center',wrapText:true,rowHeight:42};
const clocks=[];
for(const r of runs){
 if(!r.implemented){clocks.push([names[r.workload],modes[r.mode],'Unavailable','n.a.','n.a.','n.a.']);continue;}
 for(const c of r.timing.clocks)clocks.push([names[r.workload],modes[r.mode],c.name==='sys_clk'?'Input':c.name.startsWith('clk_out1')?'CPU':'MMCM feedback',c.period_ns,c.mhz,c.name]);
}
s.getRange(`A126:E${125+clocks.length}`).values=clocks.map(r=>r.slice(0,5));
s.getRange(`G126:G${125+clocks.length}`).values=clocks.map(r=>[r[5]]);
s.getRange(`D126:E${125+clocks.length}`).setNumberFormat('0.000');
s.getRange(`D126:E${125+clocks.length}`).format.horizontalAlignment='right';
section(162,'Reading the timing comparison');
const definitions=[
 'WNS: worst setup slack. A negative value is a setup violation.',
 'TNS: sum of negative setup slack across violating endpoints; zero means none.',
 'WHS / THS: worst hold slack / total negative hold slack.',
 'WPWS / TPWS: worst pulse-width slack / total negative pulse-width slack.',
 'Failing endpoints count actual violations. A reported zero is not missing data.',
 'All 11 routed reports have TNS = THS = TPWS = 0.000 ns and zero failing endpoints.',
 'Pulse-width slack is the report-wide minimum, across input and generated clocks.',
 'Missing Embench M3 implementation metrics remain n.a.; no violations were invented.',
 'Individual run tabs retain critical-path names, capacity percentages and DRC descriptions.',
 'Negative LUT overhead means less area than baseline; it is not negative timing slack.'
];
s.getRange(`A163:A${162+definitions.length}`).values=definitions.map(x=>[x]);
for(const range of ['D30:E41','C46:D57','C62:D73'])s.getRange(range).conditionalFormats.add('cellIs',{operator:'lessThan',formula:0,format:{fill:'#FFE4E4',font:{color:'#9B1C1C'}}});
wb.recalculate();
for(let i=0;i<runs.length;i++){
 const r=runs[i];if(!r.implemented)continue;
 const checks=[[`D${30+i}`,r.timing.wns_ns],[`E${30+i}`,r.timing.tns_ns],[`C${46+i}`,r.timing.whs_ns],[`D${46+i}`,r.timing.ths_ns],[`C${62+i}`,r.timing.wpws_ns],[`D${62+i}`,r.timing.tpws_ns],
 [`F${30+i}`,r.timing.setup_failing],[`E${46+i}`,r.timing.hold_failing],[`E${62+i}`,r.timing.pulse_failing]];
 for(const[cell,value]of checks)if(s.getRange(cell).values[0][0]!==value)throw Error(`Source mismatch ${r.id} ${cell}`);
}
if(JSON.stringify(s.getRange('A1:O26').values)!==originalSummary)throw Error('Original overview changed');
for(const before of originalSheets){const sheet=wb.worksheets.getItem(before.name);if(JSON.stringify(sheet.getRange('A1:H49').values)!==before.values||JSON.stringify(sheet.getRange('A1:H49').formulas)!==before.formulas)throw Error('Unrelated individual tab changed');}
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:30},maxChars:1500});
await fs.writeFile(path.join(out,'full_slack_formula_scan.json'),errors.ndjson);
for(const[name,range]of [['setup','A28:H42'],['hold','A44:G58'],['pulse','A60:G74'],['constraints','A76:F90'],['resources','A92:N106'],['paths','A108:G122'],['clocks','A124:J160'],['definitions','A162:J173']]){
 const png=await wb.render({sheetName:'Comparison',range,scale:1,format:'png'});
 await fs.writeFile(path.join(out,'previews','full_'+name+'.png'),new Uint8Array(await png.arrayBuffer()));
}
await(await SpreadsheetFile.exportXlsx(wb)).save(target);
console.log('Expanded Comparison with all slack totals, failures, coverage, resources, paths and clocks. Original overview and 11 individual tabs preserved.');

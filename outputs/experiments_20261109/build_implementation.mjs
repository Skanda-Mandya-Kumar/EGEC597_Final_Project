import fs from 'node:fs/promises';
import path from 'node:path';
import {createRequire}from'node:module';
import {pathToFileURL}from'node:url';
const here=path.dirname(new URL(import.meta.url).pathname.replace(/^\/(?=[A-Z]:)/i,''));
const runtime=JSON.parse(await fs.readFile(new URL('./runtime.json',import.meta.url),'utf8'));
const req=createRequire(pathToFileURL(path.join(path.dirname(path.dirname(runtime.node)),'anchor.cjs')));
const {Workbook,SpreadsheetFile}=await import(pathToFileURL(req.resolve('@oai/artifact-tool')).href);
const out=path.join(decodeURIComponent(here),'implementation_results');
const {runs}=JSON.parse(await fs.readFile(path.join(out,'implementation_data.json'),'utf8'));
const wb=Workbook.create(),comparison=wb.worksheets.add('Comparison');
const modes=['Baseline','Random','Partition','Adaptive'];
const workloads={aes:'AES',coremark:'CoreMark',embench:'Embench'};
const completed=runs.filter(r=>r.implemented);
for(const r of completed)r.sheet=wb.worksheets.add(r.id);
function base(s,last,cols='H'){
 s.showGridLines=false;
 const a=s.getRange(`A1:${cols}${last}`);a.format.font={name:'Arial',size:10,color:'#223046'};
 a.format.rowHeight=22;a.format.columnWidth=17;a.format.verticalAlignment='center';
 s.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#203D64'};
}
function header(s,range){s.getRange(range).format={fill:'#263F63',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},
 horizontalAlignment:'center',verticalAlignment:'center',wrapText:true,rowHeight:32};}
const resources=[['luts','Total LUTs'],['logic_luts','Logic LUTs'],['memory_luts','Memory LUTs'],
 ['distributed_luts','Distributed RAM LUTs'],['registers','Registers'],['flip_flops','Flip-flops'],['latches','Latches'],
 ['slices','Slices'],['bram_tiles','BRAM tiles'],['ramb36','RAMB36'],['ramb18','RAMB18'],['dsps','DSPs'],['io','I/O pins'],
 ['bufg','Global clock buffers'],['mmcm','MMCM'],['pll','PLL']];
const timingRows=[['Setup WNS','wns_ns','ns'],['Setup TNS','tns_ns','ns'],['Setup failing endpoints','setup_failing','count'],
 ['Setup total endpoints','setup_endpoints','count'],['Hold WHS','whs_ns','ns'],['Hold THS','ths_ns','ns'],
 ['Hold failing endpoints','hold_failing','count'],['Hold total endpoints','hold_endpoints','count'],['Pulse-width slack','wpws_ns','ns'],
 ['Pulse-width TNS','tpws_ns','ns'],['Pulse failing endpoints','pulse_failing','count'],['Pulse total endpoints','pulse_endpoints','count'],
 ['CPU clock period','period_ns','ns'],['CPU clock frequency','clock_mhz','MHz'],['Unclocked endpoints','unclocked','count'],
 ['Unconstrained internal','unconstrained_internal','count'],['False-pathed inputs','false_path_inputs','count'],['False-pathed outputs','false_path_outputs','count']];
function populate(s,r){
 base(s,49);s.getRange('A1:A49').format.columnWidth=30;
 s.getRange('B1:B49').format.columnWidth=18;s.getRange('C1:C49').format.columnWidth=9;
 s.getRange('D1:D49').format.columnWidth=27;s.getRange('E1:H49').format.columnWidth=16;
 s.getRange('A2').values=[[`${workloads[r.workload]} ${modes[r.mode]} implementation`]];
 s.getRange('A4:B5').values=[['Design state',r.state],['Device',r.metadata.routed.Device]];
 s.getRange('D4:E5').values=[['Timing status',r.timing.met?'PASS':'FAIL'],['CPU clock (MHz)',r.timing.clock_mhz]];
 s.getRange('A7:C7').values=[['Timing metric','Value','Unit']];header(s,'A7:C7');
 s.getRange('D7:H7').values=[['Resource','Synthesis','Routed','Capacity','Used %']];header(s,'D7:H7');
 s.getRange('A8:C25').values=timingRows.map(([label,k,unit])=>[label,r.timing[k]??'n.a.',unit]);
 s.getRange('B8:B25').format.horizontalAlignment='right';
 s.getRange('C8:C25').format.horizontalAlignment='center';
 timingRows.forEach(([,k,u],i)=>s.getRange(`B${8+i}`).setNumberFormat(u==='count'?'#,##0':'0.000'));
 resources.forEach(([key,label],i)=>{
  const row=i+8,sy=r.synthesis[key]?.used??'n.a.',rt=r.routed[key];
  s.getRange(`D${row}:G${row}`).values=[[label,sy,rt?.used??'n.a.',rt?.capacity??'n.a.']];
  s.getRange(`H${row}`).formulas=[[`=IF(AND(ISNUMBER(F${row}),ISNUMBER(G${row}),G${row}>0),F${row}/G${row},"n.a.")`]];
 });
 s.getRange('E8:G23').setNumberFormat('#,##0');s.getRange('E16:F16').setNumberFormat('#,##0.0');
 s.getRange('H8:H23').setNumberFormat('0.00%');
 s.getRange('E8:H23').format.horizontalAlignment='right';
 s.getRange('A27:H27').values=[['Worst reported setup path',null,null,null,null,null,null,null]];header(s,'A27:H27');
 s.getRange('A28:B29').values=[['Source',r.timing.critical_source],['Destination',r.timing.critical_destination]];
 s.getRange('A30:B31').values=[['Data path delay (ns)',r.timing.path_delay_ns],['Logic levels',r.timing.logic_levels]];
 s.getRange('D30:E31').values=[['Logic delay (ns)',r.timing.logic_delay_ns],['Routing delay (ns)',r.timing.route_delay_ns]];
 s.getRange('B30').setNumberFormat('0.000');s.getRange('E30:E31').setNumberFormat('0.000');
 s.getRange('A33:D33').values=[['DRC rule','Severity','Count','Description']];header(s,'A33:D33');
 r.drc.rules.forEach((rule,i)=>s.getRange(`A${34+i}:D${34+i}`).values=[[rule.rule,rule.severity,rule.count,rule.description]]);
 s.getRange('C34:C35').format.horizontalAlignment='center';
 s.getRange('A36:B36').values=[['DRC errors',r.drc.errors]];
 s.getRange('D36:E36').values=[['DRC warnings',r.drc.warnings]];
 s.getRange('A38').values=[['Source reports']];s.getRange('A38').format.font.bold=true;
 ['timing','routed','synthesis','drc'].forEach((kind,i)=>s.getRange(`A${39+i}:B${39+i}`).values=[[kind,r.sources[kind].file]]);
 s.getRange('A43:B44').values=[['Report timestamp',r.metadata.timing.Date],['Tool version',r.metadata.timing['Tool Version']]];
 s.getRange('A46').values=[['Power: unavailable; per-run power reports were not exported.']];
 s.getRange('A47').values=[['Build durations: unavailable; per-run duration logs were not retained.']];
 s.getRange('A48').values=[['Totals include CPU, cache, UART, memory restore and repeat harness.']];
 s.getRange('A49').values=[['Timing passes apply to declared constraints; false-pathed I/O is excluded.']];
}
for(const r of completed)populate(r.sheet,r);
base(comparison,26,'P');comparison.tabColor='#263F63';
comparison.getRange('A2').values=[['PicoRV32 implementation comparison']];
comparison.getRange('A3').values=[['Routed Vivado reports; area changes compare each mode with its workload baseline.']];
comparison.getRange('A4').values=[['Embench M3: synthesis only. Implementation, timing and power are not inferred.']];
const headers=['Workload','Mode','Timing','Clock MHz','Setup WNS ns','Hold WHS ns','Pulse slack ns',
 'Routed LUTs','LUT overhead','Registers','Reg overhead','BRAM tiles','DSPs','DRC warnings','DRC errors'];
comparison.getRange('A6:O6').values=[headers];header(comparison,'A6:O6');
comparison.getRange('A1:A26').format.columnWidth=17;comparison.getRange('B1:B26').format.columnWidth=16;
comparison.getRange('C1:O26').format.columnWidth=16;
for(let i=0;i<runs.length;i++){
 const r=runs[i],row=7+i,baseRow=7+Math.floor(i/4)*4;
 comparison.getRange(`A${row}:C${row}`).values=[[workloads[r.workload],modes[r.mode],r.implemented?(r.timing.met?'PASS':'FAIL'):'Unavailable']];
 if(!r.implemented){comparison.getRange(`D${row}:O${row}`).values=[Array(12).fill('n.a.')];continue;}
 const sources={D:'E5',E:'B8',F:'B12',G:'B16',H:'F8',J:'F12',L:'F16',M:'F19',N:'E36',O:'B36'};
 for(const [col,cell]of Object.entries(sources))comparison.getRange(`${col}${row}`).formulas=[[`='${r.id}'!${cell}`]];
 comparison.getRange(`I${row}`).formulas=[[`=IF(AND(ISNUMBER(H${row}),ISNUMBER($H${baseRow}),$H${baseRow}>0),H${row}/$H${baseRow}-1,"n.a.")`]];
 comparison.getRange(`K${row}`).formulas=[[`=IF(AND(ISNUMBER(J${row}),ISNUMBER($J${baseRow}),$J${baseRow}>0),J${row}/$J${baseRow}-1,"n.a.")`]];
}
comparison.getRange('D7:O18').format.horizontalAlignment='right';comparison.getRange('D7:G18').setNumberFormat('0.000');
comparison.getRange('H7:H18').setNumberFormat('#,##0');comparison.getRange('J7:J18').setNumberFormat('#,##0');
comparison.getRange('I7:I18').setNumberFormat('0.00%');comparison.getRange('K7:K18').setNumberFormat('0.00%');
comparison.getRange('L7:L18').setNumberFormat('#,##0.0');comparison.getRange('M7:O18').setNumberFormat('#,##0');
comparison.getRange('E7:G18').conditionalFormats.add('cellIs',{operator:'lessThan',formula:0,format:{fill:'#FFE4E4',font:{color:'#9B1C1C'}}});
comparison.getRange('A21').values=[['All 11 routed runs meet setup, hold and pulse-width constraints at 50 MHz.']];
comparison.getRange('A22').values=[['WNS measures timing margin, not benchmark execution-time slowdown.']];
comparison.getRange('A23').values=[['Area overhead is a whole-design difference, not isolated monitor-only gate count.']];
comparison.getRange('A24').values=[['The original per-run reports and SHA-256 source manifest are included in the archive.']];
comparison.getRange('A25').values=[['No per-run power or build-time estimate was substituted for missing reports.']];
comparison.freezePanes.freezeRows(6);comparison.freezePanes.freezeColumns(2);
wb.recalculate();
// Cross-check all exported summary cells against independently parsed reports.
for(let i=0;i<runs.length;i++){
 const r=runs[i],row=7+i;if(!r.implemented)continue;
 for(const [col,expected]of [['E',r.timing.wns_ns],['F',r.timing.whs_ns],['H',r.routed.luts.used],['J',r.routed.registers.used],['L',r.routed.bram_tiles.used]]){
  if(comparison.getRange(`${col}${row}`).values[0][0]!==expected)throw Error(`Summary mismatch ${r.id} ${col}`);
 }
 const baseline=runs.find(x=>x.workload===r.workload&&x.mode===0);
 const expected=r.routed.luts.used/baseline.routed.luts.used-1;
 if(Math.abs(comparison.getRange(`I${row}`).values[0][0]-expected)>1e-12)throw Error('Area overhead mismatch');
}
const scan=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:30},maxChars:1500});
await fs.writeFile(path.join(out,'formula_scan.json'),scan.ndjson);
const inspected=await wb.inspect({kind:'table',range:'Comparison!A6:O18',include:'values,formulas',tableMaxRows:13,tableMaxCols:15,maxChars:6000});
await fs.writeFile(path.join(out,'verification.json'),inspected.ndjson);
await fs.mkdir(path.join(out,'previews'),{recursive:true});await fs.mkdir(path.join(out,'individual'),{recursive:true});
for(const s of [comparison,...completed.map(r=>r.sheet)]){
 const png=await wb.render({sheetName:s.name,range:s===comparison?'A1:O26':'A1:H49',scale:1,format:'png'});
 await fs.writeFile(path.join(out,'previews',s.name+'.png'),new Uint8Array(await png.arrayBuffer()));
}
await(await SpreadsheetFile.exportXlsx(wb)).save(path.join(out,'Implementation_Comparison.xlsx'));
// Each individual report is also a standalone one-sheet workbook.
for(const r of completed){
 const solo=Workbook.create();const sheet=solo.worksheets.add('Implementation');populate(sheet,r);solo.recalculate();
 await(await SpreadsheetFile.exportXlsx(solo)).save(path.join(out,'individual',r.id+'_implementation.xlsx'));
}
console.log('Created comparison workbook and 11 individual implementation workbooks.');

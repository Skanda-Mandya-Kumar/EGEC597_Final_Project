from pathlib import Path
import json,zipfile,xml.etree.ElementTree as ET
from openpyxl import load_workbook
HERE=Path(__file__).resolve().parent
path=HERE/'CoreMark_Embench_Adaptive_Comparison.xlsx'
d=json.loads((HERE/'results_display.json').read_text())
wb=load_workbook(path,data_only=True,read_only=True)
for w,sheet,first in [('coremark','CoreMark',8),('embench_crc32','Embench',29)]:
    for config in range(4):
        run=next(r for r in d['runs']if r['workload']==w and r['config']==config)
        for offset,key in [(0,'accesses'),(1,'hits'),(2,'misses'),(5,'evictions'),(8,'writebacks'),(9,'stalls'),(11,'transitions'),(12,'flushes'),(13,'cycles')]:
            assert wb['Summary'].cell(first+offset,config+2).value==run['summary'][key],(w,config,key)
    run=next(r for r in d['runs']if r['workload']==w and r['config']==3)
    table=list(wb[sheet].iter_rows(min_row=7,max_row=6+len(run['rows']),max_col=23,values_only=True))
    assert sum(r[4]for r in table)==run['summary']['hits']
    assert sum(r[5]for r in table)==run['summary']['misses']
    assert sum(r[9]for r in table)==run['summary']['stalls']
    assert sum(r[13]for r in table)==8 and table[-1][3]=='Normal'
    for x,r in zip(table,run['rows']):
        assert abs(x[7]-r['hits']/(r['hits']+r['misses']))<1e-12
        assert abs(x[8]-r['misses']/(r['hits']+r['misses']))<1e-12
        assert x[16]==r['mode_end']
    assert {r[3]for r in table}=={'Normal','Alert','Hardened'}
wb.close()
ns={'c':'http://schemas.openxmlformats.org/drawingml/2006/chart','a':'http://schemas.openxmlformats.org/drawingml/2006/main'}
with zipfile.ZipFile(path)as z:
    charts=[n for n in z.namelist()if '/charts/chart'in n and n.endswith('.xml')]
    counts=[]
    for name in charts:
        root=ET.fromstring(z.read(name));counts.append(len(root.findall('.//c:ser',ns)))
        assert root.findall('.//c:ser/c:spPr/a:ln',ns),name
    assert sorted(counts)==[1,1,4,4],counts
    assert not any(b't="e"'in z.read(n)for n in z.namelist()if n.startswith('xl/worksheets/sheet')and n.endswith('.xml'))
with zipfile.ZipFile(HERE/'CoreMark_Embench_Adaptive_CSV.zip')as z:assert z.testzip()is None
(HERE/'saved_verification.json').write_text(json.dumps({'saved_summary_matches_counters':True,'timeline_totals_match_raw':True,'formula_caches_verified':True,'eight_transitions_and_final_normal_both':True,'native_charts':4,'chart_series_counts':counts,'csv_archive_crc_ok':True},indent=2))
print('PASS saved workbook values formulas totals modes charts and CSV archive')

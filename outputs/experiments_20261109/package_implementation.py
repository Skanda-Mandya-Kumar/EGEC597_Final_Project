from pathlib import Path
import zipfile,xml.etree.ElementTree as ET
out=Path(__file__).resolve().parent/'implementation_results'
files=[out/'Implementation_Comparison.xlsx',*sorted((out/'individual').glob('*.xlsx'))]
assert len(files)==12
ns={'x':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
for file in files:
 with zipfile.ZipFile(file) as book:
  sheets=ET.fromstring(book.read('xl/workbook.xml')).findall('x:sheets/x:sheet',ns)
  assert len(sheets)==(12 if file.name=='Implementation_Comparison.xlsx' else 1),file
  for name in book.namelist():
   if name.startswith('xl/worksheets/sheet') and name.endswith('.xml'):
    errors=ET.fromstring(book.read(name)).findall('.//x:c[@t="e"]',ns)
    assert not errors,(file,name)
archive=out/'Individual_and_Comparison_Reports.zip'
extras=[out/'README.md',out/'implementation_data.json',out/'implementation_comparison.csv',*sorted((out/'original_reports').rglob('*.rpt'))]
with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED)as z:
 for file in files+extras:z.write(file,file.relative_to(out).as_posix())
print('PASS: 12 Excel files verified; no saved formula error cells.')
print(archive)

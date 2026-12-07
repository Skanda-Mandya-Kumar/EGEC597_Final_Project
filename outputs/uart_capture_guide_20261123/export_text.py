from pathlib import Path
from docx import Document
from docx.text.paragraph import Paragraph
from docx.table import Table

folder = Path(__file__).resolve().parent
doc = Document(folder / 'PicoRV32_UART_Data_Capture_Guide.docx')
lines = []
for element in doc.element.body:
    if element.tag.endswith('}p'):
        paragraph = Paragraph(element, doc)
        text = paragraph.text
        if not text.strip():
            if lines and lines[-1] != '':
                lines.append('')
            continue
        if paragraph.style.name in ('Title', 'Heading 1', 'Heading 2'):
            lines.extend(['', text, '=' * len(text) if paragraph.style.name == 'Title' else '-' * len(text), ''])
        lines.append(text) if paragraph.style.name not in ('Title', 'Heading 1', 'Heading 2') else None
        is_code = any(run.font.name == 'Consolas' for run in paragraph.runs)
        if not is_code:
            lines.append('')
    elif element.tag.endswith('}tbl'):
        table = Table(element, doc)
        rows = [[cell.text.replace('\n', ' ') for cell in row.cells] for row in table.rows]
        lines.append(' | '.join(rows[0]))
        lines.append('-' * 72)
        for row in rows[1:]:
            lines.append(' | '.join(row))
        lines.append('')
text = '\n'.join(lines).strip() + '\n'
while '\n\n\n' in text:
    text = text.replace('\n\n\n', '\n\n')
destination = folder / 'PicoRV32_UART_Data_Capture_Guide.txt'
destination.write_text(text, encoding='utf-8-sig')
print(destination)
print(f'{len(text.split())} words; {len(text.splitlines())} lines')

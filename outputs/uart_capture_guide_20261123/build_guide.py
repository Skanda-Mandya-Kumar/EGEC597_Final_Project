from pathlib import Path
import importlib.util,textwrap
from docx import Document
from docx.shared import Inches,Pt,RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT,WD_CELL_VERTICAL_ALIGNMENT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn

HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
doc=Document();sec=doc.sections[0]
sec.page_width=Inches(8.5);sec.page_height=Inches(11)
sec.top_margin=sec.bottom_margin=Inches(.65);sec.left_margin=sec.right_margin=Inches(.75)
sec.header_distance=sec.footer_distance=Inches(.28)
for name in ['Normal','Title','Subtitle','Heading 1','Heading 2','Header','Footer']:
 st=doc.styles[name];st.font.name='Arial';st.font.color.rgb=RGBColor(0,0,0)
st=doc.styles['Normal'];st.font.size=Pt(11);st.paragraph_format.space_after=Pt(6);st.paragraph_format.line_spacing=1.08
doc.styles['Title'].font.size=Pt(21);doc.styles['Title'].font.bold=True
doc.styles['Title'].paragraph_format.space_after=Pt(10)
for name,size in [('Heading 1',16),('Heading 2',12)]:
 st=doc.styles[name];st.font.size=Pt(size);st.font.bold=True;st.paragraph_format.space_before=Pt(8);st.paragraph_format.space_after=Pt(6)
header=sec.header.paragraphs[0];header.text='PicoRV32 project  |  UART capture guide';header.style='Header';header.runs[0].font.size=Pt(8)
footer=sec.footer.paragraphs[0];footer.alignment=WD_ALIGN_PARAGRAPH.RIGHT
footer.add_run('Page ').font.size=Pt(8);fld=OxmlElement('w:fldSimple');fld.set(qn('w:instr'),'PAGE');footer._p.append(fld)
doc.core_properties.title='Capturing PicoRV32 cache data over UART';doc.core_properties.subject='Packet format capture filtering and analysis';doc.core_properties.author='SKANDA MK'
def p(text='',bold=False):
 para=doc.add_paragraph();run=para.add_run(text);run.bold=bold;return para
def h(text):doc.add_paragraph(text,'Heading 1')
def sub(text):doc.add_paragraph(text,'Heading 2')
def page(title):doc.add_page_break();h(title)
def code(text):
 lines=textwrap.dedent(text).strip('\n').splitlines()
 for i,line in enumerate(lines):
  para=doc.add_paragraph();para.paragraph_format.left_indent=Inches(.08);para.paragraph_format.space_after=Pt(0);para.paragraph_format.space_before=Pt(0);para.paragraph_format.line_spacing=1.0
  para.paragraph_format.keep_with_next=i<len(lines)-1
  run=para.add_run(line or ' ');run.font.name='Consolas';run.font.size=Pt(9)
  run._element.get_or_add_rPr().rFonts.set(qn('w:ascii'),'Consolas');run._element.rPr.rFonts.set(qn('w:hAnsi'),'Consolas')
 doc.add_paragraph().paragraph_format.space_after=Pt(1)
def table(headers,rows,widths):
 t=doc.add_table(rows=1,cols=len(headers));t.alignment=WD_TABLE_ALIGNMENT.CENTER;t.autofit=False
 pr=t._tbl.tblPr;borders=OxmlElement('w:tblBorders')
 for edge in ['top','left','bottom','right','insideH','insideV']:
  e=OxmlElement('w:'+edge);e.set(qn('w:val'),'single');e.set(qn('w:sz'),'5');e.set(qn('w:color'),'D9D9D9');borders.append(e)
 pr.append(borders)
 for idx,text in enumerate(headers):t.rows[0].cells[idx].text=text
 for row in rows:
  cells=t.add_row().cells
  for i,text in enumerate(row):cells[i].text=str(text)
 for ri,row in enumerate(t.rows):
  cant=OxmlElement('w:cantSplit');row._tr.get_or_add_trPr().append(cant)
  for ci,cell in enumerate(row.cells):
   cell.width=Inches(widths[ci]);cell.vertical_alignment=WD_CELL_VERTICAL_ALIGNMENT.CENTER
   tcpr=cell._tc.get_or_add_tcPr();marg=OxmlElement('w:tcMar')
   for side,value in [('top',65),('bottom',65),('left',85),('right',85)]:
    el=OxmlElement('w:'+side);el.set(qn('w:w'),str(value));el.set(qn('w:type'),'dxa');marg.append(el)
   tcpr.append(marg);fill=OxmlElement('w:shd');fill.set(qn('w:fill'),'243F5B'if ri==0 else('F2F5F7'if ri%2==0 else'FFFFFF'));tcpr.append(fill)
   for para in cell.paragraphs:
    para.paragraph_format.space_after=Pt(1);para.paragraph_format.line_spacing=1.03
    for run in para.runs:run.font.name='Arial';run.font.size=Pt(9.5);run.bold=ri==0;run.font.color.rgb=RGBColor.from_string('FFFFFF'if ri==0 else'000000')
    if ci==1 and headers[1]in ['Setting','Hex digits']:para.alignment=WD_ALIGN_PARAGRAPH.CENTER
 repeat=OxmlElement('w:tblHeader');t.rows[0]._tr.get_or_add_trPr().append(repeat)
 doc.add_paragraph().paragraph_format.space_after=Pt(0)
 return t

# Page 1
doc.add_paragraph('Capturing PicoRV32 cache data over UART','Title')
p('The board does the counting. Python reads those counts, checks that the packet arrived correctly, and saves them in a form we can analyse. This guide explains that path, what each packet contains, and how to keep useful results without counting the same execution twice.')
p('Cache counters → snapshot registers → UART transmitter → USB COM port → Python → CSV and Excel',True)
table(['Serial parameter','Setting','What it means'],[
 ['Baud rate','115200','The sender and receiver use the same serial bit rate.'],['Data format','8N1','Eight data bits, no parity and one stop bit.'],['Flow control','Off','No RTS/CTS or DSR/DTR flow-control handshake.'],['Report period','About 1 second','One counter snapshot per report, not one packet per cache access.'],['PC connection','COM10','Use the actual COM number shown on your PC.']],[1.6,1.1,4.3])
h('Start a capture')
p('Connect the Nexys 4 DDR through its PROG/UART USB port and program the required workload and policy image. Close any serial terminal that is already using the COM port. A COM port normally belongs to one application at a time.')
p('Open Windows CMD and run the following commands. The existing virtual environment already contains pyserial and openpyxl.')
code(r'''
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\uart"
.venv\Scripts\python.exe capture_uart.py --list-ports
.venv\Scripts\python.exe capture_uart.py --port COM10 --seconds 120 --label aes_lru
''')
p('Use the matching label for each workload and policy. The label names the files; it does not change or verify the FPGA replacement policy. For repeated executions, program AUTO_REPEAT=1 and let the capture run without pressing CPU RESET halfway through.')
p('The script prints the destination and creates three files in outputs\\uart\\captures: a raw text log, a decoded CSV and an Excel workbook. Keep the raw file. It is the record that lets you check where a number came from.')

# Page 2
page('What is inside one packet')
p('The current packet starts with PICO3. Commas separate its fields, and carriage return plus line feed ends the line. Numeric fields are uppercase hexadecimal text. The checksum is the last field.')
packet_fields=[
 ['0  PICO3','Text','Identifies this packet format.'],['1  sequence','8','Packet number; increases once per report.'],['2  workload','2','01 AES-like, 02 CoreMark, 03 Embench CRC32, 04 cache demo.'],['3  status','2','Eight packed status and active-defense flags.'],['4  cycles','16','Clock cycles in the marked measurement interval.'],['5  hits','16','Cache hits in that interval.'],['6  misses','16','Cache misses in that interval.'],['7  evictions','16','Valid cache lines replaced in that interval.'],['8  writebacks','16','Writebacks reported by the cache counter. The source counter includes partition-flush writebacks.'],['9  stalls','16','Cycles spent waiting on cache requests.'],['10  clock_hz','8','Configured clock frequency used for cycle conversion.'],['11  transitions','8','Security monitor level-change count.'],['12  suspicious_windows','8','Observation windows that crossed the pressure thresholds.'],['13  flushes','8','Cache flushes used to change partition allocation safely.'],['14  flush_writebacks','8','Dirty lines written back during those partition flushes.'],['15  security_mode','2','Configured security option, not the instantaneous adaptive state.'],['16  run_id','8','Execution identifier in the repeated-benchmark top.'],['17  checksum','2','XOR of ASCII payload bytes before the final comma.']]
table(['Field position and name','Hex digits','Meaning'],packet_fields,[2.05,.7,4.25])
p('There are 18 comma-separated fields including the checksum. A complete PICO3 line is 184 bytes including its final CR and LF. The six 16-digit counters are 64-bit values; the eight-digit fields are 32-bit values.')

# Page 3
page('Reading a packet without guessing')
p('This is an existing AES capture packet from the project. It is split across lines here only to make it readable; the UART sends it as one line.')
sample=(ROOT/'outputs/experiments_20261109/sessions/aes_m0_20261109T164542_366118Z/uart.raw.txt').read_text().splitlines()[0]
parts=sample.split(',');code(','.join(parts[:4])+',\n'+','.join(parts[4:8])+',\n'+','.join(parts[8:12])+',\n'+','.join(parts[12:]))
table(['Value from the packet','Decimal value','Interpretation'],[
 ['000000000006BC14','441364','Cache hits'],['00000000000002ED','749','Cache misses'],['02FAF080','50000000','Clock frequency in hertz'],['1D','29','Done, measurement started, counters frozen and PASS.']],[2.1,1.2,3.7])
sub('What the status bits mean')
table(['Mask in hex','Flag','Meaning when set'],[
 ['01','Done','The benchmark has finished.'],['02','Trap','The processor trapped.'],['04','Started','The measurement interval has started.'],['08','Frozen','Performance counters have stopped at the end marker.'],['10','PASS','The benchmark finished with result zero.'],['20','FAIL','The benchmark finished with a nonzero result.'],['40','Random override','The monitor requests random replacement.'],['80','Partition active','The cache is currently using partitioned ways.']],[1.0,1.65,4.35])
p('The security_mode IDs are 00 baseline, 01 forced random, 02 forced partitioning and 03 Adaptive. Under Adaptive, the configuration stays 03 while the monitor changes state. The current packet does not send the exact two-bit state or the POLICY ID. Active-defense flags help identify protection, but partition flushes can make them lag the requested state.')

# Page 4
page('What the Verilog sends')
p('The reporter copies counters into snapshot registers before it sends their characters. Otherwise, the upper and lower digits of a counter could come from different moments. This is an excerpt from uart_metrics.v; the other fields are copied in the same clock cycle.')
code('''
if (!sending && timer == CLOCK_HZ-1) begin
    timer <= 0;
    sending <= 1;
    position <= 0;
    checksum <= 0;
    s_seq <= sequence;
    sequence <= sequence + 1;
    s_cycles <= cycles;
    s_hits <= hits;
    s_misses <= misses;
    s_stalls <= stalls;
end
''')
p('CLOCK_HZ is 50000000 in the board reporter. Counting that many clock ticks gives roughly one second between snapshots. The s_ registers hold the selected values while the transmitter works through the packet. The packet sequence changes even when a finished benchmark keeps reporting the same frozen result.')
sub('How a character becomes serial bits')
code('''
localparam integer TICKS = (CLOCK_HZ + BAUD/2) / BAUD;
// Stop bit, eight data bits, then start bit in the shift register.
frame <= {1'b1, data, 1'b0};
tx <= 0;
''')
p('At 50 MHz and 115200 baud, TICKS is 434. The transmitter holds each bit for about 434 clock ticks. It sends a low start bit, eight data bits least-significant bit first, and a high stop bit. The idle wire is high. UART_TX is constrained to FPGA pin D4 and reaches the onboard USB-to-UART bridge.')
p('115200 baud means about 115200 bits per second on this binary link. With 8N1, each byte takes ten bits on the wire, so the theoretical payload rate is about 11520 bytes per second. A 184-byte report takes about 16 milliseconds. That is separate from the one-second snapshot period.')
p('The CPU does not wait for a character every time a cache hit occurs. Cache counters update locally; the reporting circuit sends a periodic copy. This is why a relatively slow UART can report a much faster processor.')

# Page 5
page('How Python receives and checks the data')
p('This shortened example uses the real parse_frame helper in capture_uart.py. Run it from outputs\\uart if you copy it into a separate file. The full capture script also saves every received line before parsing it.')
code('''
import serial
from capture_uart import parse_frame, HEADERS

with serial.Serial("COM10", 115200, timeout=1,
                   rtscts=False, dsrdtr=False) as port:
    while True:
        raw = port.readline()
        if not raw:
            continue
        try:
            values = parse_frame(raw.decode("ascii"))
        except (ValueError, UnicodeError):
            continue
        row = dict(zip(HEADERS, values))
        print(row["hits"], row["misses"])
''')
p('serial.Serial opens the COM port. PySerial defaults to eight data bits, no parity and one stop bit, matching 8N1. timeout=1 stops an empty read from waiting forever. readline collects bytes up to the newline; an empty result simply means no line arrived before the timeout.')
p('decode turns bytes into text. parse_frame checks the packet format, expected field widths and checksum, then converts the numbers. zip attaches readable column names to the returned values, so the rest of the code can use row["hits"] instead of remembering a column number.')
sub('The checksum and hexadecimal conversion')
code('''
payload, check = line.strip().rsplit(",", 1)
checksum = 0
for byte in payload.encode("ascii"):
    checksum ^= byte
if len(check) != 2 or checksum != int(check, 16):
    raise ValueError("checksum mismatch")
fields = payload.split(",")
hits = int(fields[5], 16)
misses = int(fields[6], 16)
''')
p('strip removes the line ending; it does not remove measurement fields. rsplit separates the final checksum from the payload. The XOR operates on the transmitted ASCII bytes. int(value, 16) converts hexadecimal text to an integer. A failed check excludes the line from analysis, while the original raw log remains available. XOR catches many accidental errors, but it is not cryptographic protection.')

# Page 6
page('How I keep only the important benchmark rows')
p('A packet is a report, not necessarily a new benchmark execution. A short benchmark can finish before the first report, then send the same frozen counters several times. Counting every PASS packet as another execution would inflate the sample count.')
p('For a timed repeated-run comparison, I keep one final PASS row per new run_id. I conservatively exclude the first observed run because it may have begun before my recording window. Its counters can still contain a complete measurement; excluding it keeps the timed observation rule consistent.')
code('''
finals = {}
for row in rows:
    if row["status"] != "PASS":
        continue
    if int(row["run_id"]) == first_observed_run:
        continue
    finals[int(row["run_id"])] = row
cleaned = [finals[k] for k in sorted(finals)]
''')
p('The dictionary is the useful part: writing another row under the same run ID replaces the older snapshot. A different run ID creates another entry, even if its hit and miss counts happen to be identical. This excerpt shows the core idea; the supplied trimming helper also rejects resets, mixed configurations and FAIL or TRAP reports.')
table(['Packet sequence','Run ID','Status','Action in a repeated-run summary'],[
 ['0','0','PASS','Exclude the first observed execution.'],['1','1','RUNNING','Wait for the completed result.'],['2','1','PASS','Keep provisionally.'],['3','1','PASS','Replace packet 2 for this same execution.'],['4','2','RUNNING','Wait for the completed result.'],['5','2','PASS','Keep as a second distinct execution.']],[1.1,.7,1.0,4.2])
p('The result contains two executions: run 1 from packet 3 and run 2 from packet 5. Do not deduplicate by hit count, miss count or packet sequence. Keep sessions separate when you reprogram or reset the board, because sequence and run numbers can restart.')
p('A FAIL or TRAP needs investigation; it should not quietly disappear while successful runs remain. For repeated captures, the existing experiment collector checks the workload, security configuration, sequence order, elapsed coverage and number of completed runs. Its original session metadata assumes POLICY=0, so record the actual replacement policy explicitly when studying other policies.')

# Page 7
page('Create the small analysis file')
p('The companion trim_uart_results.py takes a decoded CSV, keeps the completed independent runs and writes a new important CSV. The original capture is left untouched. Excel can open the important CSV directly.')
code(r'''
cd /d "C:\Users\SKANDA MK\Documents\Codex\2026-10-01\take\outputs\uart"
set "TOOLS=..\uart_capture_guide_20261123"
.venv\Scripts\python.exe "%TOOLS%\trim_uart_results.py" ^
  captures\YOUR_CAPTURE.csv --policy LRU
''')
p('Replace YOUR_CAPTURE.csv with the filename printed by the capture script. The helper creates YOUR_CAPTURE_important.csv and a small metadata JSON file. --policy records what you programmed; PICO3 does not transmit the replacement-policy ID, so Python cannot verify that label from the packet.')
p('For an intentional single completed execution, add --include-first. For a repeated 120-second experiment, leave that option off and enable AUTO_REPEAT. A file containing only repeated snapshots of one run is not a repeated-execution experiment.')
sub('The calculations after trimming')
code('''
accesses = hits + misses
hit_rate_percent = 100 * hits / accesses
elapsed_ms = 1000 * cycles / clock_hz
stall_percent = 100 * cache_stall_cycles / cycles
''')
p('The important CSV keeps the workload, policy label, security configuration, run ID, cycles, hits, misses, hit rate, evictions, writebacks, stalls, execution time and security counters. For an overall hit rate across runs, sum hits and misses first, then divide; do not average percentages when the runs contain different numbers of accesses.')
sub('Treat a live Adaptive trace differently')
p('For live activity, keep the time-ordered reports instead of reducing each run to one PASS row. The standalone cache demo reports RUNNING and uses run_id as a repeating demonstration-cycle number, so the benchmark-only trimming helper is not the right filter for that trace.')
code('''
# Use two rows from the same uninterrupted counter history.
dh = now["hits"] - previous["hits"]
dm = now["misses"] - previous["misses"]
interval_miss_rate = 100 * dm / (dh + dm) if dh + dm > 0 else None
''')
p('Start a new baseline when counters reset. A blank interval rate means there were no newly counted accesses, not a zero-percent miss rate. Once benchmark performance counters are frozen, zero deltas do not prove the cache itself is idle. One-second reports can also miss fast state changes; exact window histories need faster reports or event buffering.')

# Page 8
page('Saving files and explaining the method')
p('The full capture script first writes raw text, then a validated CSV row, then an Excel row. These are the relevant lines, shown as an excerpt rather than a standalone program.')
code('''
raw.write(data.decode("ascii", errors="replace"))
raw.flush()
row = parse_frame(data.decode("ascii"))
writer.writerow(row)
csvfile.flush()
sheet.append([str(x) if isinstance(x, int) and
              abs(x) > 999999999999999 else x for x in row])
book.save(output_path)
''')
p('Saving raw data before parsing keeps evidence of partial or rejected packets. CSV is easy to inspect and process again. Excel gives you a readable table. The large-integer check stores very long counters as text because Excel only preserves about 15 significant decimal digits. In the actual script, a try/except handles malformed lines and save errors.')
sub('A short explanation for a project discussion')
p('“My FPGA records cache events in hardware counters. A Verilog reporter snapshots the counters and sends a checksum-protected ASCII packet over UART at 115200 baud using 8N1. Python reads the virtual COM port, checks the packet and converts hexadecimal fields into numbers. I preserve the raw log, then keep one final PASS snapshot per independent execution for benchmark comparisons. For Adaptive activity, I keep the reports in time order and compare interval changes.”')
sub('If a capture does not look right')
table(['What you see','What to check'],[
 ['No serial rows','Check the powered board, PROG/UART cable, COM number and programmed UART-enabled top.'],['Port cannot open','Close other serial terminals and confirm the COM number has not changed.'],['Garbled text or rejected frames','Match 115200 and 8N1. A first partial line can be rejected normally; repeated failures need investigation.'],['Many identical PASS rows','Check run_id. You may be seeing repeated snapshots, or AUTO_REPEAT may be off.'],['Only one completed run remains','Use automatic repeats for a timed comparison, or --include-first for an intentional single run.']],[2.0,5.0])
sub('Where the behavior comes from')
p('Project files reviewed: rtl/soc_top.v, rtl/uart_metrics.v, rtl/uart_tx.v, rtl/nexys4ddr_uart_top.v, outputs/uart/uart.xdc, outputs/uart/capture_uart.py and outputs/experiments_20261109/experiment.py. The rtl paths are under PicoRV32_Project. The example packet is from the existing AES session dated November 9, 2026.')
p('The current packet does not contain native instruction counts, CPI/IPC, first-reference classifications or exact instantaneous security level. Those need extra fields or a different logging path. The separate replacement-policy and dynamic comparison workbooks were built from testbench records; this UART procedure is the path for collecting and identifying board logs.')

doc.save(HERE/'PicoRV32_UART_Data_Capture_Guide.docx')
print(HERE/'PicoRV32_UART_Data_Capture_Guide.docx')

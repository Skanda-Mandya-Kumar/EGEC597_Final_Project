"""Capture real FPGA PICO1 UART frames to CSV, raw text and Excel. No simulated data."""
import argparse
import csv
from datetime import datetime, timezone
from pathlib import Path
import time

HEADERS = ['received_utc','sequence','workload','status','cycles','hits','misses',
           'evictions','writebacks','cache_stall_cycles','clock_hz','accesses',
           'hit_rate_percent','miss_rate_percent','elapsed_ms','stall_percent','random_enabled','partition_enabled','security_transitions','suspicious_windows','partition_flushes','flush_writeback_lines','security_mode','run_id']

def parse_frame(line):
    payload, check = line.strip().rsplit(',', 1)
    checksum = 0
    for byte in payload.encode('ascii'):
        checksum ^= byte
    if len(check) != 2 or checksum != int(check, 16):
        raise ValueError('checksum mismatch')
    fields = payload.split(',')
    v3=fields[0]=='PICO3'
    extended=fields[0] in ('PICO2','PICO3')
    if not ((fields[0]=='PICO1' and len(fields)==11) or (fields[0]=='PICO2' and len(fields)==15) or (v3 and len(fields)==17)):
        raise ValueError('not a PICO1/PICO2/PICO3 frame')
    widths = [8,2,2,16,16,16,16,16,16,8]+([8]*4 if extended else [])+([2,8] if v3 else [])
    if any(len(f) != w for f,w in zip(fields[1:],widths)):
        raise ValueError('invalid field width')
    seq, workload, flags, cycles, hits, misses, evictions, wb, stalls, hz = [int(f,16) for f in fields[1:11]]
    security=[int(f,16) for f in fields[11:15]] if extended else [None]*4
    if flags & 2: status = 'TRAP'
    elif flags & 32: status = 'FAIL'
    elif flags & 16: status = 'PASS'
    elif flags & 8: status = 'MEASURED'
    elif flags & 4: status = 'RUNNING'
    else: status = 'BOOT'
    name = {1:'aes_like',2:'coremark',3:'embench_crc32',4:'adaptive_cache_demo'}.get(workload,f'unknown_{workload}')
    accesses = hits + misses
    return [datetime.now(timezone.utc).isoformat(),seq,name,status,cycles,hits,misses,
            evictions,wb,stalls,hz,accesses,
            100*hits/accesses if accesses else 0,100*misses/accesses if accesses else 0,
            1000*cycles/hz if hz else 0,100*stalls/cycles if cycles else 0,bool(flags & 64),bool(flags & 128),*security,*([int(f,16) for f in fields[15:17]] if v3 else [None,None])]

def main():
    import serial
    from serial.tools import list_ports
    from openpyxl import Workbook
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port',help='Windows port, e.g. COM5')
    parser.add_argument('--list-ports',action='store_true')
    parser.add_argument('--seconds',type=float,default=60,help='0 = until Ctrl+C')
    parser.add_argument('--label',default='fpga')
    parser.add_argument('--output',type=Path,default=Path(__file__).resolve().parent/'captures')
    args=parser.parse_args()
    if args.list_ports:
        for port in list_ports.comports(): print(port.device,port.description)
        return
    if not args.port: parser.error('--port is required; first use --list-ports')
    if args.seconds < 0: parser.error('--seconds must be nonnegative')
    args.output.mkdir(parents=True,exist_ok=True)
    label=''.join(c if c.isalnum() or c in '-_' else '_' for c in args.label)
    base=args.output/(label+'_'+datetime.now().strftime('%Y%m%d_%H%M%S'))
    book=Workbook(); sheet=book.active;sheet.title='FPGA measurements';sheet.append(HEADERS)
    sheet.freeze_panes='A2'
    for column in sheet.columns: sheet.column_dimensions[column[0].column_letter].width=22
    def save():
        try: book.save(base.with_suffix('.xlsx'))
        except PermissionError: print('Close the Excel workbook to allow saving. CSV is still being recorded.')
    count=0; rejected=0
    print('115200 baud, 8N1. Press CPU RESET on the FPGA to run again.')
    print('Saving to:',base)
    try:
        with serial.Serial(args.port,115200,timeout=1,rtscts=False,dsrdtr=False) as port, \
             base.with_suffix('.csv').open('w',newline='',encoding='utf-8') as csvfile, \
             base.with_suffix('.raw.txt').open('w',encoding='utf-8') as raw:
            writer=csv.writer(csvfile);writer.writerow(HEADERS);csvfile.flush()
            started=time.monotonic()
            while args.seconds==0 or time.monotonic()-started < args.seconds:
                data=port.readline()
                if not data: continue
                raw.write(data.decode('ascii',errors='replace'));raw.flush()
                try: row=parse_frame(data.decode('ascii'))
                except (ValueError,UnicodeError):
                    rejected+=1;continue
                writer.writerow(row);csvfile.flush()
                # Excel stores only 15 significant decimal digits: preserve larger integers as text.
                sheet.append([str(x) if isinstance(x,int) and abs(x)>999999999999999 else x for x in row])
                count+=1;save()
                print(f'{row[2]} {row[3]} hits={row[5]} misses={row[6]} hit%={row[12]:.3f}')
    except KeyboardInterrupt: pass
    except serial.SerialException as exc:
        print(f'Serial error: {exc}. Check COM number and close other serial terminals.')
    finally:
        sheet.auto_filter.ref=sheet.dimensions;save()
        print(f'Saved {count} actual FPGA rows; rejected frames: {rejected}. File: {base.with_suffix(".xlsx")}')

if __name__=='__main__': main()

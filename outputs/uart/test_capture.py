"""Parser tests use explicitly synthetic frames, never saved as FPGA results."""
from capture_uart import parse_frame

def frame(values):
    widths=[8,2,2,16,16,16,16,16,16,8]
    payload='PICO1,'+','.join(f'{v:0{w}X}' for v,w in zip(values,widths))
    check=0
    for b in payload.encode(): check^=b
    return f'{payload},{check:02X}\r\n'

values=[0,1,0x1d,1000,90,10,3,2,500,50000000]
row=parse_frame(frame(values))
assert row[2:4]==['aes_like','PASS']
assert row[5:10]==[90,10,3,2,500]
assert row[11:14]==[100,90.0,10.0]
assert row[14]==0.02 and row[15]==50.0
values[4]=2**64-1
assert parse_frame(frame(values))[5]==2**64-1
try: parse_frame(frame(values).replace('PICO1','PICO2'))
except ValueError: pass
else: raise AssertionError('bad checksum accepted')
print('PASS: decoder values, rates, 64-bit counts, and corrupted-frame rejection')

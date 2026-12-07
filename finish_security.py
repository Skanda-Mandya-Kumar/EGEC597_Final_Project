from pathlib import Path
root=Path(__file__).resolve().parent;r=root/'PicoRV32_Project'/'rtl'
f=r/'soc_top.v';t=f.read_text()
t=t.replace('if(req_random || POLICY==2) victim=lo_way+(rng%way_count);','''if(req_random || POLICY==2) begin
       // All divisors are elaboration constants: no variable-divider datapath.
       if(!req_partition) victim=rng%WAYS;
       else if(req_domain) victim=PARTITION_WAYS+(rng%(WAYS-PARTITION_WAYS));
       else victim=rng%PARTITION_WAYS;
      end''')
t=t.replace('reg [WAY_BITS-1:0] fifo [0:SETS-1];','reg [WAY_BITS-1:0] fifo [0:SETS-1],fifo_high [0:SETS-1];')
t=t.replace('fifo[s]<=0;', 'fifo[s]<=0;fifo_high[s]<=PARTITION_WAYS;')
t=t.replace('victim=fifo[req_set];','victim=(req_partition && req_domain) ? fifo_high[req_set] : fifo[req_set];')
a=t.index('      if(req_partition && !req_domain && selected==PARTITION_WAYS-1)');b=t.index(' state<=APPLY;',a)
t=t[:a]+'''      if(req_partition && req_domain) begin
       if(selected==WAYS-1) fifo_high[req_set]<=PARTITION_WAYS;
       else fifo_high[req_set]<=selected+1;
      end else if((req_partition && selected==PARTITION_WAYS-1) || selected==WAYS-1) fifo[req_set]<=0;
      else fifo[req_set]<=selected+1;'''+t[b:]
# Keep replacement metadata independent across partitions; ranks may have gaps but retain ordering.
t=t.replace('if(rank[(req_set)*WAYS+(w)]<old_rank)', 'if((!req_partition || (req_domain ? w>=PARTITION_WAYS : w<PARTITION_WAYS)) && rank[(req_set)*WAYS+(w)]<old_rank)')
# Reset replacement metadata during flush to discard old shared ordering.
t=t.replace('    SEC_FLUSH: begin\n', '''    SEC_FLUSH: begin
     if(flush_index<SETS*WAYS) begin
      rank[flush_index]<=flush_index%WAYS;
      fifo[flush_index/WAYS]<=0;fifo_high[flush_index/WAYS]<=PARTITION_WAYS;
     end
''')
f.write_text(t)
f=r/'nexys4ddr_uart_top.v';t=f.read_text().replace("status={2'b00,",'status={sec_partition,sec_random,');f.write_text(t)
f=root/'outputs'/'uart'/'capture_uart.py';t=f.read_text().replace("'elapsed_ms','stall_percent']", "'elapsed_ms','stall_percent','random_enabled','partition_enabled']")
t=t.replace('100*stalls/cycles if cycles else 0]', '100*stalls/cycles if cycles else 0,bool(flags & 64),bool(flags & 128)]')
f.write_text(t)
print('Constant-divisor victim selection, partition-local metadata, UART defense flags updated.')

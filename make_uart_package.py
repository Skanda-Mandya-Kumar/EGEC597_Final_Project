from pathlib import Path
import shutil

root=Path(__file__).resolve().parent
p=root/'PicoRV32_Project'
r=p/'rtl'
out=root/'outputs'/'uart'
out.mkdir(parents=True,exist_ok=True)
soc=r/'soc_top.v'
text=soc.read_text()
if 'output wire [63:0] perf_hits' not in text:
 shutil.copy2(soc,out/'soc_top_before_uart.v.bak')
 text=text.replace('output reg done);','''output reg done,
 output wire [63:0] perf_hits,perf_misses,perf_evictions,perf_writebacks,perf_stalls,
 output reg [63:0] perf_cycles,
 output reg perf_started,perf_frozen);''')
 pos=text.rfind('endmodule')
 text=text[:pos]+'''// Measure the firmware marker interval, excluding startup and validation.
 reg [63:0] base_hits,base_misses,base_evictions,base_writebacks,base_stalls;
 reg [63:0] end_hits,end_misses,end_evictions,end_writebacks,end_stalls;
 assign perf_hits=perf_frozen ? end_hits : (perf_started ? hits-base_hits : 64'd0);
 assign perf_misses=perf_frozen ? end_misses : (perf_started ? misses-base_misses : 64'd0);
 assign perf_evictions=perf_frozen ? end_evictions : (perf_started ? evictions-base_evictions : 64'd0);
 assign perf_writebacks=perf_frozen ? end_writebacks : (perf_started ? writebacks-base_writebacks : 64'd0);
 assign perf_stalls=perf_frozen ? end_stalls : (perf_started ? stall_cycles-base_stalls : 64'd0);
 always @(posedge clk) begin
  if(!resetn) begin
   perf_started<=0;perf_frozen<=0;perf_cycles<=0;
   base_hits<=0;base_misses<=0;base_evictions<=0;base_writebacks<=0;base_stalls<=0;
   end_hits<=0;end_misses<=0;end_evictions<=0;end_writebacks<=0;end_stalls<=0;
  end else begin
   if(perf_started && !perf_frozen) perf_cycles<=perf_cycles+1;
   if(v && !cacheable && io_ready && ws==4'b1111 && a==32'h10000008) begin
    if(wd==1) begin
     perf_started<=1;perf_frozen<=0;perf_cycles<=0;
     base_hits<=hits;base_misses<=misses;base_evictions<=evictions;
     base_writebacks<=writebacks;base_stalls<=stall_cycles;
    end
    if(wd==2 && perf_started && !perf_frozen) begin
     perf_frozen<=1;
     end_hits<=hits-base_hits;end_misses<=misses-base_misses;
     end_evictions<=evictions-base_evictions;
     end_writebacks<=writebacks-base_writebacks;end_stalls<=stall_cycles-base_stalls;
    end
   end
  end
 end
'''+text[pos:]
 soc.write_text(text)

(r/'uart_tx.v').write_text('''`timescale 1ns/1ps
module uart_tx #(parameter integer CLOCK_HZ=50000000,BAUD=115200)(
 input wire clk,resetn,start,input wire [7:0] data,
 output reg tx,output reg busy);
 localparam integer TICKS=(CLOCK_HZ+BAUD/2)/BAUD;
 reg [31:0] timer;
 reg [3:0] bitno;
 reg [9:0] frame;
 always @(posedge clk) begin
  if(!resetn) begin tx<=1;busy<=0;timer<=0;bitno<=0;frame<=10'h3ff;end
  else if(!busy) begin
   tx<=1;
   if(start) begin frame<={1'b1,data,1'b0};tx<=0;busy<=1;timer<=TICKS-1;bitno<=0;end
  end else if(timer!=0) timer<=timer-1;
  else if(bitno==9) begin busy<=0;tx<=1;end
  else begin bitno<=bitno+1;frame<={1'b1,frame[9:1]};tx<=frame[1];timer<=TICKS-1;end
 end
endmodule
''')
# Fixed ASCII hex fields avoid a costly hardware decimal divider.
fields=[('seq',8),('workload',2),('status',2),('cycles',16),('hits',16),('misses',16),('evictions',16),('writebacks',16),('stalls',16),('frequency',8)]
cases=[];idx=6
for name,width in fields:
 for digit in range(width):
  shift=(width-1-digit)*4
  cases.append(f"   {idx}: character=hexchar(s_{name} >> {shift});")
  idx+=1
 cases.append(f"   {idx}: character=8'h2c;");idx+=1
assert idx==132
(r/'uart_metrics.v').write_text('''`timescale 1ns/1ps
module uart_metrics #(parameter integer CLOCK_HZ=50000000,BAUD=115200,WORKLOAD_ID=1)(
 input wire clk,resetn,input wire [7:0] status,
 input wire [63:0] cycles,hits,misses,evictions,writebacks,stalls,
 output wire tx);
 reg [31:0] timer,sequence;
 reg sending,start;
 reg [7:0] position,checksum;
 wire busy;
 reg [31:0] s_seq,s_frequency;
 reg [7:0] s_workload,s_status;
 reg [63:0] s_cycles,s_hits,s_misses,s_evictions,s_writebacks,s_stalls;
 reg [7:0] character;
 function [7:0] hexchar;
 input [3:0] nibble;
 begin hexchar=nibble<10 ? 8'h30+nibble : 8'h41+nibble-10;end
 endfunction
 always @* begin
  character=8'h3f;
  case(position)
   0:character="P";1:character="I";2:character="C";3:character="O";4:character="1";5:character=",";
'''+ '\n'.join(cases)+'''
   132:character=hexchar(checksum[7:4]);
   133:character=hexchar(checksum[3:0]);
   134:character=13;135:character=10;
  endcase
 end
 uart_tx #(.CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD)) transmitter(
 .clk(clk),.resetn(resetn),.start(start),.data(character),.tx(tx),.busy(busy));
 always @(posedge clk) begin
  if(!resetn) begin
   timer<=0;sequence<=0;sending<=0;start<=0;position<=0;checksum<=0;
   s_seq<=0;s_frequency<=0;s_workload<=0;s_status<=0;
   s_cycles<=0;s_hits<=0;s_misses<=0;s_evictions<=0;s_writebacks<=0;s_stalls<=0;
  end else begin
   start<=0;
   if(timer<CLOCK_HZ-1) timer<=timer+1;
   if(!sending && timer==CLOCK_HZ-1) begin
    timer<=0;sending<=1;position<=0;checksum<=0;
    s_seq<=sequence;sequence<=sequence+1;s_workload<=WORKLOAD_ID;s_status<=status;
    s_frequency<=CLOCK_HZ;s_cycles<=cycles;s_hits<=hits;s_misses<=misses;
    s_evictions<=evictions;s_writebacks<=writebacks;s_stalls<=stalls;
   end
   if(sending && !busy && !start) start<=1;
   // start is consumed by the transmitter on this edge; character stays stable until here.
   if(start) begin
    if(position<=130) checksum<=checksum^character;
    if(position==135) sending<=0;
    else position<=position+1;
   end
  end
 end
endmodule
''')
(r/'nexys4ddr_uart_top.v').write_text('''`timescale 1ns/1ps
module nexys4ddr_uart_top #(
 parameter integer WORKLOAD_ID=1,SETS=16,WAYS=4,LINE_BYTES=16,POLICY=0,MEMORY_LATENCY=10,
 parameter FIRMWARE_FILE=""
)(input wire CLK100MHZ,CPU_RESETN,output wire [7:0] LED,output wire UART_TX);
 wire clk,locked;
 clk_50m clock_generator(.clk_in1(CLK100MHZ),.reset(!CPU_RESETN),.clk_out1(clk),.locked(locked));
 wire reset_request=CPU_RESETN && locked;
 (* ASYNC_REG="TRUE" *) reg [3:0] reset_pipe=0;
 always @(posedge clk or negedge reset_request)
  if(!reset_request) reset_pipe<=0;else reset_pipe<={reset_pipe[2:0],1'b1};
 wire resetn=reset_pipe[3];
 wire trap,done,started,frozen;
 wire [31:0] result;
 wire [63:0] hits,misses,evictions,writebacks,stalls,cycles;
 soc_top #(.SETS(SETS),.WAYS(WAYS),.LINE_BYTES(LINE_BYTES),.POLICY(POLICY),
 .MEMORY_LATENCY(MEMORY_LATENCY),.MEMORY_BYTES(131072),.FIRMWARE_FILE(FIRMWARE_FILE)) system(
 .clk(clk),.resetn(resetn),.trap(trap),.result(result),.done(done),
 .perf_hits(hits),.perf_misses(misses),.perf_evictions(evictions),.perf_writebacks(writebacks),
 .perf_stalls(stalls),.perf_cycles(cycles),.perf_started(started),.perf_frozen(frozen));
 wire [7:0] status={2'b00,(done && result!=0),(done && result==0),frozen,started,trap,done};
 uart_metrics #(.WORKLOAD_ID(WORKLOAD_ID)) reporter(.clk(clk),.resetn(resetn),.status(status),
 .cycles(cycles),.hits(hits),.misses(misses),.evictions(evictions),.writebacks(writebacks),.stalls(stalls),.tx(UART_TX));
 assign LED[0]=done && result==0;
 assign LED[1]=done && result!=0;
 assign LED[2]=trap;
 assign LED[3]=resetn && !done && !trap;
 assign LED[7:4]=WORKLOAD_ID;
endmodule
''')
for name,folder,num in [('aes','aes_like',1),('coremark','coremark',2),('embench','embench_crc32',3)]:
 firmware=(p/'benchmarks'/'fpga_images'/folder/'firmware.mem').as_posix()
 assert Path(firmware).exists(),firmware
 (r/f'nexys4ddr_{name}_uart_top.v').write_text(f'''module nexys4ddr_{name}_uart_top(
 input wire CLK100MHZ,CPU_RESETN,output wire [7:0] LED,output wire UART_TX);
 nexys4ddr_uart_top #(.WORKLOAD_ID({num}),.FIRMWARE_FILE("{firmware}")) board_system(
 .CLK100MHZ(CLK100MHZ),.CPU_RESETN(CPU_RESETN),.LED(LED),.UART_TX(UART_TX));
endmodule
''')
(p/'constraints'/'uart.xdc').write_text('''# Nexys 4 DDR: FPGA TX -> FTDI RX, official signal UART_RXD_OUT.
set_property -dict {PACKAGE_PIN D4 IOSTANDARD LVCMOS33} [get_ports UART_TX]
# UART receiver is asynchronous to the FPGA clock.
set_false_path -to [get_ports UART_TX]
''')
(out/'setup_uart.tcl').write_text('''# Run in the Tcl Console of the OPEN existing Vivado project.
set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project}
foreach name {soc_top uart_tx uart_metrics nexys4ddr_uart_top nexys4ddr_aes_uart_top nexys4ddr_coremark_uart_top nexys4ddr_embench_uart_top} {
 set f [file join $root rtl ${name}.v]
 if {[llength [get_files -quiet [list $f]]] == 0} {add_files -norecurse [list $f]}
}
set xdc [file join $root constraints uart.xdc]
if {[llength [get_files -quiet [list $xdc]]] == 0} {add_files -fileset constrs_1 -norecurse [list $xdc]}
if {[llength [get_ips -quiet clk_50m]] == 0} {
 create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_50m
}
set_property -dict [list CONFIG.PRIM_IN_FREQ {100.000} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {50.000} CONFIG.USE_RESET {true} CONFIG.RESET_TYPE {ACTIVE_HIGH} CONFIG.USE_LOCKED {true}] [get_ips clk_50m]
generate_target all [get_ips clk_50m]
set_property top nexys4ddr_aes_uart_top [get_filesets sources_1]
update_compile_order -fileset sources_1
puts {UART setup complete. AES selected. Reset synthesis and rebuild.}
''')
print('UART RTL, measurement ports, constraints, and setup Tcl created.')



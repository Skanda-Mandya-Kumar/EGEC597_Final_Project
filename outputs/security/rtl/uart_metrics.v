`timescale 1ns/1ps
module uart_metrics #(parameter integer CLOCK_HZ=50000000,BAUD=115200,WORKLOAD_ID=1,SECURITY_REPORT=0,MODE_ID=0)(
 input wire clk,resetn,input wire [7:0] status,
 input wire [63:0] cycles,hits,misses,evictions,writebacks,stalls,
 input wire [31:0] transitions,suspicious_windows,flushes,flush_writebacks,
 input wire [31:0] run_id,
 output wire tx);
 reg [31:0] timer,sequence;
 reg sending,start;
 reg [7:0] position,checksum;
 wire busy;
 reg [31:0] s_seq,s_frequency,s_transitions,s_suspicious,s_flushes,s_flush_wb,s_run_id;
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
   0:character="P";1:character="I";2:character="C";3:character="O";4:character=SECURITY_REPORT==2 ? "3" : (SECURITY_REPORT ? "2" : "1");5:character=",";
   6: character=hexchar(s_seq >> 28);
   7: character=hexchar(s_seq >> 24);
   8: character=hexchar(s_seq >> 20);
   9: character=hexchar(s_seq >> 16);
   10: character=hexchar(s_seq >> 12);
   11: character=hexchar(s_seq >> 8);
   12: character=hexchar(s_seq >> 4);
   13: character=hexchar(s_seq >> 0);
   14: character=8'h2c;
   15: character=hexchar(s_workload >> 4);
   16: character=hexchar(s_workload >> 0);
   17: character=8'h2c;
   18: character=hexchar(s_status >> 4);
   19: character=hexchar(s_status >> 0);
   20: character=8'h2c;
   21: character=hexchar(s_cycles >> 60);
   22: character=hexchar(s_cycles >> 56);
   23: character=hexchar(s_cycles >> 52);
   24: character=hexchar(s_cycles >> 48);
   25: character=hexchar(s_cycles >> 44);
   26: character=hexchar(s_cycles >> 40);
   27: character=hexchar(s_cycles >> 36);
   28: character=hexchar(s_cycles >> 32);
   29: character=hexchar(s_cycles >> 28);
   30: character=hexchar(s_cycles >> 24);
   31: character=hexchar(s_cycles >> 20);
   32: character=hexchar(s_cycles >> 16);
   33: character=hexchar(s_cycles >> 12);
   34: character=hexchar(s_cycles >> 8);
   35: character=hexchar(s_cycles >> 4);
   36: character=hexchar(s_cycles >> 0);
   37: character=8'h2c;
   38: character=hexchar(s_hits >> 60);
   39: character=hexchar(s_hits >> 56);
   40: character=hexchar(s_hits >> 52);
   41: character=hexchar(s_hits >> 48);
   42: character=hexchar(s_hits >> 44);
   43: character=hexchar(s_hits >> 40);
   44: character=hexchar(s_hits >> 36);
   45: character=hexchar(s_hits >> 32);
   46: character=hexchar(s_hits >> 28);
   47: character=hexchar(s_hits >> 24);
   48: character=hexchar(s_hits >> 20);
   49: character=hexchar(s_hits >> 16);
   50: character=hexchar(s_hits >> 12);
   51: character=hexchar(s_hits >> 8);
   52: character=hexchar(s_hits >> 4);
   53: character=hexchar(s_hits >> 0);
   54: character=8'h2c;
   55: character=hexchar(s_misses >> 60);
   56: character=hexchar(s_misses >> 56);
   57: character=hexchar(s_misses >> 52);
   58: character=hexchar(s_misses >> 48);
   59: character=hexchar(s_misses >> 44);
   60: character=hexchar(s_misses >> 40);
   61: character=hexchar(s_misses >> 36);
   62: character=hexchar(s_misses >> 32);
   63: character=hexchar(s_misses >> 28);
   64: character=hexchar(s_misses >> 24);
   65: character=hexchar(s_misses >> 20);
   66: character=hexchar(s_misses >> 16);
   67: character=hexchar(s_misses >> 12);
   68: character=hexchar(s_misses >> 8);
   69: character=hexchar(s_misses >> 4);
   70: character=hexchar(s_misses >> 0);
   71: character=8'h2c;
   72: character=hexchar(s_evictions >> 60);
   73: character=hexchar(s_evictions >> 56);
   74: character=hexchar(s_evictions >> 52);
   75: character=hexchar(s_evictions >> 48);
   76: character=hexchar(s_evictions >> 44);
   77: character=hexchar(s_evictions >> 40);
   78: character=hexchar(s_evictions >> 36);
   79: character=hexchar(s_evictions >> 32);
   80: character=hexchar(s_evictions >> 28);
   81: character=hexchar(s_evictions >> 24);
   82: character=hexchar(s_evictions >> 20);
   83: character=hexchar(s_evictions >> 16);
   84: character=hexchar(s_evictions >> 12);
   85: character=hexchar(s_evictions >> 8);
   86: character=hexchar(s_evictions >> 4);
   87: character=hexchar(s_evictions >> 0);
   88: character=8'h2c;
   89: character=hexchar(s_writebacks >> 60);
   90: character=hexchar(s_writebacks >> 56);
   91: character=hexchar(s_writebacks >> 52);
   92: character=hexchar(s_writebacks >> 48);
   93: character=hexchar(s_writebacks >> 44);
   94: character=hexchar(s_writebacks >> 40);
   95: character=hexchar(s_writebacks >> 36);
   96: character=hexchar(s_writebacks >> 32);
   97: character=hexchar(s_writebacks >> 28);
   98: character=hexchar(s_writebacks >> 24);
   99: character=hexchar(s_writebacks >> 20);
   100: character=hexchar(s_writebacks >> 16);
   101: character=hexchar(s_writebacks >> 12);
   102: character=hexchar(s_writebacks >> 8);
   103: character=hexchar(s_writebacks >> 4);
   104: character=hexchar(s_writebacks >> 0);
   105: character=8'h2c;
   106: character=hexchar(s_stalls >> 60);
   107: character=hexchar(s_stalls >> 56);
   108: character=hexchar(s_stalls >> 52);
   109: character=hexchar(s_stalls >> 48);
   110: character=hexchar(s_stalls >> 44);
   111: character=hexchar(s_stalls >> 40);
   112: character=hexchar(s_stalls >> 36);
   113: character=hexchar(s_stalls >> 32);
   114: character=hexchar(s_stalls >> 28);
   115: character=hexchar(s_stalls >> 24);
   116: character=hexchar(s_stalls >> 20);
   117: character=hexchar(s_stalls >> 16);
   118: character=hexchar(s_stalls >> 12);
   119: character=hexchar(s_stalls >> 8);
   120: character=hexchar(s_stalls >> 4);
   121: character=hexchar(s_stalls >> 0);
   122: character=8'h2c;
   123: character=hexchar(s_frequency >> 28);
   124: character=hexchar(s_frequency >> 24);
   125: character=hexchar(s_frequency >> 20);
   126: character=hexchar(s_frequency >> 16);
   127: character=hexchar(s_frequency >> 12);
   128: character=hexchar(s_frequency >> 8);
   129: character=hexchar(s_frequency >> 4);
   130: character=hexchar(s_frequency >> 0);
   131: character=8'h2c;
   132:character=SECURITY_REPORT ? hexchar(s_transitions >> 28) : hexchar(checksum[7:4]);
   133:character=SECURITY_REPORT ? hexchar(s_transitions >> 24) : hexchar(checksum[3:0]);
   134:character=SECURITY_REPORT ? hexchar(s_transitions >> 20) : 8'd13;
   135:character=SECURITY_REPORT ? hexchar(s_transitions >> 16) : 8'd10;
   136:character=SECURITY_REPORT ? hexchar(s_transitions >> 12) : 8'd0;
   137:character=SECURITY_REPORT ? hexchar(s_transitions >> 8) : 8'd0;
   138:character=SECURITY_REPORT ? hexchar(s_transitions >> 4) : 8'd0;
   139:character=SECURITY_REPORT ? hexchar(s_transitions >> 0) : 8'd0;
   140:character=8'h2c;
   141:character=SECURITY_REPORT ? hexchar(s_suspicious >> 28) : 8'd0;
   142:character=SECURITY_REPORT ? hexchar(s_suspicious >> 24) : 8'd0;
   143:character=SECURITY_REPORT ? hexchar(s_suspicious >> 20) : 8'd0;
   144:character=SECURITY_REPORT ? hexchar(s_suspicious >> 16) : 8'd0;
   145:character=SECURITY_REPORT ? hexchar(s_suspicious >> 12) : 8'd0;
   146:character=SECURITY_REPORT ? hexchar(s_suspicious >> 8) : 8'd0;
   147:character=SECURITY_REPORT ? hexchar(s_suspicious >> 4) : 8'd0;
   148:character=SECURITY_REPORT ? hexchar(s_suspicious >> 0) : 8'd0;
   149:character=8'h2c;
   150:character=SECURITY_REPORT ? hexchar(s_flushes >> 28) : 8'd0;
   151:character=SECURITY_REPORT ? hexchar(s_flushes >> 24) : 8'd0;
   152:character=SECURITY_REPORT ? hexchar(s_flushes >> 20) : 8'd0;
   153:character=SECURITY_REPORT ? hexchar(s_flushes >> 16) : 8'd0;
   154:character=SECURITY_REPORT ? hexchar(s_flushes >> 12) : 8'd0;
   155:character=SECURITY_REPORT ? hexchar(s_flushes >> 8) : 8'd0;
   156:character=SECURITY_REPORT ? hexchar(s_flushes >> 4) : 8'd0;
   157:character=SECURITY_REPORT ? hexchar(s_flushes >> 0) : 8'd0;
   158:character=8'h2c;
   159:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 28) : 8'd0;
   160:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 24) : 8'd0;
   161:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 20) : 8'd0;
   162:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 16) : 8'd0;
   163:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 12) : 8'd0;
   164:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 8) : 8'd0;
   165:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 4) : 8'd0;
   166:character=SECURITY_REPORT ? hexchar(s_flush_wb >> 0) : 8'd0;
   167:character=8'h2c;
   168:character=SECURITY_REPORT==2 ? hexchar(MODE_ID >> 4) : hexchar(checksum[7:4]);
   169:character=SECURITY_REPORT==2 ? hexchar(MODE_ID) : hexchar(checksum[3:0]);
   170:character=SECURITY_REPORT==2 ? 8'h2c : 8'd13;
   171:character=SECURITY_REPORT==2 ? hexchar(s_run_id >> 28) : 8'd10;
   172:character=hexchar(s_run_id >> 24);
   173:character=hexchar(s_run_id >> 20);
   174:character=hexchar(s_run_id >> 16);
   175:character=hexchar(s_run_id >> 12);
   176:character=hexchar(s_run_id >> 8);
   177:character=hexchar(s_run_id >> 4);
   178:character=hexchar(s_run_id >> 0);
   179:character=8'h2c;
   180:character=hexchar(checksum[7:4]);
   181:character=hexchar(checksum[3:0]);
   182:character=13;183:character=10;
  endcase
 end
 uart_tx #(.CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD)) transmitter(
 .clk(clk),.resetn(resetn),.start(start),.data(character),.tx(tx),.busy(busy));
 always @(posedge clk) begin
  if(!resetn) begin
   timer<=0;sequence<=0;sending<=0;start<=0;position<=0;checksum<=0;
   s_run_id<=0;s_transitions<=0;s_suspicious<=0;s_flushes<=0;s_flush_wb<=0;
   s_seq<=0;s_frequency<=0;s_workload<=0;s_status<=0;
   s_cycles<=0;s_hits<=0;s_misses<=0;s_evictions<=0;s_writebacks<=0;s_stalls<=0;
  end else begin
   start<=0;
   if(timer<CLOCK_HZ-1) timer<=timer+1;
   if(!sending && timer==CLOCK_HZ-1) begin
    timer<=0;sending<=1;position<=0;checksum<=0;
    s_seq<=sequence;sequence<=sequence+1;s_workload<=WORKLOAD_ID;s_status<=status;
    s_run_id<=run_id;s_transitions<=transitions;s_suspicious<=suspicious_windows;s_flushes<=flushes;s_flush_wb<=flush_writebacks;
    s_frequency<=CLOCK_HZ;s_cycles<=cycles;s_hits<=hits;s_misses<=misses;
    s_evictions<=evictions;s_writebacks<=writebacks;s_stalls<=stalls;
   end
   if(sending && !busy && !start) start<=1;
   // start is consumed by the transmitter on this edge; character stays stable until here.
   if(start) begin
    if(position<=(SECURITY_REPORT==2 ? 178 : (SECURITY_REPORT ? 166 : 130))) checksum<=checksum^character;
    if(position==(SECURITY_REPORT==2 ? 183 : (SECURITY_REPORT ? 171 : 135))) sending<=0;
    else position<=position+1;
   end
  end
 end
endmodule

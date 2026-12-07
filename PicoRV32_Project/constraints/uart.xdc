# Nexys 4 DDR: FPGA TX -> FTDI RX, official signal UART_RXD_OUT.
set_property -dict {PACKAGE_PIN D4 IOSTANDARD LVCMOS33} [get_ports UART_TX]
# UART receiver is asynchronous to the FPGA clock.
set_false_path -to [get_ports UART_TX]

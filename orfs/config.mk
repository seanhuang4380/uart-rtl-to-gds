export DESIGN_NAME = uart
export PLATFORM    = sky130hd

export VERILOG_FILES = /work/uart/uart.v \
						/work/uart/fifo.v \
						/work/uart/uart_rx.v \
						/work/uart/uart_tx.v \
						/work/uart/uart_regs.v \
						/work/uart/baud_gen.v
export SDC_FILE      = /work/orfs/constraints.sdc

export CORE_UTILIZATION = 38
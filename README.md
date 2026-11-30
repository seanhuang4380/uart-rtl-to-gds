# uart-rtl-to-gds
An 8N1 UART peripheral, designed in Verilog and taken from RTL to GDSII on the SkyWater 130 nm open source PDK. 
- DRC and LVS clean
- fmax ~323 MHz, ~19,600 µm² cell area

The final layout:

![Final routed layout of the UART in sky130](docs/images/final_routing.webp)


## Design
- Blocks: baud generator, transmitter, receiver, two 16 byte FIFOs, register block
- Register map table: 

```
0x00 TXDATA  W   pushes write_data[7:0] into the TX FIFO
0x04 RXDATA  R   read shows the RX FIFO head;
0x08 STATUS  R   {26'b0, overrun_err, framing_err, rx_empty, rx_full, tx_empty, tx_full}
0x0C CTRL    R/W {30'b0, rx_enable, tx_enable}   reset: both enabled
0x10 BAUDDIV R/W {16'b0, divisor}   reset: 27 (115200 baud at 50 MHz)
```

- Specs: 50 MHz clock, 115200 default baud rate, async active high reset

## Verification
- Self checking testbenches for the baud gen, TX, RX, and UART
- Tools: Icarus Verilog, Verilator lint and GTKWave

## ASIC
- Yosys for synthesis, OpenROAD-flow-scripts for placing and routing, GDSII using the SkyWater sky130hd cell library 

## Signoff
- DRC: 0 violations (metal, via and grid rules), though FEOL checks are off by default in ORFS (sky130 cells are already verified) 
- LVS: netlists match

## Max Clock Frequency
I lowered the clock period until right before slack becomes negative (barely meeting timing) 

| Clock period | Frequency | Worst slack | Result |
|---|---|---|---|
| 4.0 ns | 250 MHz | +0.45 ns | pass |
| 3.5 ns | 286 MHz | +0.02 ns | pass |
| 3.1 ns | 323 MHz | +0.03 ns | pass |
| 3.0 ns | 333 MHz | −0.00 ns | fail |

- At 50 MHz, critical path was the input -> output path (addr to read_data)
- At 323 MHz, critical path was the RX path (FIFO to read_data) 
- Power increased 6.5x (1.57 to 10.25 mW); clock increased 6.45x
- Area increased by 3%
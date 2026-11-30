/*
UART Register Block
- holds the settings registers
- handles FIFO push/pop
- Register ports mirrors processor's DataMem
- Register map:
    0x00 TXDATA  W   pushes write_data[7:0] into the TX FIFO
    0x04 RXDATA  R   read shows the RX FIFO head;
    0x08 STATUS  R   {26'b0, overrun_err, framing_err, rx_empty, rx_full, tx_empty, tx_full}
    0x0C CTRL    R/W {30'b0, rx_enable, tx_enable}   reset: both enabled
    0x10 BAUDDIV R/W {16'b0, divisor}   reset: 27 (115200 baud at 50 MHz)
- uart tx_enable and rx_ enable to gate TX and RX.
*/

`default_nettype none
`timescale 1ns / 1ps

module uart_regs (
    input wire clk,
    input wire reset,

    // CPUbus
    input wire [4:0] addr, // opcode 
    input wire [31:0] write_data,
    input wire MemRead,
    input wire MemWrite,
    output reg [31:0] read_data,

    // TX FIFO
    input wire tx_full,
    input wire tx_empty,
    output wire tx_push,
    output wire [7:0] tx_wr_data,

    // RX FIFO
    input wire [7:0] rx_rd_data,
    input wire rx_full,
    input wire rx_empty,
    output wire rx_pop,

    // uart_rx error flags
    input wire framing_err,
    input wire overrun_err,

    // settings
    output reg [15:0] divisor,
    output reg tx_enable,
    output reg rx_enable
);

    // register offsets
    localparam [4:0] TXDATA = 5'h00,
                     RXDATA = 5'h04,
                     STATUS = 5'h08,
                     CTRL = 5'h0C,
                     BAUDDIV = 5'h10;

    // address decode
    assign tx_push = MemWrite && (addr == TXDATA);
    assign tx_wr_data = write_data[7:0]; // bus is 32 bits; a UART byte is 8 LSB ones
    assign rx_pop = MemRead && (addr == RXDATA);

    // write is synchronous
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            divisor <= 16'd27; // 115200 default baud rate
            tx_enable <= 1'b1;
            rx_enable <= 1'b1;
        end else if (MemWrite) begin
            case (addr)
                CTRL: begin
                    tx_enable <= write_data[0];
                    rx_enable <= write_data[1];
                end
                BAUDDIV: divisor <= write_data[15:0];
                default: ; // TXDATA handled by tx_push; others read-only
            endcase
        end
    end

    // read is asynchronous 
    always @(*) begin
        read_data = 32'd0;
        case (addr)
            RXDATA: read_data = {24'd0, rx_rd_data};
            STATUS: read_data = {26'd0, overrun_err, framing_err, rx_empty, rx_full, tx_empty, tx_full};
            CTRL: read_data = {30'd0, rx_enable, tx_enable};
            BAUDDIV: read_data = {16'd0, divisor};
            default: read_data = 32'd0; // TXDATA is write-only; unmapped reads 0
        endcase
    end

    // upper write_data bits never used
    wire unused_ok = &{1'b0, write_data[31:16]};

endmodule

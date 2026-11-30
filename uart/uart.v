/*
UART
tx_enable and rx_enable gate tx_empty and rx
*/

`default_nettype none
`timescale 1ns / 1ps

module uart(
    input  wire        clk,
    input  wire        reset,
    input  wire [31:0] write_data,
    input  wire [4:0]  addr,
    input  wire        MemWrite,
    input  wire        MemRead,
    input  wire        rx,
    output wire        tx,
    output wire [31:0] read_data
);

    wire tick;
    wire tx_full;
    wire tx_empty;
    wire tx_push;
    wire [7:0] tx_wr_data;
    wire [7:0] rx_rd_data;
    wire rx_full;
    wire rx_empty;
    wire rx_pop;
    wire framing_err;
    wire overrun_err; 
    wire [15:0] divisor;
    wire tx_enable;
    wire rx_enable;
    wire tx_pop;
    wire [7:0] tx_rd_data;
    wire tx_busy;
    wire rx_push;
    wire [7:0] rx_data;

    wire en_tx;
    wire en_rx;

    assign en_tx = tx_empty || !tx_enable;
    assign en_rx = rx || !rx_enable;

    uart_regs regs (
        .clk          (clk),
        .reset        (reset),
        .addr         (addr),          // in  [4:0]
        .write_data   (write_data),    // in  [31:0]
        .MemRead      (MemRead),       // in
        .MemWrite     (MemWrite),      // in
        .read_data    (read_data),     // out [31:0]
        .tx_full      (tx_full),       // in
        .tx_empty     (tx_empty),      // in
        .tx_push      (tx_push),       // out
        .tx_wr_data   (tx_wr_data),    // out [7:0]
        .rx_rd_data   (rx_rd_data),    // in  [7:0]
        .rx_full      (rx_full),       // in
        .rx_empty     (rx_empty),      // in
        .rx_pop       (rx_pop),        // out
        .framing_err  (framing_err),   // in
        .overrun_err  (overrun_err),   // in
        .divisor      (divisor),       // out [15:0]
        .tx_enable    (tx_enable),     // out
        .rx_enable    (rx_enable)      // out
    );

    baud_gen baud (
        .clk          (clk),
        .reset        (reset),
        .divisor      (divisor),       // in  [15:0]
        .tick         (tick)           // out
    );

    fifo tx_fifo (
        .clk          (clk),
        .reset        (reset),
        .push         (tx_push),       // in
        .wr_data      (tx_wr_data),    // in  [7:0]
        .pop          (tx_pop),        // in
        .rd_data      (tx_rd_data),    // out [7:0]
        .full         (tx_full),       // out
        .empty        (tx_empty)       // out
    );

    uart_tx transmitter (
        .clk          (clk),
        .reset        (reset),
        .tick         (tick),          // in
        .empty        (en_tx),      // in
        .data         (tx_rd_data),    // in  [7:0]
        .pop          (tx_pop),        // out
        .tx           (tx),            // out
        .busy         (tx_busy)        // out
    );

    fifo rx_fifo (
        .clk          (clk),
        .reset        (reset),
        .push         (rx_push),       // in
        .wr_data      (rx_data),       // in  [7:0]
        .pop          (rx_pop),        // in
        .rd_data      (rx_rd_data),    // out [7:0]
        .full         (rx_full),       // out
        .empty        (rx_empty)       // out
    );

    uart_rx receiver (
        .clk          (clk),
        .reset        (reset),
        .rx           (en_rx),            // in
        .tick         (tick),          // in
        .full         (rx_full),       // in
        .data         (rx_data),       // out [7:0]
        .push         (rx_push),       // out
        .framing_err  (framing_err),   // out
        .overrun_err  (overrun_err)    // out
    );

endmodule // uart

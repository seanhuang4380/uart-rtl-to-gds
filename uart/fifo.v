/*
Synchronous FIFO: 8 bits wide x 16 deep; first word falls through
- implemented as circular array
- rd_data returns oldest byte (the head) while !empty; 
- pop increments rd_ptr.
- Pointers are 5 bits: low 4 bits pick the slot, MSB bit records laps.
        MSB bit different: full
        MSB bit same: empty
- push while full and pop while empty are ignored
- Used twice in the UART: TX FIFO (CPU pushes, uart_tx pops) and RX FIFO (uart_rx pushes, CPU pops).
*/

`default_nettype none
`timescale 1ns / 1ps

module fifo (
    input  wire clk,
    input  wire reset,
    input  wire push,
    input  wire [7:0] wr_data,
    input  wire pop,
    output wire [7:0] rd_data,
    output wire full,
    output wire empty
);

    reg [7:0] mem [0:15];
    reg [4:0] wr_ptr, rd_ptr;
    integer i;

    wire do_push = push && !full;
    wire do_pop = pop && !empty;

    assign empty = (wr_ptr == rd_ptr);
    assign full = (wr_ptr[3:0] == rd_ptr[3:0]) && (wr_ptr[4] != rd_ptr[4]);
    assign rd_data = mem[rd_ptr[3:0]]; // read is combinational

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            wr_ptr <= 5'd0;
            rd_ptr <= 5'd0;

            for (i = 0; i < 16; i = i + 1)
                mem[i] <= 8'd0; // make sure data is never X
        end else begin
            if (do_push) begin
                mem[wr_ptr[3:0]] <= wr_data;
                wr_ptr <= wr_ptr + 5'd1;
            end

            if (do_pop)
                rd_ptr <= rd_ptr + 5'd1;
        end
    end

endmodule // fifo

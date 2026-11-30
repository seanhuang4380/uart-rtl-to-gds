/*
UART Transmitter
tx holds 10 bits (1 byte + start bit + stop bit) at a time. 
Copies incoming data in one cycle, then asserts busy until the msg has been transmitted.
If msg is not 0, tx transmits every 16 ticks.
Protocol: negedge (0 bit) to signal start of the msg, then 8 bits of msg, then posedge (1 bit) to signal end of msg.
*/

`default_nettype none
`timescale 1ns / 1ps

module uart_tx(
    input wire clk,
    input wire tick,
    input wire reset,
    input wire empty,
    input wire [7:0] data,
    output reg pop,
    output reg tx, 
    output reg busy
);
    reg [9:0] msg;
    reg [3:0] count; // keep track of number of ticks. 16 ticks = 4 bits

    always @(posedge clk or posedge reset) begin // receive from queue
        if (reset) begin
            msg[9:0] <= 10'b0;
            tx <= 1'b1; // default state is high (unlike all other vars)
            busy <= 1'b0;
            count <= 4'b0;
            pop <= 1'b0;
        end else begin 
            pop <= 1'b0; // pop should only be asserted for one cycle
            
            if (tick) begin
                count <= count + 4'b1;
            end

            if (!empty && !busy && tick && (count == 4'b0)) begin // if msg empty and there is something to receive
                msg[9:0] <= {1'b1, data[7:0], 1'b0};
                pop <= 1'b1;
                busy <= 1'b1;
                count <= 4'b0;
            end else if (busy && tick && (count == 4'b0)) begin // if something in msg, transmit LSB bit
                if (msg == 10'b0) begin
                    busy <= 1'b0;
                end else begin
                    tx <= msg[0];
                    msg <= msg >> 1;
                end
            end
        end
    end


endmodule // uart_tx

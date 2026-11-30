/*
UART Receiver
Protocol: waits for start bit from tx (0), receives 8 bits, then expects stop bit (1)
- After receiving start bit, checks 8 ticks later to make sure start bit is still 0
    if not, rx assumes glitch and returns to idle
- First bit is sampled from the middle of the first incoming data bit (8 ticks after it's transmitted)
- subsequeunt bits are sampled 16 ticks apart
- Since ticks is allowed to wrap, the last tick (1111) stays for one cycle after msg is received. Adding 'tick'
    to each check ensures action is taken only when when ticks and tick overlap.
*/

`default_nettype none
`timescale 1ns / 1ps

module uart_rx(
    input wire clk,
    input wire reset,
    input wire rx,
    input wire tick,
    input wire full,
    output reg [7:0] data,
    output reg push,
    output reg framing_err,
    output reg overrun_err
);

    reg [3:0] ticks; // tick counter
    reg [2:0] bits; // counts number of bits currently in data
    reg [1:0] state; // state register

    reg rx_meta;
    reg rx_sync;

    localparam[1:0] IDLE = 2'b00,
                    START = 2'b01,
                    DATA = 2'b10,
                    STOP = 2'b11;

    // FSM
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
            data <= 8'b0;
            push <= 1'b0;
            framing_err <= 1'b0;
            overrun_err <= 1'b0;
            bits <= 3'b0;
            ticks <= 4'b0;
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
            
        end else begin
            if (tick == 1'b1) begin
                ticks <= ticks + 4'b1;
            end

            rx_meta <= rx;
            rx_sync <= rx_meta; // tx and rx are on different clks, so use two registers to ensure rx is stable before reading

            push <= 1'b0; // only pulses (signals high for one cycle) have defaults

            case (state)
                IDLE: begin
                    if (rx_sync == 1'b0) begin
                        state <= START;
                    end
                    ticks <= 4'b0;
                end
                START: 
                    if (tick && ticks == 4'd8 && rx_sync == 1'b0) begin
                        state <= DATA;
                    end else if (tick && ticks == 4'd8) begin
                        state <= IDLE;
                    end
                DATA:
                    if (tick && ticks == 4'd8 && bits == 3'd7) begin
                        data <= {rx_sync, data[7:1]};
                        state <= STOP;
                    end else if (tick && ticks == 4'd8) begin
                        data <= {rx_sync, data[7:1]};
                        bits <= bits + 3'b1;
                    end
                STOP:
                    if (tick && ticks == 4'd8) begin
                        state <= IDLE;
                        bits <= 3'b0; // only bit counter (not data) needs to be cleared since data is overwritten anyways

                        overrun_err <= full ? 1'b1 : 1'b0; 
                        framing_err <= rx_sync ? 1'b0 : 1'b1; 
                        push <= (!full && rx_sync) ? 1'b1 : 1'b0;
                    end
                default: ;
            endcase
        end
    end



endmodule

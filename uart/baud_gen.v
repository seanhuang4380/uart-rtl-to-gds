/*
Baud Generator
- baud_gen runs a counter and asserts 'tick' for one cycle when counter reaches 'divisor' - 1
    at 115200 baud, divisor is 27
- count is 16 bits since it needs to reach divisor; increase count width when divisor width increases
- reset is asynchronous, active high; sets counter to 0
- changing the divisor to a value smaller than the current counter resets the counter and  asserts 'tick',
     so only change baud while UART is idle
- Divisor equal to 0 is invalid, so it behaves like 1 instead (tick every cycle).
- tick is a register so that it changes only at clock edges
    it's high on the cycle after count reaches divisor -1 (when count = 0). the period is still divisor cycles
*/

`default_nettype none
`timescale 1ns / 1ps

module baud_gen(
    input wire clk,
    input wire reset,
    input wire [15:0] divisor,
    output reg tick
);

reg [15:0] count;

always @(posedge clk or posedge reset) begin
    // asserts 'tick' every 'divisor' clock cycles
    if (reset) begin
        count <= 16'd0;
        tick <= 1'b0;
    end else if (divisor == 16'b0) begin // divisor = 0 behaves like divisor = 1 (tick asserted every cycle)
        tick <= 1'b1;
    end else begin
        count <= count + 16'd1; // when count wraps to 0, the second count update overrides this one (so count is 0 instead of 1)
        tick <= 1'b0;

        if (count >= divisor - 16'd1) begin
            tick <= 1'b1;
            count <= 16'd0; 
        end
    end
end

endmodule // baud_gen

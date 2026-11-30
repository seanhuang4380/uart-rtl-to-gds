/*
UART RX Testbench
- sends UART frames to the DUT.
- checks received bytes against expected values.
- tests normal frames, back-to-back, glitches, framing errors, and FIFO full.
*/

`timescale 1ns / 1ps

module uart_rx_tb();

    reg clk, reset;
    reg rx;
    reg full;
    reg [15:0] divisor;

    wire tick;
    wire [7:0] data;
    wire push;
    wire framing_err, overrun_err;

    reg [7:0] expected [0:31];
    integer exp_wr, exp_rd;
    integer errors, pushes_seen;
    integer i;

    baud_gen bg(
        .clk(clk),
        .reset(reset),
        .divisor(divisor),
        .tick(tick)
    );

    uart_rx dut(
        .clk(clk),
        .reset(reset),
        .rx(rx),
        .tick(tick),
        .full(full),
        .data(data),
        .push(push),
        .framing_err(framing_err),
        .overrun_err(overrun_err)
    );

    initial clk = 0;
    always #10 clk = ~clk;

    always @(posedge clk) begin
        #1;
        if (push) begin
            pushes_seen = pushes_seen + 1;

            if (exp_rd >= exp_wr) begin
                $display("ERROR: unexpected push of 0x%h at time %0d", data, $time);
                errors = errors + 1;
            end else begin
                if (data !== expected[exp_rd]) begin
                    $display("ERROR: expected 0x%h, got 0x%h at time %0d",
                             expected[exp_rd], data, $time);
                    errors = errors + 1;
                end
                exp_rd = exp_rd + 1;
            end
        end
    end

    task send_bit;
        input b;
        begin
            rx = b;
            repeat (16 * divisor) @(negedge clk);
        end
    endtask

    task send_frame;
        input [7:0] b;
        input stop_bit;
        begin
            send_bit(1'b0);
            for (i = 0; i < 8; i = i + 1)
                send_bit(b[i]);
            send_bit(stop_bit);
            rx = 1'b1;
        end
    endtask

    task send_good;
        input [7:0] b;
        begin
            expected[exp_wr] = b;
            exp_wr = exp_wr + 1;
            send_frame(b, 1'b1);
        end
    endtask

    task idle;
        begin
            repeat (32 * divisor) @(negedge clk);
        end
    endtask

    task check_flag;
        input flag;
        input want;
        input [8*16-1:0] name;
        begin
            if (flag !== want) begin
                $display("ERROR: %0s = %b, expected %b at time %0d",
                         name, flag, want, $time);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        #5_000_000;
        $display("FAIL: timeout");
        $finish;
    end

    initial begin
        $dumpfile("uart_rx.vcd");
        $dumpvars(0, uart_rx_tb);

        errors = 0;
        pushes_seen = 0;
        exp_wr = 0;
        exp_rd = 0;

        rx = 1'b1;
        full = 1'b0;
        divisor = 4;

        reset = 1;
        repeat (2) @(negedge clk);
        reset = 0;
        idle;

        // singular frames
        send_good(8'h55); idle;
        send_good(8'h00); idle;
        send_good(8'hFF); idle;

        // back to back
        send_good(8'hA5);
        send_good(8'h3C);
        send_good(8'h81);
        idle;

        rx = 1'b0;
        repeat (2 * divisor) @(negedge clk);
        rx = 1'b1;
        idle;

        // framing error
        send_frame(8'h12, 1'b0);
        idle;
        check_flag(framing_err, 1'b1, "framing_err");

        // no framing error
        send_good(8'h34); idle;
        check_flag(framing_err, 1'b0, "framing_err");

        // FIFO full throws error
        full = 1'b1;
        send_frame(8'h56, 1'b1);
        idle;
        check_flag(overrun_err, 1'b1, "overrun_err");
        full = 1'b0;

        // good frame does not throw overrun
        send_good(8'h78); idle;
        check_flag(overrun_err, 1'b0, "overrun_err");

        // ensure tests didn't vacuously pass
        if (pushes_seen != exp_wr || exp_rd != exp_wr) begin
            $display("ERROR: expected %0d bytes, saw %0d pushes", exp_wr, pushes_seen);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS (%0d bytes checked)", exp_rd);
        else
            $display("FAIL: %0d errors", errors);

        $finish;
    end
endmodule // uart_rx_tb

/*
UART TX Testbench
- Uses baud_gen.v for ticks. 
- testbench has two parts:
  1. FIFO: an array of bytes + read/write ptrs. send_byte() pushes; pop advances the read ptr
  2. receiver: waits for a falling edge (start bit) from tx, then reads the middle of each bit,
     and compares it with the byte that was sent.
- Tests: single bytes (0x53, 0x00, 0xFF), 4 bytes back-to-back, divisor 27 (real 115200 baud)
- every cycle checks: tx is high whenever TX is idle or in reset, and pop never fires on an empty FIFO
*/

`timescale 1ns / 1ps

module uart_tx_tb();
    reg clk, reset;
    reg [15:0] divisor;
    wire tick, pop, tx, busy;

    reg [7:0] fifo_mem [0:31]; 
    integer wr_ptr;               // rear of queue 
    integer rd_ptr;               // head of queue
    wire empty = (rd_ptr == wr_ptr);
    wire [7:0] data = fifo_mem[rd_ptr];

    integer errors;
    integer frames_seen;
    integer pops_seen; // pops during testing 
    integer chk_ptr; // correct frame to check against
    integer i;
    reg [7:0] rx_byte;

    baud_gen bg(
        .clk (clk),
        .reset (reset),
        .divisor (divisor),
        .tick (tick)
    );

    uart_tx dut(
        .clk (clk),
        .tick (tick),
        .reset (reset),
        .empty (empty),
        .data (data),
        .pop (pop),
        .tx (tx),
        .busy (busy)
    );

    initial clk = 0;
    always #10 clk = ~clk; // 50 MHz

    initial begin
        errors = 0;
        frames_seen = 0;
        pops_seen = 0;
        chk_ptr = 0;
        wr_ptr = 0;
        rd_ptr = 0;
    end

     // pop advances read ptr
    always @(posedge clk) begin        
        if (pop) rd_ptr <= rd_ptr + 1;
    end

    always @(posedge clk) begin
        #1;
        if (pop) pops_seen = pops_seen + 1;

        // ensures default tx line is high
        if ((reset || !busy) && tx !== 1'b1) begin
            $display("ERROR: tx line is low while idle at time %0d", tx, $time);
            errors = errors + 1;
        end

        // ensures empty FIFO isn't being read from
        if (pop && empty) begin
            $display("ERROR: pop while FIFO empty at time %0d", $time);
            errors = errors + 1;
        end
    end

    // receiver
    // One bit = 16 ticks = 16*divisor clock cycles. Sample in the MIDDLE of each bit,
    always begin
        @(negedge tx);                              // falling edge = start bit begins
        repeat (8 * divisor) @(posedge clk);    // half a bit -> middle of start bit
        #1;
        if (tx !== 1'b0) begin
            $display("ERROR: start bit not low at its middle, time %0d", $time);
            errors = errors + 1;
        end

        for (i = 0; i < 8; i = i + 1) begin         // 8 data bits, LSB first
            repeat (16 * divisor) @(posedge clk); #1;
            rx_byte[i] = tx;
        end

        repeat (16 * divisor) @(posedge clk); #1;   // middle of stop bit
        if (tx !== 1'b1) begin
            $display("ERROR: stop bit not high, time %0d", $time);
            errors = errors + 1;
        end

        if (chk_ptr >= wr_ptr) begin
            $display("ERROR: frame received but nothing was sent (got 0x%h) at time %0d", rx_byte, $time);
            errors = errors + 1;
        end else if (rx_byte !== fifo_mem[chk_ptr]) begin
            $display("ERROR: sent 0x%h, received 0x%h at time %0d", fifo_mem[chk_ptr], rx_byte, $time);
            errors = errors + 1;
        end
        chk_ptr = chk_ptr + 1;
        frames_seen = frames_seen + 1;
    end

    // push one byte into FIFO 
    task send_byte;
        input [7:0] b;
        begin
            @(negedge clk);
            fifo_mem[wr_ptr] = b;
            wr_ptr = wr_ptr + 1;
        end
    endtask

    // wait until everything has been transmitted, then idle 2 bits
    task wait_done;
        begin
            wait (empty && !busy);
            repeat (32 * divisor) @(negedge clk);
        end
    endtask

    initial begin
        #5_000_000;
        $display("FAIL: timeout");
        $finish;
    end

    // stimulus
    initial begin
        $dumpfile("uart_tx.vcd");
        $dumpvars(0, uart_tx_tb);

        reset = 1;
        divisor = 4;
        repeat (2) @(negedge clk);
        reset = 0;
        repeat (100) @(negedge clk); // check tx doesn't pop or go low for 100 cycles 

        // single bytes
        send_byte(8'h53); 
        wait_done;

        send_byte(8'h00); 
        wait_done; // all zeroes

        send_byte(8'hFF);
        wait_done; // all ones

        // back-to-back (FIFO holds 4 bytes; checks order, one pop per byte, no reload mid-frame)
        send_byte(8'hA5);
        send_byte(8'h01);
        send_byte(8'h80);
        send_byte(8'h3C);
        wait_done;

        divisor = 27;
        send_byte(8'hC3); wait_done;

        // make sure the checks actually ran
        if (frames_seen != wr_ptr) begin
            $display("ERROR: sent %0d bytes, received %0d frames", wr_ptr, frames_seen);
            errors = errors + 1;
        end
        if (pops_seen != wr_ptr) begin
            $display("ERROR: sent %0d bytes, saw %0d pops", wr_ptr, pops_seen);
            errors = errors + 1;
        end

        if (errors == 0) $display("PASS (%0d frames checked)", frames_seen);
        else             $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule // uart_tx_tb

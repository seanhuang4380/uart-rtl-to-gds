/*
UART Testbench
- tx is wired to rx; the testbench plays the CPU through the bus.
- checks register reset values, loops bytes through TX -> RX, checks that
  disabling TX holds bytes in the FIFO, and checks no error flags were set.
*/

`timescale 1ns / 1ps

module uart_tb();

    reg clk, reset;
    reg [4:0] addr;
    reg [31:0] write_data;
    reg MemRead, MemWrite;
    wire [31:0] read_data;
    wire serial;

    uart dut(
        .clk(clk),
        .reset(reset),
        .addr(addr),
        .write_data(write_data),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .read_data(read_data),
        .rx(serial),
        .tx(serial)
    );

    localparam [4:0] TXDATA = 5'h00, 
                        RXDATA = 5'h04, 
                        STATUS = 5'h08,
                        CTRL = 5'h0C, 
                        BAUDDIV = 5'h10;
    localparam integer FRAME = 10 * 16 * 27; // clocks per byte at divisor = 27 

    reg [7:0] bytes [0:7];
    reg [31:0] r;
    integer errors, rx_bytes, i;

    always #10 clk = ~clk; // 50 MHz

    task bus_write(input [4:0] a, input [31:0] d);
        begin
            @(negedge clk);
            addr = a; 
            write_data = d; 
            MemWrite = 1'b1;
            @(negedge clk);
            MemWrite = 1'b0;
        end
    endtask

    task bus_read(input [4:0] a, output [31:0] d);
        begin
            @(negedge clk);
            addr = a; MemRead = 1'b1;
            #1 d = read_data; // combinational read: valid before the next posedge
            @(negedge clk);
            MemRead = 1'b0;
        end
    endtask

    task check(input [31:0] got, input [31:0] exp, input [8*24:1] what);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("ERROR %0s: got %h, expected %h (t=%0d ns)", what, got, exp, $time);
            end
        end
    endtask

    task wait_rx; // grab STATUS until rx_empty is 0 
        begin
            r = 32'h8;
            while (r[3]) bus_read(STATUS, r);
        end
    endtask

    task read_byte(input [7:0] exp);
        begin
            wait_rx;
            bus_read(RXDATA, r);
            check(r, {24'd0, exp}, "RXDATA");
            rx_bytes = rx_bytes + 1;
        end
    endtask

    initial begin
        #(40 * FRAME * 20);
        $display("FAIL: timeout");
        $finish;
    end

    initial begin
        $dumpfile("uart.vcd");
        $dumpvars(0, uart_tb);

        clk = 0; 
        reset = 1;

        addr = 0; 
        write_data = 0; 
        MemRead = 0; 
        MemWrite = 0;
        errors = 0; 
        rx_bytes = 0;

        bytes[0] = 8'h41; 
        bytes[1] = 8'h00; 
        bytes[2] = 8'hFF; 
        bytes[3] = 8'h55;
        bytes[4] = 8'hAA; 
        bytes[5] = 8'h01; 
        bytes[6] = 8'h80; 
        bytes[7] = 8'h7E;

        repeat (3) @(negedge clk);
        reset = 0;

        // reset values
        bus_read(BAUDDIV, r); 
        check(r, 32'd27, "BAUDDIV reset");
        bus_read(CTRL, r);    
        check(r, 32'h3,  "CTRL reset");
        bus_read(STATUS, r);  
        check(r, 32'h0A, "STATUS reset");
        check({31'd0, serial}, 32'd1, "tx idle high");

        // loopback
        for (i = 0; i < 8; i = i + 1) bus_write(TXDATA, {24'd0, bytes[i]});
        for (i = 0; i < 8; i = i + 1) read_byte(bytes[i]);

        // TX disabled: test byte stays in FIFO
        bus_write(CTRL, 32'h2);
        bus_write(TXDATA, 32'h5A);
        repeat (2 * FRAME) @(negedge clk);
        bus_read(STATUS, r); 
        check(r, 32'h08, "STATUS tx disabled");
        bus_write(CTRL, 32'h3);
        read_byte(8'h5A);

        // end state: both FIFOs empty, no error flags
        bus_read(STATUS, r); check(r, 32'h0A, "STATUS final");

        if (errors == 0 && rx_bytes == 9) // sanity check - bytes actually transffered
            $display("PASS (%0d bytes looped back)", rx_bytes);
        else if (errors == 0)
            $display("FAIL: only %0d of 9 bytes received", rx_bytes);
        else
            $display("FAIL: %0d errors", errors);
        $finish;
    end

endmodule

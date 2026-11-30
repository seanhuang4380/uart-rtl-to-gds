/*
Baud Generator Testbench
Automatically checks 8 cases: divisor = 4, 1, 0, 27, 2^16 - 1, reset asserts while counting,
                and changing divisor to a bigger/smaller value than the count
*/

`timescale 1ns / 1ps

module baud_gen_tb();
    reg clk, reset;
    reg [15:0] divisor;
    wire tick;
    integer cycles_since_tick;
    integer errors;
    integer ticks_seen;

    baud_gen dut(
        .clk (clk),
        .reset (reset),
        .divisor (divisor),
        .tick (tick)
    );
    
    initial clk = 0;
    initial errors = 0;
    reg skip_next = 0;
    initial cycles_since_tick = 0;
    always #10 clk = ~clk; // 50 MHz


    always @(posedge clk) begin
        #1;

        if (reset) begin
            cycles_since_tick = 0;

            if (tick !== 1'b0) begin
                // $display("ERROR: Tick is high during reset at time %0d", $time);
                errors = errors + 1;
            end
        end else begin
            if (divisor == 0) begin
                if (tick !== 1'b1) begin
                    // $display("ERROR: Tick did not occur every cycle when divisor = 0; error at time %0d", $time);
                    errors = errors + 1;
                end else begin
                    ticks_seen = ticks_seen + 1;
                end
            end else begin
                cycles_since_tick = cycles_since_tick + 1;

                if (tick === 1'b1) begin
                    ticks_seen = ticks_seen + 1;


                    if (skip_next !== 1'b1 && cycles_since_tick !== divisor) begin
                        // $display("ERROR: Incorrect tick interval");
                        // $display("Expected: %0d cycles", divisor);
                        // $display("Actual:   %0d cycles", cycles_since_tick);
                        // $display("Time:     %0d", $time);

                        errors = errors + 1;
                    end

                    skip_next = 1'b0;
                    cycles_since_tick = 0;
                end
            end
        end
    end


    initial begin
        $dumpfile("baud_gen.vcd"); // start record
        $dumpvars(0, baud_gen_tb);

        // test divisor 4
        ticks_seen = 0;
        reset = 1; // hold reset while setting up values
        divisor = 4;
        repeat (2) @(negedge clk); // using posedge changes reset at same time as FF updating
        reset = 0; // release reset
        repeat (divisor*3) @(negedge clk);         
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 1");
        end

        // test divisor 0 
        ticks_seen = 0;
        reset = 1;
        divisor = 0;
        repeat (2) @(negedge clk);
        reset = 0;
        repeat (10) @(negedge clk);         
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 2");
        end

        // test divisor 1 
        ticks_seen = 0;
        reset = 1;
        divisor = 1;
        repeat (2) @(negedge clk);
        reset = 0;
        repeat (10) @(negedge clk);         
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 3");
        end

        // test divisor 65535 
        ticks_seen = 0;
        reset = 1;
        divisor = 65535; // 2^16 - 1
        repeat (2) @(negedge clk);
        reset = 0;
        repeat (divisor*3) @(negedge clk);         
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 4");
        end

        // test divisor 27 
        ticks_seen = 0;
        reset = 1;
        divisor = 27; // 27 (actual rate) 
        repeat (2) @(negedge clk);
        reset = 0;
        repeat (divisor*3) @(negedge clk);         
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 5");
        end

        // test reset in the middle of a count
        ticks_seen = 0;
        reset = 1;
        divisor = 27; 
        repeat (2) @(negedge clk);
        reset = 0;
        @(posedge tick); // wait until next tick (not cycle)

        repeat (15) @(negedge clk); // wait 15 cycles 
        reset = 1;
        @(negedge clk); // assert reset for one cycle 
        reset = 0;

        repeat (50) @(negedge clk); // tick should come 27 cycles after reset
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 6");
        end


        // test changing to smaller divisor
        ticks_seen = 0;
        reset = 1;
        divisor = 100;
        repeat (2) @(negedge clk);
        reset = 0;
        repeat(80) @(negedge clk);
        skip_next = 1'b1;
        divisor = 27;
        repeat (100) @(negedge clk); // should have tick in ~1 cycle, then tick 27 cycles later
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 7");
        end


        // test changing to bigger divisor
        ticks_seen = 0;
        reset = 1;
        divisor = 10;
        repeat(2) @(negedge clk);
        reset = 0;
        repeat (45) @(negedge clk);
        divisor = 27;
        repeat (50) @(negedge clk); // tick should come 27 cycles after last tick, (not 10)
        if (ticks_seen == 0) begin
            errors = errors + 1;
            $display("ERROR: no tick seen in test 8");
        end


        if (errors == 0) begin
            $display("PASS");
        end else begin
            $display("FAIL: %0d errors",  errors);
        end
        $finish;
    end
endmodule // baud_gen_tb

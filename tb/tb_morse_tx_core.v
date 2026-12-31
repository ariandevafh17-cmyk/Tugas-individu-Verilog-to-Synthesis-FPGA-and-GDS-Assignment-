`timescale 1ns/1ps

module tb_morse_tx_core;

    localparam UNIT_TICKS = 4;
    localparam TICK_W     = 4;

    reg        clk;
    reg        rst_n;
    reg        start;
    reg  [4:0] char_in;
    wire       morse_out;
    wire       busy;
    wire       done;

    integer error_count;

    morse_tx_core #(
        .UNIT_TICKS(UNIT_TICKS),
        .TICK_W(TICK_W)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .char_in(char_in),
        .morse_out(morse_out),
        .busy(busy),
        .done(done)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task run_test;
        input [4:0]  code;
        input [15:0] label;
        input integer expected_high;
        integer high_cycles;
        integer timeout;
        begin
            high_cycles = 0;
            timeout     = 0;

            @(negedge clk);
            char_in = code;
            start   = 1'b1;
            @(posedge clk);
            @(negedge clk);
            start   = 1'b0;

            while (!done && timeout < 500) begin
                @(posedge clk);
                #1;
                if (morse_out)
                    high_cycles = high_cycles + 1;
                timeout = timeout + 1;
            end

            if (timeout >= 500 || high_cycles != expected_high) begin
                $display("[FAIL] Char %s (code %0d): high_cycles=%0d (expected=%0d)",
                         label, code, high_cycles, expected_high);
                error_count = error_count + 1;
            end else begin
                $display("[PASS] Char %s (code %0d): high_cycles=%0d (expected=%0d)",
                         label, code, high_cycles, expected_high);
            end

            repeat (2) @(posedge clk);
        end
    endtask

    initial begin
        $dumpfile("morse_tx_core.vcd");
        $dumpvars(0, tb_morse_tx_core);

        $display("Arian Deva Fadhillah - 101032400003");

        error_count = 0;
        rst_n       = 1'b0;
        start       = 1'b0;
        char_in     = 5'd0;

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        run_test(5'd4,  "E ", 4);  // .
        run_test(5'd19, "T ", 12); // -
        run_test(5'd0,  "A ", 16); // .-
        run_test(5'd18, "S ", 12); // ...
        run_test(5'd14, "O ", 36); // ---
        run_test(5'd16, "Q ", 40); // --.-
        run_test(5'd30, "XX", 0);  // invalid (>25)

        if (error_count == 0)
            $display("\n=== ALL TESTS PASS ===");
        else
            $display("\n=== TESTS FAILED: %0d ===", error_count);

        $finish;
    end

endmodule

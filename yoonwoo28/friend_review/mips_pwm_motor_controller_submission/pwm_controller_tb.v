`timescale 1ns/1ps

module pwm_controller_tb;
    reg        clk;
    reg        rst_n;
    reg        en;
    reg [7:0]  duty;
    wire       pwm_out;

    integer i;
    integer high_count;
    integer errors;
    reg [7:0] start_counter;
    reg [7:0] expected_counter;

    pwm_controller dut (
        .clk(clk),
        .rst_n(rst_n),
        .en(en),
        .duty(duty),
        .pwm_out(pwm_out)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        rst_n  = 1'b0;
        en     = 1'b0;
        duty   = 8'd0;
        errors = 0;

        // Free-running counter test while disabled.
        duty = 8'd128;
        en = 1'b0;
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        start_counter = dut.counter;
        for (i = 0; i < 10; i = i + 1)
            @(posedge clk);
        @(negedge clk);
        expected_counter = start_counter + 8'd10;
        if (dut.counter != expected_counter) begin
            $display("PWM TEST FAIL: disabled counter expected=%0d measured=%0d",
                     expected_counter, dut.counter);
            errors = errors + 1;
        end else if (pwm_out != 1'b0) begin
            $display("PWM TEST FAIL: disabled pwm_out must stay low");
            errors = errors + 1;
        end else begin
            $display("PWM TEST PASS: disabled output low and counter free-runs");
        end

        // Duty 0.
        duty = 8'd0;
        en = 1'b1;
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        high_count = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk);
            if (pwm_out)
                high_count = high_count + 1;
        end
        if (high_count != 0) begin
            $display("PWM TEST FAIL: duty=0 expected=0 measured=%0d", high_count);
            errors = errors + 1;
        end else
            $display("PWM TEST PASS: duty=0 high clocks=0/256");

        // Duty 64.
        duty = 8'd64;
        en = 1'b1;
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        high_count = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk);
            if (pwm_out)
                high_count = high_count + 1;
        end
        if (high_count != 64) begin
            $display("PWM TEST FAIL: duty=64 expected=64 measured=%0d", high_count);
            errors = errors + 1;
        end else
            $display("PWM TEST PASS: duty=64 high clocks=64/256");

        // Duty 128.
        duty = 8'd128;
        en = 1'b1;
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        high_count = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk);
            if (pwm_out)
                high_count = high_count + 1;
        end
        if (high_count != 128) begin
            $display("PWM TEST FAIL: duty=128 expected=128 measured=%0d", high_count);
            errors = errors + 1;
        end else
            $display("PWM TEST PASS: duty=128 high clocks=128/256");

        // Duty 255.
        duty = 8'd255;
        en = 1'b1;
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        high_count = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk);
            if (pwm_out)
                high_count = high_count + 1;
        end
        if (high_count != 255) begin
            $display("PWM TEST FAIL: duty=255 expected=255 measured=%0d", high_count);
            errors = errors + 1;
        end else
            $display("PWM TEST PASS: duty=255 high clocks=255/256");

        // Disabled output.
        duty = 8'd128;
        en = 1'b0;
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        high_count = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk);
            if (pwm_out)
                high_count = high_count + 1;
        end
        if (high_count != 0) begin
            $display("PWM TEST FAIL: en=0 expected=0 measured=%0d", high_count);
            errors = errors + 1;
        end else
            $display("PWM TEST PASS: en=0 high clocks=0/256");

        if (errors == 0)
            $display("ALL PWM EDGE-CASE TESTS PASSED.");
        else
            $fatal(1, "PWM EDGE-CASE TESTS FAILED: %0d error(s).", errors);

        $finish;
    end
endmodule

`timescale 1ns/1ps

module data_memory_tb;
    reg         clk;
    reg         rst_n;
    reg         mem_write;
    reg  [31:0] address;
    reg  [31:0] write_data;
    reg  [7:0]  switches;
    wire [31:0] read_data;
    wire [7:0]  pwm_duty;
    wire        pwm_enable;

    integer errors;

    data_memory dut (
        .clk(clk),
        .rst_n(rst_n),
        .mem_write(mem_write),
        .address(address),
        .write_data(write_data),
        .switches(switches),
        .read_data(read_data),
        .pwm_duty(pwm_duty),
        .pwm_enable(pwm_enable)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        rst_n      = 1'b0;
        mem_write  = 1'b0;
        address    = 32'd0;
        write_data = 32'd0;
        switches   = 8'hA5;
        errors     = 0;

        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        if (pwm_duty !== 8'd0 || pwm_enable !== 1'b0) begin
            $display("MMIO TEST FAIL: reset values duty=%0d enable=%0d",
                     pwm_duty, pwm_enable);
            errors = errors + 1;
        end else begin
            $display("MMIO TEST PASS: PWM registers reset to zero");
        end

        // Read-only switch register.
        address = 32'h0000_0090;
        #1;
        if (read_data !== 32'h0000_00A5) begin
            $display("MMIO TEST FAIL: switch read expected=000000A5 measured=%h", read_data);
            errors = errors + 1;
        end else begin
            $display("MMIO TEST PASS: switch read value=%h", read_data);
        end

        // A write to 0x90 must be ignored.
        @(negedge clk);
        address    = 32'h0000_0090;
        write_data = 32'hFFFF_FFFF;
        mem_write  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        mem_write  = 1'b0;
        switches   = 8'h3C;
        #1;
        if (read_data !== 32'h0000_003C) begin
            $display("MMIO TEST FAIL: write to 0x90 was not ignored");
            errors = errors + 1;
        end else begin
            $display("MMIO TEST PASS: write to read-only 0x90 ignored");
        end

        // Duty captures the low eight bits.
        @(negedge clk);
        address    = 32'h0000_0098;
        write_data = 32'h1234_56AB;
        mem_write  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        mem_write  = 1'b0;
        if (pwm_duty !== 8'hAB) begin
            $display("MMIO TEST FAIL: duty expected=AB measured=%h", pwm_duty);
            errors = errors + 1;
        end else begin
            $display("MMIO TEST PASS: duty write captured low 8 bits");
        end

        // Enable captures the low bit.
        @(negedge clk);
        address    = 32'h0000_009C;
        write_data = 32'hFFFF_FFFE;
        mem_write  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        mem_write  = 1'b0;
        if (pwm_enable !== 1'b0) begin
            $display("MMIO TEST FAIL: enable expected=0 measured=%b", pwm_enable);
            errors = errors + 1;
        end

        @(negedge clk);
        address    = 32'h0000_009C;
        write_data = 32'h0000_0001;
        mem_write  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        mem_write  = 1'b0;
        if (pwm_enable !== 1'b1) begin
            $display("MMIO TEST FAIL: enable expected=1 measured=%b", pwm_enable);
            errors = errors + 1;
        end else begin
            $display("MMIO TEST PASS: enable write captured low bit");
        end

        // Write-only locations return zero.
        address = 32'h0000_0098;
        #1;
        if (read_data !== 32'd0) begin
            $display("MMIO TEST FAIL: duty read expected zero measured=%h", read_data);
            errors = errors + 1;
        end
        address = 32'h0000_009C;
        #1;
        if (read_data !== 32'd0) begin
            $display("MMIO TEST FAIL: enable read expected zero measured=%h", read_data);
            errors = errors + 1;
        end else begin
            $display("MMIO TEST PASS: write-only registers read as zero");
        end

        // Ordinary RAM write/read.
        @(negedge clk);
        address    = 32'h0000_0020;
        write_data = 32'hDEAD_BEEF;
        mem_write  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        mem_write  = 1'b0;
        #1;
        if (read_data !== 32'hDEAD_BEEF) begin
            $display("MMIO TEST FAIL: RAM expected=DEADBEEF measured=%h", read_data);
            errors = errors + 1;
        end else begin
            $display("MMIO TEST PASS: ordinary RAM read/write");
        end

        if (errors == 0)
            $display("ALL MMIO TESTS PASSED.");
        else
            $fatal(1, "MMIO TESTS FAILED: %0d error(s).", errors);

        $finish;
    end
endmodule

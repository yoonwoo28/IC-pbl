`timescale 1ns/1ps

module mips_tb;
    reg        clk;
    reg        rst_n;
    reg [7:0]  switches;
    wire       pwm_out;
    wire [7:0] pwm_duty;
    wire       pwm_enable;

    localparam WAIT_ENABLE = 3'd0;
    localparam RAMP_UP     = 3'd1;
    localparam HOLD_MAX    = 3'd2;
    localparam RAMP_DOWN   = 3'd3;
    localparam HOLD_ZERO   = 3'd4;
    localparam COMPLETE    = 3'd5;

    reg [2:0] phase;
    reg [7:0] previous_duty;
    integer max_hold_cycles;
    integer zero_hold_cycles;
    integer up_transitions;
    integer down_transitions;
    integer profile_pass;
    integer profile_error;

    mips dut (
        .clk(clk),
        .rst_n(rst_n),
        .switches(switches),
        .pwm_out(pwm_out),
        .pwm_duty(pwm_duty),
        .pwm_enable(pwm_enable)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, mips_tb);

        switches          = 8'd0;
        rst_n             = 1'b0;
        phase             = WAIT_ENABLE;
        previous_duty     = 8'd0;
        max_hold_cycles   = 0;
        zero_hold_cycles  = 0;
        up_transitions    = 0;
        down_transitions  = 0;
        profile_pass      = 0;
        profile_error     = 0;

        #40;
        rst_n = 1'b1;

        // 50,000 processor clocks is comfortably longer than one full profile.
        #500000;

        if (profile_error)
            $fatal(1, "TEST FAIL: an invalid duty transition was observed.");
        else if (!profile_pass)
            $fatal(1,
                "TEST FAIL: full ordered profile not completed. phase=%0d up=%0d down=%0d max_hold=%0d zero_hold=%0d",
                phase, up_transitions, down_transitions,
                max_hold_cycles, zero_hold_cycles);
        else begin
            $display("TEST PASS: ordered ramp-up, max hold, ramp-down, zero hold, and repeat were observed.");
            $display("PROFILE SUMMARY: up transitions=%0d, down transitions=%0d", up_transitions, down_transitions);
        end

        $finish;
    end

    // Observe at the falling edge so MMIO register updates from the preceding
    // rising edge have already settled.
    always @(negedge clk) begin
        if (!rst_n) begin
            phase            = WAIT_ENABLE;
            previous_duty    = 8'd0;
            max_hold_cycles  = 0;
            zero_hold_cycles = 0;
            up_transitions   = 0;
            down_transitions = 0;
            profile_pass     = 0;
            profile_error    = 0;
        end else if (!profile_error) begin
            case (phase)
                WAIT_ENABLE: begin
                    if (pwm_enable) begin
                        phase         = RAMP_UP;
                        previous_duty = pwm_duty;
                        $display("[%0t ns] PWM enabled; beginning profile check", $time);
                    end
                end

                RAMP_UP: begin
                    if (pwm_duty != previous_duty) begin
                        if (pwm_duty == previous_duty + 8'd17) begin
                            up_transitions = up_transitions + 1;
                            $display("[%0t ns] ramp-up duty %0d -> %0d",
                                     $time, previous_duty, pwm_duty);
                            previous_duty = pwm_duty;
                            if (pwm_duty == 8'd255) begin
                                phase           = HOLD_MAX;
                                max_hold_cycles = 0;
                            end
                        end else begin
                            profile_error = 1;
                            $display("TEST ERROR: invalid ramp-up transition %0d -> %0d",
                                     previous_duty, pwm_duty);
                        end
                    end
                end

                HOLD_MAX: begin
                    if (pwm_duty == 8'd255) begin
                        max_hold_cycles = max_hold_cycles + 1;
                    end else if (pwm_duty == 8'd238) begin
                        if (max_hold_cycles < 100) begin
                            profile_error = 1;
                            $display("TEST ERROR: maximum hold was too short (%0d clocks)",
                                     max_hold_cycles);
                        end else begin
                            phase            = RAMP_DOWN;
                            down_transitions = 1;
                            $display("[%0t ns] max hold complete (%0d clocks), ramp-down 255 -> 238",
                                     $time, max_hold_cycles);
                            previous_duty = pwm_duty;
                        end
                    end else begin
                        profile_error = 1;
                        $display("TEST ERROR: expected max hold or 238, observed %0d", pwm_duty);
                    end
                end

                RAMP_DOWN: begin
                    if (pwm_duty != previous_duty) begin
                        if (pwm_duty == previous_duty - 8'd17) begin
                            down_transitions = down_transitions + 1;
                            $display("[%0t ns] ramp-down duty %0d -> %0d",
                                     $time, previous_duty, pwm_duty);
                            previous_duty = pwm_duty;
                            if (pwm_duty == 8'd0) begin
                                phase            = HOLD_ZERO;
                                zero_hold_cycles = 0;
                            end
                        end else begin
                            profile_error = 1;
                            $display("TEST ERROR: invalid ramp-down transition %0d -> %0d",
                                     previous_duty, pwm_duty);
                        end
                    end
                end

                HOLD_ZERO: begin
                    if (pwm_duty == 8'd0) begin
                        zero_hold_cycles = zero_hold_cycles + 1;
                    end else if (pwm_duty == 8'd17) begin
                        if (zero_hold_cycles < 100) begin
                            profile_error = 1;
                            $display("TEST ERROR: zero hold was too short (%0d clocks)",
                                     zero_hold_cycles);
                        end else begin
                            profile_pass = 1;
                            phase        = COMPLETE;
                            $display("[%0t ns] zero hold complete (%0d clocks); profile repeated",
                                     $time, zero_hold_cycles);
                        end
                        previous_duty = pwm_duty;
                    end else begin
                        profile_error = 1;
                        $display("TEST ERROR: expected zero hold or restart at 17, observed %0d",
                                 pwm_duty);
                    end
                end

                COMPLETE: begin
                    // Keep collecting the VCD until the fixed simulation timeout.
                end

                default: begin
                    profile_error = 1;
                end
            endcase
        end
    end
endmodule

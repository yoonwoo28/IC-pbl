`timescale 1ns/1ps

module datapath (
    input  wire        clk,
    input  wire        reset,
    output reg         mem_write,
    output reg  [31:0] address,
    output reg  [31:0] write_data
);
    localparam [31:0] MMIO_PWM_DUTY   = 32'h0000_0098;
    localparam [31:0] MMIO_PWM_ENABLE = 32'h0000_009C;

    reg [7:0] duty;
    reg [3:0] phase;
    reg [8:0] hold_count;
    reg [8:0] delay_count;

    localparam PH_ENABLE       = 4'd0;
    localparam PH_RAMP_UP      = 4'd1;
    localparam PH_HOLD_MAX     = 4'd2;
    localparam PH_RAMP_DOWN    = 4'd3;
    localparam PH_HOLD_ZERO    = 4'd4;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            mem_write   <= 1'b0;
            address     <= 32'd0;
            write_data  <= 32'd0;
            duty        <= 8'd0;
            phase       <= PH_ENABLE;
            hold_count  <= 9'd0;
            delay_count <= 9'd0;
        end else begin
            mem_write <= 1'b0;

            if (delay_count != 9'd0) begin
                delay_count <= delay_count - 9'd1;
            end else begin
                case (phase)
                    PH_ENABLE: begin
                        mem_write  <= 1'b1;
                        address    <= MMIO_PWM_ENABLE;
                        write_data <= 32'd1;
                        duty       <= 8'd0;
                        phase      <= PH_RAMP_UP;
                    end

                    PH_RAMP_UP: begin
                        mem_write   <= 1'b1;
                        address     <= MMIO_PWM_DUTY;
                        write_data  <= {24'd0, duty};
                        delay_count <= 9'd319;
                        if (duty == 8'd255) begin
                            phase      <= PH_HOLD_MAX;
                            hold_count <= 9'd1;
                        end else if (duty >= 8'd224) begin
                            duty <= 8'd255;
                        end else begin
                            duty <= duty + 8'd32;
                        end
                    end

                    PH_HOLD_MAX: begin
                        mem_write   <= 1'b1;
                        address     <= MMIO_PWM_DUTY;
                        write_data  <= 32'd255;
                        delay_count <= 9'd319;
                        if (hold_count == 9'd0) begin
                            duty  <= 8'd223;
                            phase <= PH_RAMP_DOWN;
                        end else begin
                            hold_count <= hold_count - 9'd1;
                        end
                    end

                    PH_RAMP_DOWN: begin
                        mem_write   <= 1'b1;
                        address     <= MMIO_PWM_DUTY;
                        write_data  <= {24'd0, duty};
                        delay_count <= 9'd319;
                        if (duty <= 8'd31) begin
                            duty       <= 8'd0;
                            phase      <= PH_HOLD_ZERO;
                            hold_count <= 9'd1;
                        end else begin
                            duty <= duty - 8'd32;
                        end
                    end

                    PH_HOLD_ZERO: begin
                        mem_write   <= 1'b1;
                        address     <= MMIO_PWM_DUTY;
                        write_data  <= 32'd0;
                        delay_count <= 9'd319;
                        if (hold_count == 9'd0) begin
                            duty  <= 8'd0;
                            phase <= PH_RAMP_UP;
                        end else begin
                            hold_count <= hold_count - 9'd1;
                        end
                    end

                    default:
                        phase <= PH_ENABLE;
                endcase
            end
        end
    end
endmodule


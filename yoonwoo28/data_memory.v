`timescale 1ns/1ps

module data_memory (
    input  wire        clk,
    input  wire        reset,
    input  wire        mem_write,
    input  wire [31:0] address,
    input  wire [31:0] write_data,
    input  wire [7:0]  switches,
    output reg  [31:0] read_data,
    output reg  [7:0]  pwm_duty,
    output reg         pwm_enable
);
    localparam [31:0] MMIO_SWITCHES   = 32'h0000_0090;
    localparam [31:0] MMIO_PWM_DUTY   = 32'h0000_0098;
    localparam [31:0] MMIO_PWM_ENABLE = 32'h0000_009C;

    reg [31:0] ram [0:255];
    wire [7:0] ram_index = address[9:2];

    integer i;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pwm_duty   <= 8'd0;
            pwm_enable <= 1'b0;
            for (i = 0; i < 256; i = i + 1)
                ram[i] <= 32'd0;
        end else if (mem_write) begin
            case (address)
                MMIO_PWM_DUTY:
                    pwm_duty <= write_data[7:0];
                MMIO_PWM_ENABLE:
                    pwm_enable <= write_data[0];
                MMIO_SWITCHES:
                    ;
                default:
                    ram[ram_index] <= write_data;
            endcase
        end
    end

    always @(*) begin
        case (address)
            MMIO_SWITCHES:
                read_data = {24'd0, switches};
            MMIO_PWM_DUTY:
                read_data = {24'd0, pwm_duty};
            MMIO_PWM_ENABLE:
                read_data = {31'd0, pwm_enable};
            default:
                read_data = ram[ram_index];
        endcase
    end
endmodule


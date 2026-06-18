`timescale 1ns/1ps

module data_memory (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        mem_write,
    input  wire [31:0] address,
    input  wire [31:0] write_data,
    input  wire [7:0]  switches,
    output reg  [31:0] read_data,
    output reg  [7:0]  pwm_duty,
    output reg         pwm_enable
);
    localparam [31:0] SWITCH_ADDR = 32'h0000_0090;
    localparam [31:0] DUTY_ADDR   = 32'h0000_0098;
    localparam [31:0] ENABLE_ADDR = 32'h0000_009C;

    reg [31:0] ram [0:255];
    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            ram[i] = 32'd0;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pwm_duty   <= 8'd0;
            pwm_enable <= 1'b0;
        end else if (mem_write) begin
            case (address)
                SWITCH_ADDR: begin
                    // Read-only MMIO location: writes are ignored.
                end
                DUTY_ADDR: begin
                    pwm_duty <= write_data[7:0];
                end
                ENABLE_ADDR: begin
                    pwm_enable <= write_data[0];
                end
                default: begin
                    if (address[31:10] == 22'd0)
                        ram[address[9:2]] <= write_data;
                end
            endcase
        end
    end

    always @(*) begin
        case (address)
            SWITCH_ADDR: read_data = {24'd0, switches};
            DUTY_ADDR:   read_data = 32'd0; // specified as write-only
            ENABLE_ADDR: read_data = 32'd0; // specified as write-only
            default: begin
                if (address[31:10] == 22'd0)
                    read_data = ram[address[9:2]];
                else
                    read_data = 32'd0;
            end
        endcase
    end
endmodule

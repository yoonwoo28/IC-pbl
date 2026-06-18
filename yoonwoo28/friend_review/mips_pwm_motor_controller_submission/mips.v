`timescale 1ns/1ps

module mips (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] switches,
    output wire       pwm_out,
    output wire [7:0] pwm_duty,
    output wire       pwm_enable
);
    wire [31:0] pc;
    wire [31:0] instruction;
    wire        mem_write;
    wire [31:0] data_address;
    wire [31:0] write_data;
    wire [31:0] read_data;

    instruction_memory imem (
        .address(pc),
        .instruction(instruction)
    );

    datapath cpu (
        .clk(clk),
        .rst_n(rst_n),
        .pcF(pc),
        .instrF(instruction),
        .memwriteM(mem_write),
        .aluoutM(data_address),
        .writedataM(write_data),
        .readdataM(read_data)
    );

    data_memory dmem (
        .clk(clk),
        .rst_n(rst_n),
        .mem_write(mem_write),
        .address(data_address),
        .write_data(write_data),
        .switches(switches),
        .read_data(read_data),
        .pwm_duty(pwm_duty),
        .pwm_enable(pwm_enable)
    );

    pwm_controller pwm (
        .clk(clk),
        .rst_n(rst_n),
        .en(pwm_enable),
        .duty(pwm_duty),
        .pwm_out(pwm_out)
    );
endmodule

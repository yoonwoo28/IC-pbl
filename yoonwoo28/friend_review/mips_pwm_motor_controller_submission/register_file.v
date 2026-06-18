`timescale 1ns/1ps

module register_file (
    input  wire        clk,
    input  wire        we3,
    input  wire [4:0]  ra1,
    input  wire [4:0]  ra2,
    input  wire [4:0]  wa3,
    input  wire [31:0] wd3,
    output wire [31:0] rd1,
    output wire [31:0] rd2
);
    reg [31:0] registers [0:31];
    integer i;

    initial begin
        for (i = 0; i < 32; i = i + 1)
            registers[i] = 32'd0;
    end

    always @(posedge clk) begin
        if (we3 && (wa3 != 5'd0))
            registers[wa3] <= wd3;
    end

    assign rd1 = (ra1 == 5'd0) ? 32'd0 :
                 ((we3 && (wa3 == ra1) && (wa3 != 5'd0)) ? wd3 : registers[ra1]);
    assign rd2 = (ra2 == 5'd0) ? 32'd0 :
                 ((we3 && (wa3 == ra2) && (wa3 != 5'd0)) ? wd3 : registers[ra2]);
endmodule

`timescale 1ns/1ps

module hazard_unit (
    input  wire [4:0] rsD,
    input  wire [4:0] rtD,
    input  wire [4:0] rsE,
    input  wire [4:0] rtE,
    input  wire [4:0] writeregE,
    input  wire [4:0] writeregM,
    input  wire [4:0] writeregW,
    input  wire       regwriteE,
    input  wire       regwriteM,
    input  wire       regwriteW,
    input  wire       memtoregE,
    input  wire       memtoregM,
    input  wire       branchD,
    output reg  [1:0] forwardAE,
    output reg  [1:0] forwardBE,
    output reg  [1:0] forwardAD,
    output reg  [1:0] forwardBD,
    output wire       stallF,
    output wire       stallD,
    output wire       flushE
);
    wire lwstall;
    wire branchstall;

    always @(*) begin
        forwardAE = 2'b00;
        if (regwriteM && (writeregM != 5'd0) && (writeregM == rsE))
            forwardAE = 2'b10;
        else if (regwriteW && (writeregW != 5'd0) && (writeregW == rsE))
            forwardAE = 2'b01;

        forwardBE = 2'b00;
        if (regwriteM && (writeregM != 5'd0) && (writeregM == rtE))
            forwardBE = 2'b10;
        else if (regwriteW && (writeregW != 5'd0) && (writeregW == rtE))
            forwardBE = 2'b01;

        forwardAD = 2'b00;
        if (regwriteM && (writeregM != 5'd0) && (writeregM == rsD))
            forwardAD = 2'b10;
        else if (regwriteW && (writeregW != 5'd0) && (writeregW == rsD))
            forwardAD = 2'b01;

        forwardBD = 2'b00;
        if (regwriteM && (writeregM != 5'd0) && (writeregM == rtD))
            forwardBD = 2'b10;
        else if (regwriteW && (writeregW != 5'd0) && (writeregW == rtD))
            forwardBD = 2'b01;
    end

    assign lwstall = memtoregE && (writeregE != 5'd0) &&
                     ((writeregE == rsD) || (writeregE == rtD));

    assign branchstall = branchD &&
        ((regwriteE && (writeregE != 5'd0) &&
          ((writeregE == rsD) || (writeregE == rtD))) ||
         (memtoregM && (writeregM != 5'd0) &&
          ((writeregM == rsD) || (writeregM == rtD))));

    assign stallF = lwstall || branchstall;
    assign stallD = lwstall || branchstall;
    assign flushE = lwstall || branchstall;
endmodule

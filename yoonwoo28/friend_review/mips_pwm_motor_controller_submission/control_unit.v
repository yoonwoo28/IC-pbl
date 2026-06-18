`timescale 1ns/1ps

module control_unit (
    input  wire [5:0] opcode,
    input  wire [5:0] funct,
    output reg        regwrite,
    output reg        memtoreg,
    output reg        memwrite,
    output reg        branch,
    output reg        bne,
    output reg        alusrc,
    output reg        regdst,
    output reg        jump,
    output reg        zeroext,
    output reg [2:0]  alucontrol
);
    always @(*) begin
        regwrite   = 1'b0;
        memtoreg   = 1'b0;
        memwrite   = 1'b0;
        branch     = 1'b0;
        bne        = 1'b0;
        alusrc     = 1'b0;
        regdst     = 1'b0;
        jump       = 1'b0;
        zeroext    = 1'b0;
        alucontrol = 3'b000;

        case (opcode)
            6'b000000: begin
                regwrite = 1'b1;
                regdst   = 1'b1;
                case (funct)
                    6'b100000: alucontrol = 3'b000; // add
                    6'b100010: alucontrol = 3'b001; // sub
                    6'b100100: alucontrol = 3'b010; // and
                    6'b100101: alucontrol = 3'b011; // or
                    6'b101010: alucontrol = 3'b100; // slt
                    6'b100110: alucontrol = 3'b101; // xor
                    6'b000000: alucontrol = 3'b000; // sll $0,$0,0 = nop
                    default: begin
                        regwrite   = 1'b0;
                        alucontrol = 3'b000;
                    end
                endcase
            end
            6'b001000: begin // addi
                regwrite   = 1'b1;
                alusrc     = 1'b1;
                alucontrol = 3'b000;
            end
            6'b001100: begin // andi
                regwrite   = 1'b1;
                alusrc     = 1'b1;
                zeroext    = 1'b1;
                alucontrol = 3'b010;
            end
            6'b001101: begin // ori
                regwrite   = 1'b1;
                alusrc     = 1'b1;
                zeroext    = 1'b1;
                alucontrol = 3'b011;
            end
            6'b100011: begin // lw
                regwrite   = 1'b1;
                memtoreg   = 1'b1;
                alusrc     = 1'b1;
                alucontrol = 3'b000;
            end
            6'b101011: begin // sw
                memwrite   = 1'b1;
                alusrc     = 1'b1;
                alucontrol = 3'b000;
            end
            6'b000100: begin // beq
                branch     = 1'b1;
                bne        = 1'b0;
                alucontrol = 3'b001;
            end
            6'b000101: begin // bne
                branch     = 1'b1;
                bne        = 1'b1;
                alucontrol = 3'b001;
            end
            6'b000010: begin // j
                jump       = 1'b1;
            end
            default: begin
                // Unsupported instruction becomes a bubble.
            end
        endcase
    end
endmodule

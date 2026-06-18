`timescale 1ns/1ps

module datapath (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pcF,
    input  wire [31:0] instrF,
    output wire        memwriteM,
    output wire [31:0] aluoutM,
    output wire [31:0] writedataM,
    input  wire [31:0] readdataM
);
    // ---------------------------------------------------------------------
    // Fetch stage
    // ---------------------------------------------------------------------
    reg  [31:0] pcF_reg;
    wire [31:0] pcplus4F;
    wire [31:0] pcnextF;

    assign pcF      = pcF_reg;
    assign pcplus4F = pcF_reg + 32'd4;

    // ---------------------------------------------------------------------
    // IF/ID pipeline register and decode stage
    // ---------------------------------------------------------------------
    reg [31:0] instrD;
    reg [31:0] pcplus4D;

    wire [4:0] rsD = instrD[25:21];
    wire [4:0] rtD = instrD[20:16];
    wire [4:0] rdD = instrD[15:11];

    wire       regwriteD;
    wire       memtoregD;
    wire       memwriteD;
    wire       branchD;
    wire       bneD;
    wire       alusrcD;
    wire       regdstD;
    wire       jumpD;
    wire       zeroextD;
    wire [2:0] alucontrolD;

    control_unit control (
        .opcode(instrD[31:26]),
        .funct(instrD[5:0]),
        .regwrite(regwriteD),
        .memtoreg(memtoregD),
        .memwrite(memwriteD),
        .branch(branchD),
        .bne(bneD),
        .alusrc(alusrcD),
        .regdst(regdstD),
        .jump(jumpD),
        .zeroext(zeroextD),
        .alucontrol(alucontrolD)
    );

    wire [31:0] rd1D;
    wire [31:0] rd2D;
    wire [31:0] resultW;
    wire        regwriteW;
    wire [4:0]  writeregW;

    register_file rf (
        .clk(clk),
        .we3(regwriteW),
        .ra1(rsD),
        .ra2(rtD),
        .wa3(writeregW),
        .wd3(resultW),
        .rd1(rd1D),
        .rd2(rd2D)
    );

    wire [31:0] extimmD = zeroextD ? {16'd0, instrD[15:0]} :
                                      {{16{instrD[15]}}, instrD[15:0]};
    wire [31:0] pcbranchD = pcplus4D + (extimmD << 2);
    wire [31:0] pcjumpD   = {pcplus4D[31:28], instrD[25:0], 2'b00};

    // ---------------------------------------------------------------------
    // ID/EX pipeline register
    // ---------------------------------------------------------------------
    reg        regwriteE;
    reg        memtoregE;
    reg        memwriteE;
    reg        alusrcE;
    reg        regdstE;
    reg [2:0]  alucontrolE;
    reg [31:0] rd1E;
    reg [31:0] rd2E;
    reg [31:0] extimmE;
    reg [4:0]  rsE;
    reg [4:0]  rtE;
    reg [4:0]  rdE;

    wire [4:0] writeregE = regdstE ? rdE : rtE;

    // ---------------------------------------------------------------------
    // EX/MEM pipeline register
    // ---------------------------------------------------------------------
    reg        regwriteM;
    reg        memtoregM;
    reg        memwriteM_reg;
    reg [31:0] aluoutM_reg;
    reg [31:0] writedataM_reg;
    reg [4:0]  writeregM;

    assign memwriteM  = memwriteM_reg;
    assign aluoutM    = aluoutM_reg;
    assign writedataM = writedataM_reg;

    // ---------------------------------------------------------------------
    // MEM/WB pipeline register
    // ---------------------------------------------------------------------
    reg        regwriteW_reg;
    reg        memtoregW;
    reg [31:0] readdataW;
    reg [31:0] aluoutW;
    reg [4:0]  writeregW_reg;

    assign regwriteW = regwriteW_reg;
    assign writeregW = writeregW_reg;
    assign resultW   = memtoregW ? readdataW : aluoutW;

    // ---------------------------------------------------------------------
    // Hazard detection and forwarding
    // ---------------------------------------------------------------------
    wire [1:0] forwardAE;
    wire [1:0] forwardBE;
    wire [1:0] forwardAD;
    wire [1:0] forwardBD;
    wire       stallF;
    wire       stallD;
    wire       flushE;

    hazard_unit hazard (
        .rsD(rsD),
        .rtD(rtD),
        .rsE(rsE),
        .rtE(rtE),
        .writeregE(writeregE),
        .writeregM(writeregM),
        .writeregW(writeregW),
        .regwriteE(regwriteE),
        .regwriteM(regwriteM),
        .regwriteW(regwriteW),
        .memtoregE(memtoregE),
        .memtoregM(memtoregM),
        .branchD(branchD),
        .forwardAE(forwardAE),
        .forwardBE(forwardBE),
        .forwardAD(forwardAD),
        .forwardBD(forwardBD),
        .stallF(stallF),
        .stallD(stallD),
        .flushE(flushE)
    );

    wire [31:0] branchSrcAD = (forwardAD == 2'b10) ? aluoutM_reg :
                              (forwardAD == 2'b01) ? resultW : rd1D;
    wire [31:0] branchSrcBD = (forwardBD == 2'b10) ? aluoutM_reg :
                              (forwardBD == 2'b01) ? resultW : rd2D;
    wire        equalD      = (branchSrcAD == branchSrcBD);
    wire        branchTakenD = branchD && (bneD ? !equalD : equalD);
    wire        redirectD    = !stallD && (branchTakenD || jumpD);

    assign pcnextF = jumpD ? pcjumpD :
                     branchTakenD ? pcbranchD : pcplus4F;

    // ---------------------------------------------------------------------
    // Execute stage
    // ---------------------------------------------------------------------
    wire [31:0] srcAE = (forwardAE == 2'b10) ? aluoutM_reg :
                         (forwardAE == 2'b01) ? resultW : rd1E;
    wire [31:0] srcBE_forwarded = (forwardBE == 2'b10) ? aluoutM_reg :
                                  (forwardBE == 2'b01) ? resultW : rd2E;
    wire [31:0] srcBE = alusrcE ? extimmE : srcBE_forwarded;
    wire [31:0] aluoutE;
    wire        zeroE_unused;

    alu execute_alu (
        .a(srcAE),
        .b(srcBE),
        .alu_control(alucontrolE),
        .result(aluoutE),
        .zero(zeroE_unused)
    );

    // ---------------------------------------------------------------------
    // Sequential pipeline state updates
    // ---------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pcF_reg <= 32'd0;
        else if (!stallF)
            pcF_reg <= pcnextF;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            instrD   <= 32'd0;
            pcplus4D <= 32'd0;
        end else if (redirectD) begin
            instrD   <= 32'd0;
            pcplus4D <= 32'd0;
        end else if (!stallD) begin
            instrD   <= instrF;
            pcplus4D <= pcplus4F;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || flushE) begin
            regwriteE   <= 1'b0;
            memtoregE   <= 1'b0;
            memwriteE   <= 1'b0;
            alusrcE     <= 1'b0;
            regdstE     <= 1'b0;
            alucontrolE <= 3'b000;
            rd1E        <= 32'd0;
            rd2E        <= 32'd0;
            extimmE     <= 32'd0;
            rsE         <= 5'd0;
            rtE         <= 5'd0;
            rdE         <= 5'd0;
        end else begin
            regwriteE   <= regwriteD;
            memtoregE   <= memtoregD;
            memwriteE   <= memwriteD;
            alusrcE     <= alusrcD;
            regdstE     <= regdstD;
            alucontrolE <= alucontrolD;
            rd1E        <= rd1D;
            rd2E        <= rd2D;
            extimmE     <= extimmD;
            rsE         <= rsD;
            rtE         <= rtD;
            rdE         <= rdD;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            regwriteM     <= 1'b0;
            memtoregM     <= 1'b0;
            memwriteM_reg <= 1'b0;
            aluoutM_reg   <= 32'd0;
            writedataM_reg<= 32'd0;
            writeregM     <= 5'd0;
        end else begin
            regwriteM      <= regwriteE;
            memtoregM      <= memtoregE;
            memwriteM_reg  <= memwriteE;
            aluoutM_reg    <= aluoutE;
            writedataM_reg <= srcBE_forwarded;
            writeregM      <= writeregE;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            regwriteW_reg <= 1'b0;
            memtoregW     <= 1'b0;
            readdataW     <= 32'd0;
            aluoutW       <= 32'd0;
            writeregW_reg <= 5'd0;
        end else begin
            regwriteW_reg <= regwriteM;
            memtoregW     <= memtoregM;
            readdataW     <= readdataM;
            aluoutW       <= aluoutM_reg;
            writeregW_reg <= writeregM;
        end
    end
endmodule

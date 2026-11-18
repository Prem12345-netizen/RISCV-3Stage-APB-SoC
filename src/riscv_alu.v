// ============================================================================
// File: riscv_alu.v
// Description: 32-bit Arithmetic Logic Unit (ALU) for RV32I Processor
// Target: Xilinx Zynq-7000 (xc7z020clg400-1) - PYNQ
// ============================================================================

`timescale 1ns / 1ps
`include "riscv_defines.vh"

module riscv_alu (
    input  wire [31:0] operand_a,    // First operand
    input  wire [31:0] operand_b,    // Second operand
    input  wire [3:0]  alu_ctrl,     // 4-bit ALU operation selector
    output reg  [31:0] alu_result,   // 32-bit computation result
    output wire        zero_flag,    // 1 if result is zero
    output wire        less_signed,  // 1 if $signed(A) < $signed(B)
    output wire        less_unsigned // 1 if A < B (unsigned)
);

    // Comparisons
    assign zero_flag     = (alu_result == 32'd0);
    assign less_signed   = ($signed(operand_a) < $signed(operand_b));
    assign less_unsigned = (operand_a < operand_b);

    // ALU Core Computation Multiplexer
    always @(*) begin
        case (alu_ctrl)
            `ALU_ADD:    alu_result = operand_a + operand_b;
            `ALU_SUB:    alu_result = operand_a - operand_b;
            `ALU_SLL:    alu_result = operand_a << operand_b[4:0];
            `ALU_SLT:    alu_result = less_signed ? 32'd1 : 32'd0;
            `ALU_SLTU:   alu_result = less_unsigned ? 32'd1 : 32'd0;
            `ALU_XOR:    alu_result = operand_a ^ operand_b;
            `ALU_SRL:    alu_result = operand_a >> operand_b[4:0];
            `ALU_SRA:    alu_result = $signed(operand_a) >>> operand_b[4:0];
            `ALU_OR:     alu_result = operand_a | operand_b;
            `ALU_AND:    alu_result = operand_a & operand_b;
            `ALU_PASS_B: alu_result = operand_b;
            `ALU_NOT:    alu_result = ~operand_a;
            default:     alu_result = 32'd0;
        endcase
    end

endmodule

// ============================================================================
// File: riscv_defines.vh
// Description: RV32I Instruction Set Opcodes, ALU Operations & Subsystem Constants
// Target: Xilinx Zynq-7000 (xc7z020clg400-1) - PYNQ
// ============================================================================

`ifndef RISCV_DEFINES_VH
`define RISCV_DEFINES_VH

// ----------------------------------------------------------------------------
// RV32I Standard Base Opcodes (opcode[6:0])
// ----------------------------------------------------------------------------
`define OPCODE_R_TYPE      7'b0110011  // ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND
`define OPCODE_I_TYPE      7'b0010011  // ADDI, SLLI, SLTI, SLTIU, XORI, SRLI, SRAI, ORI, ANDI
`define OPCODE_LOAD        7'b0000011  // LB, LH, LW, LBU, LHU
`define OPCODE_STORE       7'b0100011  // SB, SH, SW
`define OPCODE_BRANCH      7'b1100011  // BEQ, BNE, BLT, BGE, BLTU, BGEU
`define OPCODE_JAL         7'b1101111  // JAL (Jump and Link)
`define OPCODE_JALR        7'b1100111  // JALR (Jump and Link Register)
`define OPCODE_LUI         7'b0110111  // LUI (Load Upper Immediate)
`define OPCODE_AUIPC       7'b0010111  // AUIPC (Add Upper Immediate to PC)
`define OPCODE_SYSTEM      7'b1110011  // ECALL, EBREAK, CSR

// ----------------------------------------------------------------------------
// ALU Function Select Codes (4-bit control)
// ----------------------------------------------------------------------------
`define ALU_ADD            4'b0000     // Addition: A + B
`define ALU_SUB            4'b0001     // Subtraction: A - B
`define ALU_SLL            4'b0010     // Shift Left Logical: A << B[4:0]
`define ALU_SLT            4'b0011     // Set Less Than (signed): ($signed(A) < $signed(B)) ? 1 : 0
`define ALU_SLTU           4'b0100     // Set Less Than (unsigned): (A < B) ? 1 : 0
`define ALU_XOR            4'b0101     // Bitwise XOR: A ^ B
`define ALU_SRL            4'b0110     // Shift Right Logical: A >> B[4:0]
`define ALU_SRA            4'b0111     // Shift Right Arithmetic: $signed(A) >>> B[4:0]
`define ALU_OR             4'b1000     // Bitwise OR: A | B
`define ALU_AND            4'b1001     // Bitwise AND: A & B
`define ALU_PASS_B         4'b1010     // Pass Operand B (for LUI): B
`define ALU_NOT            4'b1011     // Bitwise NOT: ~A

// ----------------------------------------------------------------------------
// Branch funct3 condition codes
// ----------------------------------------------------------------------------
`define BR_BEQ             3'b000      // Branch if Equal
`define BR_BNE             3'b001      // Branch if Not Equal
`define BR_BLT             3'b100      // Branch if Less Than (signed)
`define BR_BGE             3'b101      // Branch if Greater or Equal (signed)
`define BR_BLTU            3'b110      // Branch if Less Than (unsigned)
`define BR_BGEU            3'b111      // Branch if Greater or Equal (unsigned)

// ----------------------------------------------------------------------------
// Memory-Mapped Peripheral Base Addresses (RISC-V memory space)
// ----------------------------------------------------------------------------
`define MEM_IMEM_BASE      32'h0000_0000 // 4 KB Instruction Memory (0x0000_0000 - 0x0000_0FFF)
`define MEM_DMEM_BASE      32'h0000_2000 // 4 KB Data Memory (0x0000_2000 - 0x0000_2FFF)
`define PERIPH_MAILBOX     32'h8000_0000 // Mailbox / Shared Status Registers
`define PERIPH_UART        32'h8000_0100 // UART Controller (Data: 0x8000_0100, Stat: 0x8000_0104)
`define PERIPH_GPIO        32'h8000_0200 // GPIO / LEDs

`endif // RISCV_DEFINES_VH

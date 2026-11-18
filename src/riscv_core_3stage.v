`timescale 1ns / 1ps
`include "riscv_defines.vh"

module riscv_core_3stage (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        enable,          // Core enable control from PS / AXI
    
    // Instruction Memory Interface (Fetch Stage)
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,
    
    // Data Memory / Bus Interface (Memory / Writeback Stage)
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    output wire [3:0]  dmem_be,
    output wire        dmem_re,
    input  wire [31:0] dmem_rdata,
    input  wire        bus_stall,       // External peripheral wait-state stall
    
    // Debug & Performance Monitoring
    output wire [31:0] dbg_pc,
    output wire [31:0] dbg_inst,
    output wire [31:0] dbg_alu_result,
    output wire [31:0] dbg_cycle_count,
    output wire [31:0] dbg_inst_count,
    output wire        dbg_halted
);

    // ========================================================================
    // Internal Signals & Forwarding Declarations
    // ========================================================================
    wire branch_taken;
    wire [31:0] branch_target;
    wire jump_taken;
    wire [31:0] jump_target;
    wire redirect_pc = (branch_taken || jump_taken);
    wire [31:0] next_redirect_target = branch_taken ? branch_target : jump_target;

    wire load_use_hazard;
    wire stall = load_use_hazard || bus_stall || (!enable);
    wire flush = redirect_pc;

    // Performance Counters
    reg [31:0] cycle_count;
    reg [31:0] inst_count;
    reg        core_halted;
    reg        wb_valid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cycle_count <= 32'd0;
            inst_count  <= 32'd0;
        end else if (enable && !core_halted) begin
            cycle_count <= cycle_count + 1'b1;
            if (wb_valid) begin // Exact instruction retirement at Stage 3
                inst_count <= inst_count + 1'b1;
            end
        end
    end

    // ========================================================================
    // STAGE 1: INSTRUCTION FETCH (IF)
    // ========================================================================
    reg [31:0] if_pc;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            if_pc <= 32'h0000_0000;
        end else if (enable) begin
            if (redirect_pc) begin
                if_pc <= next_redirect_target;
            end else if (!stall) begin
                if_pc <= if_pc + 32'd4;
            end
        end
    end

    assign imem_addr = if_pc;

    // ------------------------------------------------------------------------
    // Pipeline Register: IF -> ID/EX (Stage 1 to Stage 2)
    // ------------------------------------------------------------------------
    reg [31:0] id_pc;
    reg [31:0] id_inst;
    reg        id_valid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_pc    <= 32'd0;
            id_inst  <= 32'h0000_0013; // NOP (addi x0, x0, 0)
            id_valid <= 1'b0;
        end else if (enable) begin
            if (flush) begin
                id_pc    <= 32'd0;
                id_inst  <= 32'h0000_0013; // Flush pipeline to NOP on branch/jump
                id_valid <= 1'b0;
            end else if (!stall) begin
                id_pc    <= if_pc;
                id_inst  <= imem_rdata;
                id_valid <= 1'b1;
            end
        end
    end

    // ========================================================================
    // STAGE 2: INSTRUCTION DECODE & EXECUTION (ID/EX)
    // ========================================================================
    wire [6:0] opcode = id_inst[6:0];
    wire [4:0] rd     = id_inst[11:7];
    wire [2:0] funct3 = id_inst[14:12];
    wire [4:0] rs1    = id_inst[19:15];
    wire [4:0] rs2    = id_inst[24:20];
    wire [6:0] funct7 = id_inst[31:25];

    // Decode Instruction Types
    wire is_r_type  = (opcode == `OPCODE_R_TYPE);
    wire is_i_type  = (opcode == `OPCODE_I_TYPE);
    wire is_load    = (opcode == `OPCODE_LOAD);
    wire is_store   = (opcode == `OPCODE_STORE);
    wire is_branch  = (opcode == `OPCODE_BRANCH);
    wire is_jal     = (opcode == `OPCODE_JAL);
    wire is_jalr    = (opcode == `OPCODE_JALR);
    wire is_lui     = (opcode == `OPCODE_LUI);
    wire is_auipc   = (opcode == `OPCODE_AUIPC);
    wire is_system  = (opcode == `OPCODE_SYSTEM);

    // Immediate Field Extractions
    wire [31:0] imm_i = {{20{id_inst[31]}}, id_inst[31:20]};
    wire [31:0] imm_s = {{20{id_inst[31]}}, id_inst[31:25], id_inst[11:7]};
    wire [31:0] imm_b = {{20{id_inst[31]}}, id_inst[7], id_inst[30:25], id_inst[11:8], 1'b0};
    wire [31:0] imm_u = {id_inst[31:12], 12'b0};
    wire [31:0] imm_j = {{12{id_inst[31]}}, id_inst[19:12], id_inst[20], id_inst[30:21], 1'b0};

    // Halt on ECALL / EBREAK or Self-Loop (BEQ x0, x0, 0 or JAL x0, 0)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            core_halted <= 1'b0;
        end else if (id_valid && (
            is_system || 
            (is_branch && funct3 == `BR_BEQ && rs1 == rs2 && imm_b == 32'd0) ||
            (is_jal && rd == 5'd0 && imm_j == 32'd0)
        )) begin
            core_halted <= 1'b1; // Halted on software stop / loop
        end
    end

    // Register File Instantiation
    wire [31:0] rf_rs1_rdata;
    wire [31:0] rf_rs2_rdata;

    // Forwarding declarations from Stage 3 (MEM/WB)
    reg  [4:0]  wb_rd;
    reg         wb_reg_write;
    wire [31:0] wb_final_result;
    reg         wb_is_load;

    riscv_regfile u_regfile (
        .clk(clk),
        .rst_n(rst_n),
        .rs1_addr(rs1),
        .rs2_addr(rs2),
        .rd_addr(wb_rd),
        .rd_wdata(wb_final_result),
        .reg_write_en(wb_reg_write),
        .rs1_rdata(rf_rs1_rdata),
        .rs2_rdata(rf_rs2_rdata)
    );

    // ------------------------------------------------------------------------
    // Forwarding Unit (RAW Hazard Mitigation: Stage 3 MEM/WB -> Stage 2 ID/EX)
    // ------------------------------------------------------------------------
    wire fwd_a_wb = (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == rs1));
    wire fwd_b_wb = (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == rs2));

    wire [31:0] fwd_rs1_data = fwd_a_wb ? wb_final_result : rf_rs1_rdata;
    wire [31:0] fwd_rs2_data = fwd_b_wb ? wb_final_result : rf_rs2_rdata;

    // ------------------------------------------------------------------------
    // Load Hazard Management (Direct Stage 2 Address Launch + Forwarding)
    // ------------------------------------------------------------------------
    assign load_use_hazard = 1'b0;

    // ------------------------------------------------------------------------
    // ALU Control Decoder
    // ------------------------------------------------------------------------
    reg [3:0] alu_ctrl;
    always @(*) begin
        if (is_r_type) begin
            case (funct3)
                3'b000:  alu_ctrl = funct7[5] ? `ALU_SUB : `ALU_ADD;
                3'b001:  alu_ctrl = `ALU_SLL;
                3'b010:  alu_ctrl = `ALU_SLT;
                3'b011:  alu_ctrl = `ALU_SLTU;
                3'b100:  alu_ctrl = `ALU_XOR;
                3'b101:  alu_ctrl = funct7[5] ? `ALU_SRA : `ALU_SRL;
                3'b110:  alu_ctrl = `ALU_OR;
                3'b111:  alu_ctrl = `ALU_AND;
                default: alu_ctrl = `ALU_ADD;
            endcase
        end else if (is_i_type) begin
            case (funct3)
                3'b000:  alu_ctrl = `ALU_ADD; // ADDI
                3'b001:  alu_ctrl = `ALU_SLL; // SLLI
                3'b010:  alu_ctrl = `ALU_SLT; // SLTI
                3'b011:  alu_ctrl = `ALU_SLTU; // SLTIU
                3'b100:  alu_ctrl = `ALU_XOR; // XORI
                3'b101:  alu_ctrl = funct7[5] ? `ALU_SRA : `ALU_SRL; // SRAI / SRLI
                3'b110:  alu_ctrl = `ALU_OR;  // ORI
                3'b111:  alu_ctrl = `ALU_AND; // ANDI
                default: alu_ctrl = `ALU_ADD;
            endcase
        end else if (is_lui) begin
            alu_ctrl = `ALU_PASS_B;
        end else if (is_auipc || is_load || is_store || is_jal || is_jalr) begin
            alu_ctrl = `ALU_ADD;
        end else begin
            alu_ctrl = `ALU_ADD;
        end
    end

    // ------------------------------------------------------------------------
    // ALU Operand Multiplexers
    // ------------------------------------------------------------------------
    wire [31:0] alu_operand_a = (is_lui) ? 32'd0 :
                                (is_auipc || is_jal) ? id_pc :
                                fwd_rs1_data;

    wire [31:0] alu_operand_b = (is_r_type)  ? fwd_rs2_data :
                                (is_i_type)  ? imm_i :
                                (is_load)    ? imm_i :
                                (is_store)   ? imm_s :
                                (is_lui)     ? imm_u :
                                (is_auipc)   ? imm_u :
                                (is_jal || is_jalr) ? 32'd4 : // Return address calculation (PC + 4)
                                imm_i;

    // ------------------------------------------------------------------------
    // 32-bit ALU Core Instantiation (Executed in Stage 2)
    // ------------------------------------------------------------------------
    wire [31:0] stage2_alu_result;
    wire        alu_zero;
    wire        alu_less_signed;
    wire        alu_less_unsigned;

    riscv_alu u_alu (
        .operand_a(alu_operand_a),
        .operand_b(alu_operand_b),
        .alu_ctrl(alu_ctrl),
        .alu_result(stage2_alu_result),
        .zero_flag(alu_zero),
        .less_signed(alu_less_signed),
        .less_unsigned(alu_less_unsigned)
    );

    // ------------------------------------------------------------------------
    // Branch & Jump Condition Evaluation (Stage 2)
    // ------------------------------------------------------------------------
    reg branch_condition_met;
    always @(*) begin
        case (funct3)
            `BR_BEQ:  branch_condition_met = (fwd_rs1_data == fwd_rs2_data);
            `BR_BNE:  branch_condition_met = (fwd_rs1_data != fwd_rs2_data);
            `BR_BLT:  branch_condition_met = ($signed(fwd_rs1_data) < $signed(fwd_rs2_data));
            `BR_BGE:  branch_condition_met = ($signed(fwd_rs1_data) >= $signed(fwd_rs2_data));
            `BR_BLTU: branch_condition_met = (fwd_rs1_data < fwd_rs2_data);
            `BR_BGEU: branch_condition_met = (fwd_rs1_data >= fwd_rs2_data);
            default:  branch_condition_met = 1'b0;
        endcase
    end

    assign branch_taken  = id_valid && is_branch && branch_condition_met;
    assign branch_target = id_pc + imm_b;

    assign jump_taken    = id_valid && (is_jal || is_jalr);
    assign jump_target   = is_jal ? (id_pc + imm_j) : ((fwd_rs1_data + imm_i) & ~32'd1);

    // Writeback Enable & Memory Control generation in Stage 2
    wire id_reg_write = id_valid && (is_r_type || is_i_type || is_load || is_lui || is_auipc || is_jal || is_jalr);
    wire id_mem_read  = id_valid && is_load;
    wire id_mem_write = id_valid && is_store;

    // Byte Enable Generation (SB, SH, SW)
    reg [3:0] id_mem_be;
    always @(*) begin
        case (funct3[1:0])
            2'b00: begin // SB (Byte)
                case (stage2_alu_result[1:0])
                    2'b00: id_mem_be = 4'b0001;
                    2'b01: id_mem_be = 4'b0010;
                    2'b10: id_mem_be = 4'b0100;
                    2'b11: id_mem_be = 4'b1000;
                endcase
            end
            2'b01: begin // SH (Halfword)
                id_mem_be = stage2_alu_result[1] ? 4'b1100 : 4'b0011;
            end
            default: begin // SW (Word)
                id_mem_be = 4'b1111;
            end
        endcase
    end

    // Align store data to match byte offset
    reg [31:0] id_store_wdata;
    always @(*) begin
        case (funct3[1:0])
            2'b00: id_store_wdata = {4{fwd_rs2_data[7:0]}};
            2'b01: id_store_wdata = {2{fwd_rs2_data[15:0]}};
            default: id_store_wdata = fwd_rs2_data;
        endcase
    end

    // ------------------------------------------------------------------------
    // Pipeline Register: ID/EX -> MEM/WB (Stage 2 to Stage 3)
    // ------------------------------------------------------------------------
    reg [31:0] wb_pc;
    reg [31:0] wb_alu_res;
    reg [31:0] wb_mem_wdata;
    reg        wb_mem_read;
    reg        wb_mem_write;
    reg [3:0]  wb_mem_be;
    reg [2:0]  wb_funct3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wb_pc        <= 32'd0;
            wb_alu_res   <= 32'd0;
            wb_mem_wdata <= 32'd0;
            wb_rd        <= 5'd0;
            wb_reg_write <= 1'b0;
            wb_mem_read  <= 1'b0;
            wb_mem_write <= 1'b0;
            wb_mem_be    <= 4'd0;
            wb_is_load   <= 1'b0;
            wb_funct3    <= 3'd0;
            wb_valid     <= 1'b0;
        end else if (enable) begin
            if (bus_stall) begin
                // Freeze Stage 3 during bus wait-states
            end else if (load_use_hazard) begin
                // Inject bubble (NOP) into Stage 3
                wb_pc        <= 32'd0;
                wb_alu_res   <= 32'd0;
                wb_mem_wdata <= 32'd0;
                wb_rd        <= 5'd0;
                wb_reg_write <= 1'b0;
                wb_mem_read  <= 1'b0;
                wb_mem_write <= 1'b0;
                wb_mem_be    <= 4'd0;
                wb_is_load   <= 1'b0;
                wb_funct3    <= 3'd0;
                wb_valid     <= 1'b0;
            end else begin
                wb_pc        <= id_pc;
                wb_alu_res   <= (is_jal || is_jalr) ? (id_pc + 32'd4) : stage2_alu_result;
                wb_mem_wdata <= id_store_wdata;
                wb_rd        <= rd;
                wb_reg_write <= id_reg_write;
                wb_mem_read  <= id_mem_read;
                wb_mem_write <= id_mem_write;
                wb_mem_be    <= id_mem_be;
                wb_is_load   <= is_load;
                wb_funct3    <= funct3;
                wb_valid     <= id_valid;
            end
        end
    end

    // ========================================================================
    // STAGE 3: MEMORY ACCESS & WRITEBACK (MEM/WB)
    // ========================================================================
    assign dmem_addr  = (id_mem_read || id_mem_write) ? stage2_alu_result : wb_alu_res;
    assign dmem_wdata = id_store_wdata;
    assign dmem_we    = id_mem_write && (!stall);
    assign dmem_be    = id_mem_be;
    assign dmem_re    = id_mem_read && (!stall);

    // Load Data Alignment & Sign Extension (LB, LH, LW, LBU, LHU)
    reg [31:0] formatted_load_data;
    always @(*) begin
        case (wb_funct3)
            3'b000: begin // LB (Signed byte)
                case (wb_alu_res[1:0])
                    2'b00: formatted_load_data = {{24{dmem_rdata[7]}},  dmem_rdata[7:0]};
                    2'b01: formatted_load_data = {{24{dmem_rdata[15]}}, dmem_rdata[15:8]};
                    2'b10: formatted_load_data = {{24{dmem_rdata[23]}}, dmem_rdata[23:16]};
                    2'b11: formatted_load_data = {{24{dmem_rdata[31]}}, dmem_rdata[31:24]};
                endcase
            end
            3'b001: begin // LH (Signed halfword)
                formatted_load_data = wb_alu_res[1] ?
                    {{16{dmem_rdata[31]}}, dmem_rdata[31:16]} :
                    {{16{dmem_rdata[15]}}, dmem_rdata[15:0]};
            end
            3'b010: begin // LW (Word)
                formatted_load_data = dmem_rdata;
            end
            3'b100: begin // LBU (Unsigned byte)
                case (wb_alu_res[1:0])
                    2'b00: formatted_load_data = {24'd0, dmem_rdata[7:0]};
                    2'b01: formatted_load_data = {24'd0, dmem_rdata[15:8]};
                    2'b10: formatted_load_data = {24'd0, dmem_rdata[23:16]};
                    2'b11: formatted_load_data = {24'd0, dmem_rdata[31:24]};
                endcase
            end
            3'b101: begin // LHU (Unsigned halfword)
                formatted_load_data = wb_alu_res[1] ?
                    {16'd0, dmem_rdata[31:16]} :
                    {16'd0, dmem_rdata[15:0]};
            end
            default: formatted_load_data = dmem_rdata;
        endcase
    end

    // Final Multiplexer for Writeback Result (ALU vs Memory Load)
    assign wb_final_result = wb_is_load ? formatted_load_data : wb_alu_res;

    // ------------------------------------------------------------------------
    // Debug Outputs
    // ------------------------------------------------------------------------
    assign dbg_pc          = id_pc;
    assign dbg_inst        = id_inst;
    assign dbg_alu_result  = stage2_alu_result;
    assign dbg_cycle_count = cycle_count;
    assign dbg_inst_count  = inst_count;
    assign dbg_halted      = core_halted;

endmodule

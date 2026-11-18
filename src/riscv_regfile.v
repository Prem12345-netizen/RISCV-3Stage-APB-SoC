// ============================================================================
// File: riscv_regfile.v
// Description: 32 x 32-bit Register File for RV32I Processor with Internal Forwarding
// Target: Xilinx Zynq-7000 (xc7z020clg400-1) - PYNQ
// ============================================================================

`timescale 1ns / 1ps

module riscv_regfile (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [4:0]  rs1_addr,
    input  wire [4:0]  rs2_addr,
    input  wire [4:0]  rd_addr,
    input  wire [31:0] rd_wdata,
    input  wire        reg_write_en,
    output wire [31:0] rs1_rdata,
    output wire [31:0] rs2_rdata
);

    reg [31:0] registers [0:31];
    integer i;

    // Synchronous write port with asynchronous reset
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) begin
                registers[i] <= 32'd0;
            end
        end else begin
            if (reg_write_en && (rd_addr != 5'd0)) begin
                registers[rd_addr] <= rd_wdata;
            end
        end
    end

    // Asynchronous read ports with internal write-to-read forwarding:
    // If reading and writing the same register in the same cycle, forward new data.
    assign rs1_rdata = (rs1_addr == 5'd0) ? 32'd0 :
                       (reg_write_en && (rd_addr == rs1_addr)) ? rd_wdata :
                       registers[rs1_addr];

    assign rs2_rdata = (rs2_addr == 5'd0) ? 32'd0 :
                       (reg_write_en && (rd_addr == rs2_addr)) ? rd_wdata :
                       registers[rs2_addr];

endmodule

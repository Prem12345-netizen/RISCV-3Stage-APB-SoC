`timescale 1ns / 1ps

module riscv_data_mem (
    input  wire        clk,
    
    // Port A: RISC-V Core Memory Access
    input  wire [31:0] cpu_addr,
    input  wire [31:0] cpu_wdata,
    input  wire        cpu_we,
    input  wire [3:0]  cpu_be,
    output reg  [31:0] cpu_rdata,
    
    // Port B: AXI-Lite Slave Interface from PS
    input  wire        axi_en,
    input  wire [3:0]  axi_we,
    input  wire [31:0] axi_addr,
    input  wire [31:0] axi_wdata,
    output reg  [31:0] axi_rdata
);

    reg [31:0] ram [0:1023];

    wire [9:0] cpu_word_idx = cpu_addr[11:2];
    wire [9:0] axi_word_idx = axi_addr[11:2];

    // Port A: RISC-V synchronous write with byte enables (Canonical Xilinx BRAM template)
    always @(posedge clk) begin
        if (cpu_we) begin
            if (cpu_be[0]) ram[cpu_word_idx][7:0]   <= cpu_wdata[7:0];
            if (cpu_be[1]) ram[cpu_word_idx][15:8]  <= cpu_wdata[15:8];
            if (cpu_be[2]) ram[cpu_word_idx][23:16] <= cpu_wdata[23:16];
            if (cpu_be[3]) ram[cpu_word_idx][31:24] <= cpu_wdata[31:24];
        end
        cpu_rdata <= ram[cpu_word_idx];
    end

    // Port B: AXI-Lite synchronous read / write from PS
    always @(posedge clk) begin
        if (axi_en) begin
            if (axi_we[0]) ram[axi_word_idx][7:0]   <= axi_wdata[7:0];
            if (axi_we[1]) ram[axi_word_idx][15:8]  <= axi_wdata[15:8];
            if (axi_we[2]) ram[axi_word_idx][23:16] <= axi_wdata[23:16];
            if (axi_we[3]) ram[axi_word_idx][31:24] <= axi_wdata[31:24];
            axi_rdata <= ram[axi_word_idx];
        end
    end

    integer j;
    initial begin
        for (j = 0; j < 1024; j = j + 1) begin
            ram[j] = 32'd0;
        end
    end

endmodule


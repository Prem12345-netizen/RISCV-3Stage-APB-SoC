`timescale 1ns / 1ps

module riscv_instruction_mem (
    input  wire        clk,
    
    // Port A: RISC-V Core Fetch Interface
    input  wire [31:0] if_addr,
    output reg  [31:0] if_rdata,
    
    // Port B: AXI-Lite Slave Interface from PS
    input  wire        axi_en,
    input  wire        axi_we,
    input  wire [31:0] axi_addr,
    input  wire [31:0] axi_wdata,
    output reg  [31:0] axi_rdata
);

    // 1024 words = 4096 bytes
    reg [31:0] mem [0:1023];

    // Word indexing
    wire [9:0] if_word_idx  = if_addr[11:2];
    wire [9:0] axi_word_idx = axi_addr[11:2];

    // Synchronous reads with low-latency registered outputs
    always @(posedge clk) begin
        if_rdata <= mem[if_word_idx];
    end

    always @(posedge clk) begin
        if (axi_en) begin
            if (axi_we) begin
                mem[axi_word_idx] <= axi_wdata;
            end
            axi_rdata <= mem[axi_word_idx];
        end
    end


    integer i;
    initial begin
        // Initialize all words with NOPs (addi x0, x0, 0)
        for (i = 0; i < 1024; i = i + 1) begin
            mem[i] = 32'h0000_0013;
        end


        mem[0]  = 32'h00F00093; // addi x1, x0, 15
        mem[1]  = 32'h01900113; // addi x2, x0, 25
        mem[2]  = 32'h002081B3; // add  x3, x1, x2
        mem[3]  = 32'h40110233; // sub  x4, x2, x1
        mem[4]  = 32'h0020F2B3; // and  x5, x1, x2
        mem[5]  = 32'h0020E333; // or   x6, x1, x2
        mem[6]  = 32'h0020C3B3; // xor  x7, x1, x2
        mem[7]  = 32'h00409433; // sll  x8, x1, x4
        mem[8]  = 32'h004454B3; // srl  x9, x8, x4
        mem[9]  = 32'h0020A533; // slt  x10, x1, x2
        mem[10] = 32'h123455B7; // lui  x11, 0x12345
        mem[11] = 32'h67858593; // addi x11, x11, 0x678
        mem[12] = 32'h00302023; // sw   x3, 0(x0)
        mem[13] = 32'h00402223; // sw   x4, 4(x0)
        mem[14] = 32'h00502423; // sw   x5, 8(x0)
        mem[15] = 32'h00602623; // sw   x6, 12(x0)
        mem[16] = 32'h00702823; // sw   x7, 16(x0)
        mem[17] = 32'h00002603; // lw   x12, 0(x0)  (Load-use test)
        mem[18] = 32'h001606B3; // add  x13, x12, x1 (40 + 15 = 55)
        mem[19] = 32'h00D02A23; // sw   x13, 20(x0)

        // Branch test: BEQ x1, x1, +8 (taken branch, test pipeline flush)
        mem[20] = 32'h00108463; // beq  x1, x1, 8  -> jumps to PC 0x58 (mem[22])
        mem[21] = 32'h00000013; // nop (should be flushed!)
        mem[22] = 32'h00100713; // addi x14, x0, 1 (branch success flag)
        mem[23] = 32'h00E02C23; // sw   x14, 24(x0)

        // Store completion signature: 0xCAFE_BABE at 0x1FC
        mem[24] = 32'hCAFEC7B7; // lui  x15, 0xCAFEC (compensate for negative immediate -1346)
        mem[25] = 32'hABE78793; // addi x15, x15, -1346 (0xCAFEC000 - 1346 = 0xCAFEBABE)
        mem[26] = 32'h1EF02E23; // sw   x15, 508(x0)

        // Infinite loop (JAL x0, 0 -> PC 0x6C = self loop)
        mem[27] = 32'h0000006F; // jal  x0, 0 (Halt loop)
    end

endmodule

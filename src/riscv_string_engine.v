// ============================================================================
// File: riscv_string_engine.v
// Description: Arbitrary String Mailbox & Hardware Processing Engine
//              Allows user to pass ANY custom text string from Vitis terminal,
//              compute statistics (length, 32-bit checksum/hash, case conversion),
//              and transmit over the PL UART.
// Target: Xilinx Zynq-7000 (xc7z020clg400-1) - PYNQ
// ============================================================================

`timescale 1ns / 1ps

module riscv_string_engine (
    input  wire        clk,
    input  wire        rst_n,
    
    // Control & Command Interface (from AXI-Lite / PS)
    input  wire        start_cmd,
    input  wire [2:0]  cmd_mode,      // 0=Pass-through TX, 1=Uppercase, 2=Reverse, 3=Checksum
    input  wire [7:0]  str_len,       // Number of characters (1 to 256)
    output reg         engine_busy,
    output reg         engine_done,
    output reg  [31:0] str_checksum,
    
    // Shared String RAM Interface (Port A: PS writes, Port B: Engine reads/writes)
    input  wire        ps_mem_en,
    input  wire        ps_mem_we,
    input  wire [7:0]  ps_mem_addr,
    input  wire [7:0]  ps_mem_wdata,
    output wire [7:0]  ps_mem_rdata,
    
    // Direct UART Transmitter Control Interface
    output reg  [7:0]  uart_tx_data,
    output reg         uart_tx_start,
    input  wire        uart_tx_busy,
    input  wire        uart_tx_done
);

    // 256-byte Dual-Port String Buffer
    reg [7:0] string_ram [0:255];
    reg [7:0] ram_out_a;
    reg [7:0] ram_out_b;

    // Port A (PS Access): Distributed RAM with asynchronous read & synchronous write
    always @(posedge clk) begin
        if (ps_mem_en && ps_mem_we) begin
            string_ram[ps_mem_addr] <= ps_mem_wdata;
        end
    end
    assign ps_mem_rdata = string_ram[ps_mem_addr];

    // Engine Internal Registers
    localparam S_IDLE    = 3'b000;
    localparam S_READ    = 3'b001;
    localparam S_PROCESS = 3'b010;
    localparam S_TX_WAIT = 3'b011;
    localparam S_NEXT    = 3'b100;
    localparam S_DONE    = 3'b101;

    reg [2:0] state;
    reg [7:0] curr_idx;
    reg [7:0] char_to_send;
    reg [3:0] wait_cnt;

    // Process byte: uppercase conversion
    function [7:0] to_upper;
        input [7:0] c;
        begin
            if (c >= 8'h61 && c <= 8'h7A) // 'a' - 'z'
                to_upper = c - 8'h20;
            else
                to_upper = c;
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= S_IDLE;
            curr_idx      <= 8'd0;
            engine_busy   <= 1'b0;
            engine_done   <= 1'b0;
            str_checksum  <= 32'd0;
            uart_tx_data  <= 8'd0;
            uart_tx_start <= 1'b0;
            char_to_send  <= 8'd0;
            wait_cnt      <= 4'd0;
        end else begin
            uart_tx_start <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (start_cmd) begin
                        engine_done <= 1'b0;
                        if (str_len > 8'd0) begin
                            engine_busy  <= 1'b1;
                            curr_idx     <= 8'd0;
                            str_checksum <= 32'h55AA_55AA; // Initial seed
                            state        <= S_READ;
                        end else begin
                            engine_busy  <= 1'b0;
                            engine_done  <= 1'b1; // Empty string completes immediately
                            str_checksum <= 32'h55AA_55AA;
                            state        <= S_IDLE;
                        end
                    end else begin
                        engine_busy <= 1'b0;
                    end
                end

                S_READ: begin
                    // Read current byte from string RAM
                    ram_out_b <= string_ram[curr_idx];
                    state     <= S_PROCESS;
                end

                S_PROCESS: begin
                    // Compute rolling checksum
                    str_checksum <= {str_checksum[30:0], str_checksum[31]} ^ {24'd0, ram_out_b} + 32'd1;

                    // Apply command transformation
                    if (cmd_mode == 3'b001) begin
                        char_to_send <= to_upper(ram_out_b);
                    end else begin
                        char_to_send <= ram_out_b;
                    end

                    // Send to UART if transmitter is ready, or skip UART if checksum only (mode 2)
                    if (cmd_mode == 3'b010) begin
                        state <= S_NEXT; // Checksum only: do not output to UART
                    end else if (!uart_tx_busy) begin
                        uart_tx_data  <= (cmd_mode == 3'b001) ? to_upper(ram_out_b) : ram_out_b;
                        uart_tx_start <= 1'b1;
                        state         <= S_TX_WAIT;
                    end
                end

                S_TX_WAIT: begin
                    if (uart_tx_done) begin
                        state <= S_NEXT;
                    end
                end

                S_NEXT: begin
                    if (curr_idx < (str_len - 1'b1)) begin
                        curr_idx <= curr_idx + 1'b1;
                        state    <= S_READ;
                    end else begin
                        state <= S_DONE;
                    end
                end

                S_DONE: begin
                    engine_busy <= 1'b0;
                    engine_done <= 1'b1;
                    state       <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

    integer k;
    initial begin
        for (k = 0; k < 256; k = k + 1) begin
            string_ram[k] = 8'd0;
        end
    end

endmodule



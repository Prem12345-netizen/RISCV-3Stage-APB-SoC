
`timescale 1ns / 1ps

module riscv_uart #(
    parameter CLKS_PER_BIT = 434 // 50,000,000 Hz / 115,200 baud = 434 cycles
)(
    input  wire       lk,
    input  wire       rst_n,
    
    // Physical Serial Pins
    output wire       uart_tx,
    input  wire       uart_rx,
    input  wire       loopback_en,   // 1 = Internal loopback (TX tied to RX)
    
    // Transmitter Interface
    input  wire [7:0] tx_data,
    input  wire       tx_start,
    output wire       tx_busy,
    output reg        tx_done,
    
    // Receiver Interface
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    input  wire       rx_ack
);

    // ------------------------------------------------------------------------
    // UART TRANSMITTER Declarations
    // ------------------------------------------------------------------------
    localparam TX_IDLE  = 2'b00;
    localparam TX_START = 2'b01;
    localparam TX_DATA  = 2'b10;
    localparam TX_STOP  = 2'b11;

    reg [1:0]  tx_state;
    reg [15:0] tx_clk_count;
    reg [2:0]  tx_bit_idx;
    reg [7:0]  tx_shift_reg;
    reg        tx_out_reg;

    assign uart_tx = tx_out_reg;
    assign tx_busy = (tx_state != TX_IDLE);

    // Mux RX input: external pin or internal loopback
    wire rx_pin = loopback_en ? tx_out_reg : uart_rx;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_state     <= TX_IDLE;
            tx_clk_count <= 16'd0;
            tx_bit_idx   <= 3'd0;
            tx_shift_reg <= 8'd0;
            tx_out_reg   <= 1'b1;
            tx_done      <= 1'b0;
        end else begin
            tx_done <= 1'b0;
            case (tx_state)
                TX_IDLE: begin
                    tx_out_reg   <= 1'b1;
                    tx_clk_count <= 16'd0;
                    tx_bit_idx   <= 3'd0;
                    if (tx_start) begin
                        tx_shift_reg <= tx_data;
                        tx_out_reg   <= 1'b0; // Start bit begins immediately
                        tx_state     <= TX_START;
                    end
                end

                TX_START: begin
                    if (tx_clk_count < CLKS_PER_BIT - 1) begin
                        tx_clk_count <= tx_clk_count + 1'b1;
                    end else begin
                        tx_clk_count <= 16'd0;
                        tx_out_reg   <= tx_shift_reg[0]; // Bit 0 precisely on boundary
                        tx_state     <= TX_DATA;
                    end
                end

                TX_DATA: begin
                    if (tx_clk_count < CLKS_PER_BIT - 1) begin
                        tx_clk_count <= tx_clk_count + 1'b1;
                    end else begin
                        tx_clk_count <= 16'd0;
                        if (tx_bit_idx < 3'd7) begin
                            tx_out_reg <= tx_shift_reg[tx_bit_idx + 1]; // Next bit precisely on boundary
                            tx_bit_idx <= tx_bit_idx + 1'b1;
                        end else begin
                            tx_out_reg <= 1'b1; // Stop bit precisely on boundary
                            tx_bit_idx <= 3'd0;
                            tx_state   <= TX_STOP;
                        end
                    end
                end

                TX_STOP: begin
                    tx_out_reg <= 1'b1;
                    if (tx_clk_count < CLKS_PER_BIT - 1) begin
                        tx_clk_count <= tx_clk_count + 1'b1;
                    end else begin
                        tx_clk_count <= 16'd0;
                        tx_state     <= TX_IDLE;
                        tx_done      <= 1'b1;
                    end
                end

                default: tx_state <= TX_IDLE;
            endcase
        end
    end

    // ------------------------------------------------------------------------
    // UART RECEIVER
    // ------------------------------------------------------------------------
    localparam RX_IDLE  = 2'b00;
    localparam RX_START = 2'b01;
    localparam RX_DATA  = 2'b10;
    localparam RX_STOP  = 2'b11;

    // Double-flop synchronizer for asynchronous RX input
    reg rx_sync_0, rx_sync_1;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync_0 <= 1'b1;
            rx_sync_1 <= 1'b1;
        end else begin
            rx_sync_0 <= rx_pin;
            rx_sync_1 <= rx_sync_0;
        end
    end

    reg [1:0]  rx_state;
    reg [15:0] rx_clk_count;
    reg [2:0]  rx_bit_idx;
    reg [7:0]  rx_byte_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_state     <= RX_IDLE;
            rx_clk_count <= 16'd0;
            rx_bit_idx   <= 3'd0;
            rx_byte_reg  <= 8'd0;
            rx_data      <= 8'd0;
            rx_valid     <= 1'b0;
        end else begin
            if (rx_valid) begin
                rx_valid <= 1'b0; // 1-cycle strobe
            end
            if (rx_ack) begin
                rx_valid <= 1'b0;
            end

            case (rx_state)
                RX_IDLE: begin
                    rx_clk_count <= 16'd0;
                    rx_bit_idx   <= 3'd0;
                    if (rx_sync_1 == 1'b0) begin // Falling edge start bit
                        rx_state <= RX_START;
                    end
                end

                RX_START: begin
                    // Sample at middle of start bit
                    if (rx_clk_count == (CLKS_PER_BIT / 2)) begin
                        if (rx_sync_1 == 1'b0) begin
                            rx_clk_count <= 16'd0;
                            rx_state     <= RX_DATA;
                        end else begin
                            rx_state <= RX_IDLE; // False start glitch
                        end
                    end else begin
                        rx_clk_count <= rx_clk_count + 1'b1;
                    end
                end

                RX_DATA: begin
                    if (rx_clk_count < CLKS_PER_BIT - 1) begin
                        rx_clk_count <= rx_clk_count + 1'b1;
                    end else begin
                        rx_clk_count            <= 16'd0;
                        rx_byte_reg[rx_bit_idx] <= rx_sync_1;
                        if (rx_bit_idx < 3'd7) begin
                            rx_bit_idx <= rx_bit_idx + 1'b1;
                        end else begin
                            rx_bit_idx <= 3'd0;
                            rx_state   <= RX_STOP;
                        end
                    end
                end

                RX_STOP: begin
                    if (rx_clk_count < CLKS_PER_BIT - 1) begin
                        rx_clk_count <= rx_clk_count + 1'b1;
                    end else begin
                        rx_clk_count <= 16'd0;
                        rx_data      <= rx_byte_reg;
                        rx_valid     <= 1'b1;
                        rx_state     <= RX_IDLE;
                    end
                end

                default: rx_state <= RX_IDLE;
            endcase
        end
    end

endmodule

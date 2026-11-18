`timescale 1ns / 1ps

module riscv_apb_top (
    // ------------------------------------------------------------------------
    // AMBA APB Slave Interface (Standard AMBA APB3/APB4)
    // ------------------------------------------------------------------------
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF apb_s, ASSOCIATED_RESET presetn" *)
    input  wire        pclk,       // APB Clock from PS

    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 presetn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        presetn,    // APB Reset (Active Low)

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PADDR" *)
    input  wire [31:0] paddr,      // APB Address Bus

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PSEL" *)
    input  wire        psel,       // APB Slave Select

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PENABLE" *)
    input  wire        penable,    // APB Enable / Strobe

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PWRITE" *)
    input  wire        pwrite,     // APB Direction (1 = Write, 0 = Read)

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PWDATA" *)
    input  wire [31:0] pwdata,     // APB Write Data

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PSTRB" *)
    input  wire [3:0]  pstrb,      // APB Write Byte Strobes

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PREADY" *)
    output wire        pready,     // APB Slave Ready Handshake

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PRDATA" *)
    output reg  [31:0] prdata,     // APB Read Data

    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 apb_s PSLVERR" *)
    output wire        pslverr,    // APB Slave Error Response

    // ------------------------------------------------------------------------
    // External Board I/O
    // ------------------------------------------------------------------------
    input  wire        sw0,        // Slide Switch SW0 on PYNQ board (Clock Enable)
    input  wire [3:0]  btn,        // Push Buttons BTN0..BTN3 on PYNQ board
    output wire [3:0]  led,        // Physical LEDs LD0..LD3 on PYNQ board
    output wire        uart_tx_pin,
    input  wire        uart_rx_pin
);

    // ------------------------------------------------------------------------
    // Physical Clock Gating via Slide Switch SW0 (Pin M20)
    // When SW0 is ON (1): Glitch-free clock is active to all logic.
    // When SW0 is OFF (0): Clock is gated off completely, freezing the processor.
    // ------------------------------------------------------------------------
`ifdef SYNTHESIS
    wire clk;
    BUFGCE #(
        .INIT_OUT(1'b0)
    ) u_bufgce_clock (
        .I(pclk),
        .CE(sw0),
        .O(clk)
    );
`else
    wire clk = pclk && sw0;
`endif

    wire rst_n = presetn;

    // ------------------------------------------------------------------------
    // APB Handshake Signals
    // Standard 0-wait-state APB slave: ready on ACCESS phase (penable high)
    // ------------------------------------------------------------------------
    assign pready  = 1'b1;
    assign pslverr = 1'b0;

    // APB Transfer Condition: transfer completes when psel && penable && pready
    wire apb_trans_valid = psel && penable;
    wire apb_wr_pulse    = apb_trans_valid && pwrite;
    wire apb_rd_pulse    = apb_trans_valid && (!pwrite);

    // Byte strobe handling (default to all bytes active if pstrb is zero or unasserted)
    wire [3:0] active_strb = (pstrb != 4'b0000) ? pstrb : 4'b1111;

    // ------------------------------------------------------------------------
    // Control & Status Registers
    // ------------------------------------------------------------------------
    reg [31:0] reg_control;       // 0x00: [0]=core_rst_n, [1]=core_en, [2]=loopback_en, [3]=led_direct
    reg [31:0] reg_alu_op_a;      // 0x1C: ALU Operand A [31:0]
    reg [31:0] reg_alu_op_b;      // 0x20: ALU Operand B [31:0]
    reg [3:0]  reg_alu_ctrl;      // 0x24: ALU Control Code
    reg [31:0] reg_uart_tx;       // 0x28: Manual UART TX data
    reg        uart_tx_manual_trig;
    reg [31:0] reg_str_ctrl;      // 0x30: [0]=start, [3:1]=mode, [15:8]=len
    reg [3:0]  reg_led_ctrl;      // 0x38: Direct LED Output Register
    reg        uart_rx_ack;

    wire core_reset_n = rst_n && reg_control[0];
    wire core_enable  = rst_n && reg_control[1];
    wire loopback_en  = reg_control[2];

    // ------------------------------------------------------------------------
    // Dedicated Direct Hardware ALU Unit (For Instant Instruction-Less Math)
    // ------------------------------------------------------------------------
    wire [31:0] direct_alu_result;
    wire        direct_alu_zero;

    riscv_alu u_direct_alu (
        .operand_a(reg_alu_op_a),
        .operand_b(reg_alu_op_b),
        .alu_ctrl(reg_alu_ctrl),
        .alu_result(direct_alu_result),
        .zero_flag(direct_alu_zero),
        .less_signed(),
        .less_unsigned()
    );

    // ------------------------------------------------------------------------
    // 3-Stage RISC-V Processor Core
    // ------------------------------------------------------------------------
    wire [31:0] cpu_imem_addr;
    wire [31:0] cpu_imem_rdata;

    wire [31:0] cpu_dmem_addr;
    wire [31:0] cpu_dmem_wdata;
    wire        cpu_dmem_we;
    wire [3:0]  cpu_dmem_be;
    wire        cpu_dmem_re;
    wire [31:0] cpu_dmem_rdata;

    wire [31:0] dbg_pc;
    wire [31:0] dbg_inst;
    wire [31:0] dbg_alu_result;
    wire [31:0] dbg_cycle_count;
    wire [31:0] dbg_inst_count;
    wire        dbg_halted;

    riscv_core_3stage u_riscv_core (
        .clk(clk),
        .rst_n(core_reset_n),
        .enable(core_enable),
        .imem_addr(cpu_imem_addr),
        .imem_rdata(cpu_imem_rdata),
        .dmem_addr(cpu_dmem_addr),
        .dmem_wdata(cpu_dmem_wdata),
        .dmem_we(cpu_dmem_we),
        .dmem_be(cpu_dmem_be),
        .dmem_re(cpu_dmem_re),
        .dmem_rdata(cpu_dmem_rdata),
        .bus_stall(1'b0),
        .dbg_pc(dbg_pc),
        .dbg_inst(dbg_inst),
        .dbg_alu_result(dbg_alu_result),
        .dbg_cycle_count(dbg_cycle_count),
        .dbg_inst_count(dbg_inst_count),
        .dbg_halted(dbg_halted)
    );

    // ------------------------------------------------------------------------
    // Dual-Port Instruction Memory (4 KB)
    // ------------------------------------------------------------------------
    wire apb_imem_wr_sel = apb_wr_pulse && (paddr[15:12] == 4'h1);
    wire apb_imem_rd_sel = (paddr[15:12] == 4'h1);
    wire [31:0] apb_imem_rdata;

    riscv_instruction_mem u_imem (
        .clk(clk),
        .if_addr(cpu_imem_addr),
        .if_rdata(cpu_imem_rdata),
        .axi_en(psel && (apb_imem_wr_sel || apb_imem_rd_sel)),
        .axi_we(apb_imem_wr_sel),
        .axi_addr(paddr),
        .axi_wdata(pwdata),
        .axi_rdata(apb_imem_rdata)
    );

    // ------------------------------------------------------------------------
    // Dual-Port Data Memory (4 KB with Byte Masking)
    // ------------------------------------------------------------------------
    wire apb_dmem_wr_sel = apb_wr_pulse && (paddr[15:12] == 4'h2);
    wire apb_dmem_rd_sel = (paddr[15:12] == 4'h2);
    wire [3:0]  apb_dmem_we  = apb_dmem_wr_sel ? active_strb : 4'b0000;
    wire [31:0] apb_dmem_rdata;

    riscv_data_mem u_dmem (
        .clk(clk),
        .cpu_addr(cpu_dmem_addr),
        .cpu_wdata(cpu_dmem_wdata),
        .cpu_we(cpu_dmem_we),
        .cpu_be(cpu_dmem_be),
        .cpu_rdata(cpu_dmem_rdata),
        .axi_en(psel && (apb_dmem_wr_sel || apb_dmem_rd_sel)),
        .axi_we(apb_dmem_we),
        .axi_addr(paddr),
        .axi_wdata(pwdata),
        .axi_rdata(apb_dmem_rdata)
    );

    // ------------------------------------------------------------------------
    // Full-Duplex UART Unit with Loopback
    // ------------------------------------------------------------------------
    wire [7:0]  str_uart_tx_data;
    wire        str_uart_tx_start;
    wire        uart_tx_busy;
    wire        uart_tx_done;

    wire [7:0]  uart_active_tx_data  = str_uart_tx_start ? str_uart_tx_data : reg_uart_tx[7:0];
    wire        uart_active_tx_start = str_uart_tx_start || uart_tx_manual_trig;

    wire [7:0]  uart_rx_byte;
    wire        uart_rx_valid;

    riscv_uart #(
        .CLKS_PER_BIT(434) // 50 MHz / 115200 = 434 cycles
    ) u_uart (
        .clk(clk),
        .rst_n(rst_n),
        .uart_tx(uart_tx_pin),
        .uart_rx(uart_rx_pin),
        .loopback_en(loopback_en),
        .tx_data(uart_active_tx_data),
        .tx_start(uart_active_tx_start),
        .tx_busy(uart_tx_busy),
        .tx_done(uart_tx_done),
        .rx_data(uart_rx_byte),
        .rx_valid(uart_rx_valid),
        .rx_ack(uart_rx_ack)
    );

    // ------------------------------------------------------------------------
    // Arbitrary String Mailbox & Processing Engine (256-byte buffer)
    // ------------------------------------------------------------------------
    wire apb_str_wr_sel = apb_wr_pulse && (paddr[15:8] == 8'h01);
    wire apb_str_rd_sel = (paddr[15:8] == 8'h01);

    // Sub-word byte lane multiplexer for 8-bit / 16-bit / 32-bit APB writes
    wire [7:0] apb_wdata_byte = (paddr[1:0] == 2'b00) ? pwdata[7:0]   :
                                (paddr[1:0] == 2'b01) ? pwdata[15:8]  :
                                (paddr[1:0] == 2'b10) ? pwdata[23:16] :
                                                        pwdata[31:24];

    wire [7:0]  str_mem_rdata;
    wire        str_engine_busy;
    wire        str_engine_done;
    wire [31:0] str_checksum;

    riscv_string_engine u_string_engine (
        .clk(clk),
        .rst_n(rst_n),
        .start_cmd(reg_str_ctrl[0]),
        .cmd_mode(reg_str_ctrl[3:1]),
        .str_len(reg_str_ctrl[15:8]),
        .engine_busy(str_engine_busy),
        .engine_done(str_engine_done),
        .str_checksum(str_checksum),
        .ps_mem_en(psel && (apb_str_wr_sel || apb_str_rd_sel)),
        .ps_mem_we(apb_str_wr_sel),
        .ps_mem_addr(paddr[7:0]),
        .ps_mem_wdata(apb_wdata_byte),
        .ps_mem_rdata(str_mem_rdata),
        .uart_tx_data(str_uart_tx_data),
        .uart_tx_start(str_uart_tx_start),
        .uart_tx_busy(uart_tx_busy),
        .uart_tx_done(uart_tx_done)
    );

    // ------------------------------------------------------------------------
    // APB Register Write Decoding
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_control         <= 32'h0000_000F; // Default: rst_n=1, en=1, loopback=1, led_direct=1
            reg_alu_op_a        <= 32'd0;
            reg_alu_op_b        <= 32'd0;
            reg_alu_ctrl        <= 4'd0;
            reg_uart_tx         <= 32'd0;
            uart_tx_manual_trig <= 1'b0;
            reg_str_ctrl        <= 32'd0;
            reg_led_ctrl        <= 4'd0;
            uart_rx_ack         <= 1'b0;
        end else begin
            uart_tx_manual_trig <= 1'b0;
            uart_rx_ack         <= 1'b0;
            if (reg_str_ctrl[0]) reg_str_ctrl[0] <= 1'b0; // Auto-clear start pulse

            if (apb_wr_pulse) begin
                case (paddr[7:0])
                    8'h00: reg_control  <= pwdata;
                    8'h1C: reg_alu_op_a <= pwdata;
                    8'h20: reg_alu_op_b <= pwdata;
                    8'h24: reg_alu_ctrl <= pwdata[3:0];
                    8'h28: begin
                        reg_uart_tx         <= pwdata;
                        uart_tx_manual_trig <= 1'b1;
                    end
                    8'h2C: begin
                        uart_rx_ack <= 1'b1; // Acknowledge RX byte
                    end
                    8'h30: reg_str_ctrl <= pwdata;
                    8'h38: reg_led_ctrl <= pwdata[3:0];
                    default: ;
                endcase
            end
        end
    end

    // ------------------------------------------------------------------------
    // APB Register Read Multiplexing
    // ------------------------------------------------------------------------
    always @(*) begin
        if (paddr[15:12] == 4'h1) begin
            prdata = apb_imem_rdata;
        end else if (paddr[15:12] == 4'h2) begin
            prdata = apb_dmem_rdata;
        end else if (paddr[15:8] == 8'h01) begin
            // Replicate byte across all 4 lanes for sub-word byte reads
            prdata = {4{str_mem_rdata}};
        end else begin
            case (paddr[7:0])
                8'h00: prdata = reg_control;
                8'h04: prdata = {26'd0, sw0, str_engine_done, str_engine_busy, uart_rx_valid, uart_tx_busy, dbg_halted};
                8'h08: prdata = dbg_pc;
                8'h0C: prdata = dbg_inst;
                8'h10: prdata = dbg_alu_result;
                8'h14: prdata = dbg_cycle_count;
                8'h18: prdata = dbg_inst_count;
                8'h1C: prdata = reg_alu_op_a;
                8'h20: prdata = reg_alu_op_b;
                8'h24: prdata = direct_alu_result;
                8'h28: prdata = reg_uart_tx;
                8'h2C: prdata = {23'd0, uart_rx_valid, uart_rx_byte};
                8'h30: prdata = reg_str_ctrl;
                8'h34: prdata = str_checksum;
                8'h38: prdata = {28'd0, reg_led_ctrl};
                8'h3C: prdata = {28'd0, btn};
                default: prdata = 32'hDEAD_BEEF;
            endcase
        end
    end

    // ------------------------------------------------------------------------
    // Board LED Indicators (Direct LED control register or Status LEDs)
    // ------------------------------------------------------------------------
    assign led = (reg_control[3] || (reg_led_ctrl != 4'd0)) ? reg_led_ctrl :
                 { sw0, uart_tx_busy || str_engine_busy, dbg_halted, core_enable };

endmodule

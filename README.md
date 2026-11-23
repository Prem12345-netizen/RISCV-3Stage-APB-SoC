# 3-Stage RISC-V Processor with Pure AMBA APB Architecture (PuTTY Edition)

This directory contains a complete, self-contained implementation of the **3-Stage RISC-V (RV32I) Processor** using **Pure AMBA APB (APB3 / APB4)** — completely eliminating AXI-Lite, configured for direct standalone execution with **PuTTY**.

---

## 📁 Directory Structure

```text
riscv_3stage_apb/
├── src/                               # Pure APB Verilog Sources
│   ├── riscv_apb_top.v                # Top-level pure APB slave module
│   ├── riscv_core_3stage.v            # 3-Stage RV32I Processor Core (IF, ID/EX, MEM/WB)
│   ├── riscv_alu.v                    # Hardware ALU (ADD, SUB, AND, OR, XOR, SLT, etc.)
│   ├── riscv_regfile.v                # 32x32-bit General Purpose Register File
│   ├── riscv_instruction_mem.v        # 4 KB Dual-Port Instruction RAM
│   ├── riscv_data_mem.v               # 4 KB Dual-Port Data RAM with Byte Enables
│   ├── riscv_uart.v                   # Full-Duplex UART with Hardware Loopback
│   ├── riscv_string_engine.v          # Arbitrary String & Mailbox Processing Engine
│   └── riscv_defines.vh               # RISC-V Opcodes and Control Definitions
│
├── tb/                                # Simulation Testbench
│   └── tb_simple_test_apb.v           # Pure APB simulation testbench (29/29 checks pass)
│
├── constrs/                           # Pin Constraints
│   └── pynq_z2.xdc                    # Push Buttons (BTN0..BTN3) & LEDs (LD0..LD3)
│
├── firmware/                          # Standalone C Firmware
│   ├── main.c                         # Interactive console & button control
│   └── riscv_apb_firmware.elf         # Pre-compiled executable binary
│
├── scripts/                           # Automation Scripts
│   ├── build_apb_project.tcl          # Generates complete Vivado project
│   ├── build_apb_bitstream.tcl        # Synthesizes and creates bitstream
│   └── ps7_init.tcl                   # Hardware clock & peripheral initialization
│
├── vivado_build/                      # Vivado Project Files
│   └── riscv_3stage_apb_proj.xpr      # Main Vivado GUI project file
│
├── riscv_3stage_apb_pynq.bit          # Compiled FPGA Hardware Bitstream
├── compile_firmware.bat               # 1-Click C firmware compiler
├── run_apb_simulation.bat             # 1-Click Simulation (xsim)
├── run_board_apb.bat                  # 1-Click Board Program & Run for PuTTY
└── program_and_run_apb.tcl            # Hardware programmer script
```

---

## ⚡ Pure APB Bus Interface (`riscv_apb_top.v`)

AMBA APB uses a streamlined, low-latency protocol with zero AXI complexity:

| APB Signal | Direction | Width | Description |
| :--- | :---: | :---: | :--- |
| `pclk` | Input | 1 | APB Bus Clock (50 MHz) |
| `presetn` | Input | 1 | APB Active-Low Reset |
| `paddr` | Input | 32 | APB Byte Address Bus |
| `psel` | Input | 1 | APB Slave Select |
| `penable` | Input | 1 | APB Access Phase Strobe |
| `pwrite` | Input | 1 | Transfer Direction (1 = Write, 0 = Read) |
| `pwdata` | Input | 32 | APB 32-bit Write Data |
| `pstrb` | Input | 4 | APB Byte Mask Strobes |
| `pready` | Output | 1 | Slave Ready (Zero-wait-state) |
| `prdata` | Output | 32 | APB 32-bit Read Data |
| `pslverr` | Output | 1 | Slave Error (Tied to 0) |

---

## 🗺️ APB Register Memory Map (Base Address: `0x43C00000`)

| Offset | Name | Type | Description |
| :---: | :--- | :---: | :--- |
| `0x00` | `REG_CONTROL` | R/W | `[0]` Core Reset, `[1]` Core Enable, `[2]` UART Loopback, `[3]` Direct LED Mode |
| `0x04` | `REG_STATUS` | R | Status flags: `[0]` Halted, `[1]` UART TX Busy, `[2]` UART RX Valid, `[3]` String Busy, `[4]` String Done |
| `0x08` | `REG_PC` | R | Debug Program Counter |
| `0x0C` | `REG_INST` | R | Debug Current Instruction |
| `0x10` | `REG_ALU_RES` | R | Debug Core ALU Result |
| `0x14` | `REG_CYCLES` | R | Total Cycle Counter |
| `0x18` | `REG_INSTRS` | R | Instructions Retired Counter |
| `0x1C` | `REG_ALU_OP_A` | R/W | Dedicated ALU Operand A |
| `0x20` | `REG_ALU_OP_B` | R/W | Dedicated ALU Operand B |
| `0x24` | `REG_ALU_CTRL_RES`| R/W | **Write**: ALU Op (0=ADD, 1=SUB) \| **Read**: Immediate 32-bit ALU Result |
| `0x28` | `REG_UART_TX` | W | Manual UART Transmit Byte |
| `0x2C` | `REG_UART_RX` | R/W | **Read**: `[7:0]` RX Data, `[8]` Valid \| **Write**: Acknowledge RX byte |
| `0x30` | `REG_STR_CTRL` | R/W | `[0]` Start, `[3:1]` Mode, `[15:8]` Length |
| `0x34` | `REG_STR_CHKSUM`| R | 32-bit Checksum from String Engine |
| `0x38` | `REG_LED_CTRL` | R/W | `[3:0]` Direct LED Output Register |
| `0x3C` | `REG_BTN_STATUS` | R | `[3:0]` Real-time Status of Physical Board Buttons (`BTN0..BTN3`) |
| `0x0100..0x01FF` | `MAILBOX_RAM` | R/W | 256-byte String Buffer |

---

## 🖥️ How to Run with PuTTY (Step-by-Step)

### Step 1: Program the Board
Double-click **[`run_board_apb.bat`](run_board_apb.bat)**.
It will connect to the board via USB, program the FPGA with the Pure APB bitstream, and start the processor in under 3 seconds.

### Step 2: Open PuTTY
1. Open **PuTTY**.
2. Select **Serial** under Connection type.
3. Configure:
   - **Serial line**: `COM8`
   - **Speed**: `115200`
4. Click **Open**.

### Step 3: Trigger Operations
PuTTY will show:
```text
ADSPL Special Assignment Ready (Pure APB Architecture).
Controls: Button 0 = Addition | Button 2 = Subtraction | Button 3 = UART | Button 4 = LED Counter
```

- **Press `BTN0` on board** (or type `0` in PuTTY):
  ```text
  1000 + 2000 = 3000
  4500 + 1500 = 6000
  ```
- **Press `BTN2` on board** (or type `2` in PuTTY):
  ```text
  5000 - 2000 = 3000
  10000 - 3500 = 6500
  ```
- **Press `BTN3` on board** (or type `3` in PuTTY):
  ```text
  This is ADSDPL Special Assignment !!
  ```
- **Press `BTN1` on board** (or type `4` in PuTTY):
  Physical board LEDs `LD0..LD3` cycle `0000` to `1111` in binary and PuTTY displays:
  ```text
  Counter: 0
  Counter: 1
  ...
  Counter: 15
  ```

---

## FPGA Hardware Programming (`xc7z020` / PYNQ-Z2)

![Vivado Hardware Manager Programmed](images/vivado_fpga_programmed.png)

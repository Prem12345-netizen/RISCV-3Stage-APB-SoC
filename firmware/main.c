/******************************************************************************
* File: main.c
* Description: Minimal, Clean ADSPL Special Assignment Console (Pure APB Architecture)
* 
* Memory Map (Mapped via APB Bridge @ 0x43C00000):
*   0x00: REG_CONTROL
*   0x04: REG_STATUS
*   0x1C: REG_ALU_OP_A
*   0x20: REG_ALU_OP_B
*   0x24: REG_ALU_CTRL_RES (0=ADD, 1=SUB)
*   0x30: REG_STR_CTRL
*   0x38: REG_LED_CTRL
*   0x3C: REG_BTN_STATUS
*   0x100: STRING_BUFFER_BASE
* 
* Operations:
*   Button 0 / '0': 1000 + 2000 = 3000
*   Button 2 / '2': 5000 - 2000 = 3000
*   Button 3 / '3': This is ADSDPL Special Assignment !!
*   Button 4 / '4' / '1': Counter lights on board LEDs (0 to 15)
******************************************************************************/

#include <stdio.h>
#include <string.h>
#include "xil_io.h"
#include "xil_printf.h"
#include "xparameters.h"

// Base address of the APB RISC-V Subsystem
#define APB_RISCV_BASE         0x43C00000

#define REG_CONTROL            (APB_RISCV_BASE + 0x00)
#define REG_STATUS             (APB_RISCV_BASE + 0x04)
#define REG_ALU_OP_A           (APB_RISCV_BASE + 0x1C)
#define REG_ALU_OP_B           (APB_RISCV_BASE + 0x20)
#define REG_ALU_CTRL_RES       (APB_RISCV_BASE + 0x24)
#define REG_STR_CTRL           (APB_RISCV_BASE + 0x30)
#define REG_LED_CTRL           (APB_RISCV_BASE + 0x38)
#define REG_BTN_STATUS         (APB_RISCV_BASE + 0x3C)
#define STRING_BUFFER_BASE     (APB_RISCV_BASE + 0x0100)

#define APB_WRITE_REG(offset, val)  Xil_Out32((offset), (u32)(val))
#define APB_READ_REG(offset)        Xil_In32((offset))

void delay_ms(int ms) {
    for (volatile int i = 0; i < ms * 40000; i++);
}

// ----------------------------------------------------------------------------
// Button 0: Normal Addition via APB
// ----------------------------------------------------------------------------
void perform_addition(void) {
    // 1000 + 2000
    APB_WRITE_REG(REG_ALU_OP_A, 1000);
    APB_WRITE_REG(REG_ALU_OP_B, 2000);
    APB_WRITE_REG(REG_ALU_CTRL_RES, 0); // 0 = ADD
    int res1 = (int)APB_READ_REG(REG_ALU_CTRL_RES);
    xil_printf("1000 + 2000 = %d\r\n", res1);

    // 4500 + 1500
    APB_WRITE_REG(REG_ALU_OP_A, 4500);
    APB_WRITE_REG(REG_ALU_OP_B, 1500);
    APB_WRITE_REG(REG_ALU_CTRL_RES, 0);
    int res2 = (int)APB_READ_REG(REG_ALU_CTRL_RES);
    xil_printf("4500 + 1500 = %d\r\n", res2);
}

// ----------------------------------------------------------------------------
// Button 2: Normal Subtraction via APB
// ----------------------------------------------------------------------------
void perform_subtraction(void) {
    // 5000 - 2000
    APB_WRITE_REG(REG_ALU_OP_A, 5000);
    APB_WRITE_REG(REG_ALU_OP_B, 2000);
    APB_WRITE_REG(REG_ALU_CTRL_RES, 1); // 1 = SUB
    int res1 = (int)APB_READ_REG(REG_ALU_CTRL_RES);
    xil_printf("5000 - 2000 = %d\r\n", res1);

    // 10000 - 3500
    APB_WRITE_REG(REG_ALU_OP_A, 10000);
    APB_WRITE_REG(REG_ALU_OP_B, 3500);
    APB_WRITE_REG(REG_ALU_CTRL_RES, 1);
    int res2 = (int)APB_READ_REG(REG_ALU_CTRL_RES);
    xil_printf("10000 - 3500 = %d\r\n", res2);
}

// ----------------------------------------------------------------------------
// Button 3: UART string transmission via APB Mailbox
// ----------------------------------------------------------------------------
void perform_uart(void) {
    const char *msg = "This is ADSDPL Special Assignment !!";
    int len = strlen(msg);

    // Send through APB Mailbox RAM
    for (int i = 0; i < len; i++) {
        Xil_Out8(STRING_BUFFER_BASE + i, (u8)msg[i]);
    }
    APB_WRITE_REG(REG_STR_CTRL, 1 | (0 << 1) | ((len & 0xFF) << 8));

    // Print directly to console
    xil_printf("%s\r\n", msg);
}

// ----------------------------------------------------------------------------
// Button 4 / 1: Counter lights on board LEDs (0 to 15) via APB
// ----------------------------------------------------------------------------
void perform_led_counter(void) {
    APB_WRITE_REG(REG_CONTROL, 0x0F); // Ensure direct LED control active

    for (int count = 0; count <= 15; count++) {
        // Physical board LED control via APB register 0x38
        APB_WRITE_REG(REG_LED_CTRL, count & 0x0F);

        xil_printf("Counter: %d\r\n", count);
        delay_ms(250); // 250ms visible blink per step
    }
    // Turn off LEDs at end
    APB_WRITE_REG(REG_LED_CTRL, 0);
}

// ----------------------------------------------------------------------------
// Main Loop
// ----------------------------------------------------------------------------
int main(void) {
    xil_printf("\r\nADSPL Special Assignment Ready (Pure APB Architecture).\r\n");
    xil_printf("Controls: Button 0 = Addition | Button 2 = Subtraction | Button 3 = UART | Button 4 = LED Counter\r\n\r\n");

    u32 last_btn_state = 0;

    while (1) {
        // 1. Read Physical Buttons from APB Hardware register (0x3C)
        u32 btn_state = APB_READ_REG(REG_BTN_STATUS) & 0x0F;
        u32 btn_pressed = btn_state & (~last_btn_state); // detect rising edge
        last_btn_state = btn_state;

        // Physical Button 0 pressed
        if (btn_pressed & 0x01) {
            perform_addition();
        }
        // Physical Button 1 pressed (treated as counter / button 4)
        if (btn_pressed & 0x02) {
            perform_led_counter();
        }
        // Physical Button 2 pressed
        if (btn_pressed & 0x04) {
            perform_subtraction();
        }
        // Physical Button 3 pressed
        if (btn_pressed & 0x08) {
            perform_uart();
        }

        // 2. Read Keyboard keys from Terminal
        char c = 0;
        #ifdef XPAR_PS7_UART_0_BASEADDR
        u32 ch_status = Xil_In32(XPAR_PS7_UART_0_BASEADDR + 0x2C);
        if ((ch_status & 0x02) == 0) { // Character waiting
            c = (char)Xil_In32(XPAR_PS7_UART_0_BASEADDR + 0x30);
        }
        #endif

        if (c == '0') {
            perform_addition();
        } else if (c == '2') {
            perform_subtraction();
        } else if (c == '3') {
            perform_uart();
        } else if (c == '4' || c == '1') {
            perform_led_counter();
        }

        delay_ms(10);
    }

    return 0;
}

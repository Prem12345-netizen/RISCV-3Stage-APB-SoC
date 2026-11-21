@echo off
title Launch PYNQ-Z2 APB Processor
echo ===================================================================
echo   Starting APB RISC-V Processor and Initializing Clocks...
echo ===================================================================

set XSDB="D:\vivado\2025.2\Vivado\bin\xsdb.bat"
if not exist %XSDB% set XSDB="D:\vivado\2025.2\Vitis\bin\xsdb.bat"

%XSDB% -eval "connect; targets -set -nocase -filter {name =~ \"*cortex-a9*#0\"}; rst -processor; after 200; source C:/Users/Prem/.gemini/antigravity/scratch/riscv_3stage_apb/scripts/ps7_init.tcl; ps7_init; ps7_post_config; after 200; dow C:/Users/Prem/riscv_apb_firmware.elf; after 200; con; puts \"=== PROCESSOR RUNNING! ===\"; exit"

if errorlevel 1 (
    echo.
    echo [ERROR] Could not communicate with PYNQ board.
    echo Make sure the USB cable is plugged in and the board power switch is ON.
    pause
    exit /b 1
)

echo.
echo ===================================================================
echo   SUCCESS! The board clock is ON and firmware is running.
echo   Check your PuTTY window on COM8 (115200 baud).
echo.
echo   CONTROLS:
echo     BTN0 : Addition (1000 + 2000 = 3000, 4500 + 1500 = 6000)
echo     BTN2 : Subtraction (5000 - 2000 = 3000, 10000 - 3500 = 6500)
echo     BTN3 : UART String (This is ADSDPL Special Assignment !!)
echo     BTN1 : LED Binary Counter (0 to 15 on board LEDs)
echo ===================================================================
echo.
pause

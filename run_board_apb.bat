@echo off
title Pure APB RISC-V - PYNQ-Z2 PuTTY Runner
echo ===================================================================
echo   Pure APB RISC-V: Programming PYNQ-Z2 Board for PuTTY
echo ===================================================================
cd /d "%~dp0"

echo [1/2] Connecting to board and flashing Pure APB hardware + firmware...
"D:\vivado\2025.2\Vitis\bin\xsdb.bat" "program_and_run_apb.tcl"
if errorlevel 1 goto error

echo.
echo ===================================================================
echo   SUCCESS! Board is programmed and actively running.
echo ===================================================================
echo.
echo   STEP 2: Open PuTTY with these settings:
echo   ---------------------------------------------------------------
echo     Connection Type : Serial
echo     Serial line     : COM8
echo     Speed (baud)    : 115200
echo   ---------------------------------------------------------------
echo.
echo   BOARD CONTROLS (Press Physical Buttons on PYNQ):
echo     * BTN0 = Addition    (1000 + 2000 = 3000, 4500 + 1500 = 6000)
echo     * BTN2 = Subtraction (5000 - 2000 = 3000, 10000 - 3500 = 6500)
echo     * BTN3 = UART String ("This is ADSDPL Special Assignment !!")
echo     * BTN1 = LED Counter (0 to 15 cycling on physical board LEDs)
echo.
echo   (You can also type '0', '2', '3', '4' on your keyboard in PuTTY!)
echo ===================================================================
pause
exit /b 0

:error
echo.
echo [ERROR] Board communication failed. 
echo Ensure your PYNQ board is connected via USB and turned on.
pause
exit /b 1

@echo off
echo ==================================================================
echo   RUNNING PURE APB RISC-V SIMULATION (ADD, SUB, UART, LEDS)
echo ==================================================================
cd /d "%~dp0"

echo [1/3] Compiling Verilog APB sources...
"D:\vivado\2025.2\Vivado\bin\xvlog.bat" -i "src" "src/riscv_alu.v" "src/riscv_uart.v" "src/riscv_string_engine.v" "src/riscv_regfile.v" "src/riscv_instruction_mem.v" "src/riscv_data_mem.v" "src/riscv_core_3stage.v" "src/riscv_apb_top.v" "tb/tb_simple_test_apb.v"
if errorlevel 1 goto error

echo [2/3] Elaborating simulation snapshot...
"D:\vivado\2025.2\Vivado\bin\xelab.bat" -top tb_simple_test_apb -snapshot sim_apb -debug typical
if errorlevel 1 goto error

echo [3/3] Running APB Simulation...
"D:\vivado\2025.2\Vivado\bin\xsim.bat" sim_apb -R
if errorlevel 1 goto error

echo.
echo ==================================================================
echo   SIMULATION FINISHED SUCCESSFULLY!
echo ==================================================================
pause
exit /b 0

:error
echo.
echo [ERROR] Simulation failed! Check errors above.
pause
exit /b 1

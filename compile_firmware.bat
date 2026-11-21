@echo off
set GCC="D:\vivado\2025.2\gnu\aarch32\nt\gcc-arm-none-eabi\bin\arm-none-eabi-gcc.exe"
set PLAT="C:/Users/Prem/vitis_ws_riscv/platform_riscv/export/platform_riscv/sw/standalone_ps7_cortexa9_0"
set LDSCRIPT="C:/Users/Prem/vitis_ws_riscv/riscv_firmware/src/lscript.ld"

%GCC% -DSDT -mcpu=cortex-a9 -mfpu=vfpv3 -mfloat-abi=hard -O2 "firmware/main.c" -specs="%PLAT%/Xilinx.spec" -I"%PLAT%/include" "-Wl,-T" "%LDSCRIPT%" "-L%PLAT%/lib" "-Wl,--start-group,-lxilstandalone,-lxiltimer,-lxil,-lgcc,-lc,--end-group" -o "firmware/riscv_apb_firmware.elf"

if errorlevel 1 (
    echo [ERROR] Compilation failed.
    exit /b 1
) else (
    echo [SUCCESS] Firmware compiled successfully to firmware/riscv_apb_firmware.elf
)

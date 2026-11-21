connect
puts "=== (XSDB) Connected to Hardware Server ==="
targets

# 1. Program FPGA Bitstream
targets -set -nocase -filter {name =~ "xc7z020*"}
puts "=== (XSDB) 1. Programming FPGA with Pure APB Bitstream ==="
device program "C:/Users/Prem/riscv_3stage_apb_pynq.bit"
puts "=== (XSDB) FPGA Programmed Successfully! ==="

# 2. Reset Processor
targets -set -nocase -filter {name =~ "*cortex-a9*#0"}
rst -processor
after 200

# 3. Initialize PS7 Clocks, MIO, and Peripherals
puts "=== (XSDB) 2. Initializing Hardware Clocks & MIO ==="
source "c:/Users/Prem/.gemini/antigravity/scratch/riscv_3stage_apb/scripts/ps7_init.tcl"
ps7_init
ps7_post_config
after 200

# 4. Download Standalone Firmware ELF
puts "=== (XSDB) 3. Loading RISC-V Firmware into Memory ==="
dow "C:/Users/Prem/riscv_apb_firmware.elf"
after 200

# 5. Start Execution
puts "=== (XSDB) 4. Launching CPU Execution ==="
con
puts "=== (XSDB) APB RISC-V Processor is RUNNING! ==="
exit

connect
puts "Connected to HW Server."

# Target Cortex-A9 #0
targets -set -nocase -filter {name =~ "*cortex-a9*#0"}
puts "Selected Cortex-A9 #0."

# Reset processor & Halt
rst -processor
after 200
catch {stop}
after 200

# Run PS7 init to enable 50MHz clock and UART
puts "Running ps7_init and ps7_post_config..."
source "c:/Users/Prem/.gemini/antigravity/scratch/riscv_3stage_apb/scripts/ps7_init.tcl"
ps7_init
ps7_post_config
after 200

# Download Firmware ELF
puts "Downloading ELF: C:/Users/Prem/riscv_apb_firmware.elf ..."
dow "C:/Users/Prem/riscv_apb_firmware.elf"
after 200

# Run
puts "Starting CPU..."
con
puts "=== FIRMWARE RUNNING ON BOARD! ==="
exit

# ==============================================================================
# Script: run_board.tcl
# Description: Launch APB RISC-V Firmware & Initialize Clocks on PYNQ-Z2
# Usage in Vivado Tcl Console: source run_board.tcl
# ==============================================================================

puts "======================================================================"
puts "  Initializing PYNQ-Z2 Clocks and Launching APB RISC-V Processor..."
puts "======================================================================"

set xsdb_path "D:/vivado/2025.2/Vivado/bin/xsdb.bat"
if {![file exists $xsdb_path]} {
    set xsdb_path "D:/vivado/2025.2/Vitis/bin/xsdb.bat"
}

set xsdb_script "C:/Users/Prem/launch_firmware_core.tcl"

# Write the XSDB runner script
set fp [open $xsdb_script w]
puts $fp "connect"
puts $fp "targets -set -nocase -filter {name =~ \"*cortex-a9*#0\"}"
puts $fp "rst -processor"
puts $fp "after 200"
puts $fp "source \"C:/Users/Prem/.gemini/antigravity/scratch/riscv_3stage_apb/scripts/ps7_init.tcl\""
puts $fp "ps7_init"
puts $fp "ps7_post_config"
puts $fp "after 200"
puts $fp "dow \"C:/Users/Prem/riscv_apb_firmware.elf\""
puts $fp "after 200"
puts $fp "con"
puts $fp "puts \"=== CPU Execution Started Successfully! ===\""
puts $fp "exit"
close $fp

set result [exec $xsdb_path $xsdb_script]
puts $result

puts "======================================================================"
puts " SUCCESS! Check your PuTTY window on COM8 (115200 baud)."
puts " The board is live: Press BTN0, BTN1, BTN2, or BTN3!"
puts "======================================================================"

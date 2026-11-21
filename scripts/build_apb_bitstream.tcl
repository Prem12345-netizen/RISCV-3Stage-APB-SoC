open_project "./vivado_build/riscv_3stage_apb_proj.xpr"

puts "======================================================================"
puts " Step 4: Synthesizing Pure APB Design"
puts "======================================================================"
reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1

puts "======================================================================"
puts " Step 5: Implementation & Bitstream Generation"
puts "======================================================================"
reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

set bit_file [get_property DIRECTORY [get_runs impl_1]]/system_bd_wrapper.bit
if {[file exists $bit_file]} {
    file copy -force $bit_file ./riscv_3stage_apb_pynq.bit
    file copy -force $bit_file C:/Users/Prem/riscv_3stage_apb_pynq.bit
    puts "======================================================================"
    puts " SUCCESS: Bitstream generated -> ./riscv_3stage_apb_pynq.bit"
    puts " Copied to: C:/Users/Prem/riscv_3stage_apb_pynq.bit"
    puts "======================================================================"
}

write_hw_platform -fixed -force -file ./riscv_3stage_apb_system.xsa
puts "SUCCESS: Hardware XSA exported -> ./riscv_3stage_apb_system.xsa"

close_project
exit

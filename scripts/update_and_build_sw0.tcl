# Update Block Design with SW0 and generate bitstream
open_bd_design [get_files system_bd.bd]
catch { make_bd_pins_external [get_bd_pins riscv_apb_top_0/sw0] }
validate_bd_design
save_bd_design

set bd_file [get_files system_bd.bd]
make_wrapper -files $bd_file -top
update_compile_order -fileset sources_1

puts "=== Launching Synthesis, Implementation and Bitstream with SW0 Clock Enable ==="
reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

set bit_file [get_property DIRECTORY [get_runs impl_1]]/system_bd_wrapper.bit
if {[file exists $bit_file]} {
    file copy -force $bit_file ./riscv_3stage_apb_pynq.bit
    file copy -force $bit_file C:/Users/Prem/riscv_3stage_apb_pynq.bit
    puts "======================================================================"
    puts " SUCCESS: Bitstream with SW0 Clock Gate Generated -> C:/Users/Prem/riscv_3stage_apb_pynq.bit"
    puts "======================================================================"
}

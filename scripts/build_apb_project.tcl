set proj_name "riscv_3stage_apb_proj"
set proj_dir  "./vivado_build"
set part_num  "xc7z020clg400-1"

puts "======================================================================"
puts " Step 1: Creating Clean Vivado Project for PYNQ Pure APB ($part_num)"
puts "======================================================================"
create_project -force $proj_name $proj_dir -part $part_num

# Add Design Sources
add_files -fileset sources_1 [glob ./src/*.v]
add_files -fileset sources_1 ./src/riscv_defines.vh
set_property file_type {Verilog Header} [get_files ./src/riscv_defines.vh]
set_property is_global_include true [get_files ./src/riscv_defines.vh]

# Add Constraints
add_files -fileset constrs_1 ./constrs/pynq_z2.xdc

# Add Simulation Sources
add_files -fileset sim_1 ./tb/tb_simple_test_apb.v
set_property top tb_simple_test_apb [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]
set_property include_dirs [list ./src] [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "======================================================================"
puts " Step 2: Creating Block Design with Zynq PS + AXI-to-APB Bridge + RISC-V"
puts "======================================================================"
create_bd_design system_bd

# Processing System 7
set ps7 [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:* ps7_0]
set_property -dict [list \
  CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {50} \
  CONFIG.PCW_USE_M_AXI_GP0 {1} \
  CONFIG.PCW_EN_CLK0_PORT {1} \
  CONFIG.PCW_EN_RST0_PORT {1} \
  CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {50} \
  CONFIG.PCW_UART0_PERIPHERAL_ENABLE {1} \
  CONFIG.PCW_UART0_UART0_IO {MIO 14 .. 15} \
  CONFIG.PCW_UIPARAM_DDR_ENABLE {1} \
  CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41J256M16 RE-125} \
  CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {32 Bit} \
] $ps7

# Reset Generator
set rst_gen [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:* proc_sys_reset_0]

# AXI Interconnect
set axi_ic [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:* axi_ic]
set_property -dict [list CONFIG.NUM_MI {1} CONFIG.NUM_SI {1}] $axi_ic

# AXI-to-APB Bridge (Standard APB4, 1 APB Slave)
set apb_bridge [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_apb_bridge:* axi_apb_bridge_0]
set_property -dict [list CONFIG.C_M_APB_PROTOCOL {apb4} CONFIG.C_APB_NUM_SLAVES {1}] $apb_bridge

# RISC-V APB Top (Module Reference)
set riscv_top [create_bd_cell -type module -reference riscv_apb_top riscv_apb_top_0]

# Clock Connections
connect_bd_net [get_bd_pins ps7_0/FCLK_CLK0] [get_bd_pins ps7_0/M_AXI_GP0_ACLK]
connect_bd_net [get_bd_pins ps7_0/FCLK_CLK0] [get_bd_pins proc_sys_reset_0/slowest_sync_clk]
connect_bd_net [get_bd_pins ps7_0/FCLK_CLK0] [get_bd_pins axi_ic/ACLK]
connect_bd_net [get_bd_pins ps7_0/FCLK_CLK0] [get_bd_pins axi_ic/S00_ACLK]
connect_bd_net [get_bd_pins ps7_0/FCLK_CLK0] [get_bd_pins axi_ic/M00_ACLK]
connect_bd_net [get_bd_pins ps7_0/FCLK_CLK0] [get_bd_pins axi_apb_bridge_0/s_axi_aclk]
connect_bd_net [get_bd_pins ps7_0/FCLK_CLK0] [get_bd_pins riscv_apb_top_0/pclk]

# Reset Connections
connect_bd_net [get_bd_pins ps7_0/FCLK_RESET0_N] [get_bd_pins proc_sys_reset_0/ext_reset_in]
connect_bd_net [get_bd_pins proc_sys_reset_0/interconnect_aresetn] [get_bd_pins axi_ic/ARESETN]
connect_bd_net [get_bd_pins proc_sys_reset_0/peripheral_aresetn] [get_bd_pins axi_ic/S00_ARESETN]
connect_bd_net [get_bd_pins proc_sys_reset_0/peripheral_aresetn] [get_bd_pins axi_ic/M00_ARESETN]
connect_bd_net [get_bd_pins proc_sys_reset_0/peripheral_aresetn] [get_bd_pins axi_apb_bridge_0/s_axi_aresetn]
connect_bd_net [get_bd_pins proc_sys_reset_0/peripheral_aresetn] [get_bd_pins riscv_apb_top_0/presetn]

# AXI Interface: PS7 M_AXI_GP0 -> AXI Interconnect -> AXI-to-APB Bridge
connect_bd_intf_net [get_bd_intf_pins ps7_0/M_AXI_GP0] [get_bd_intf_pins axi_ic/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M00_AXI] [get_bd_intf_pins axi_apb_bridge_0/AXI4_LITE]

# APB Bus Interface Connection: AXI-to-APB Bridge -> Pure APB Slave riscv_apb_top
connect_bd_intf_net [get_bd_intf_pins axi_apb_bridge_0/APB_M] [get_bd_intf_pins riscv_apb_top_0/apb_s]

# Constant tie-off for unused uart_rx_pin (tie to 1'b1)
set const_one [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:* xlconstant_0]
set_property -dict [list CONFIG.CONST_VAL {1}] $const_one
connect_bd_net [get_bd_pins xlconstant_0/dout] [get_bd_pins riscv_apb_top_0/uart_rx_pin]

# External Board Pins
make_bd_pins_external [get_bd_pins riscv_apb_top_0/sw0]
make_bd_pins_external [get_bd_pins riscv_apb_top_0/btn]
make_bd_pins_external [get_bd_pins riscv_apb_top_0/led]

# Address Mapping
assign_bd_address
set seg [get_bd_addr_segs -of_objects [get_bd_addr_spaces ps7_0/Data]]
puts "Assigned APB Address Segment: $seg"
catch {
    set_property range 64K $seg
    set_property offset 0x43C00000 $seg
}

validate_bd_design
save_bd_design

puts "======================================================================"
puts " Step 3: Generating HDL Wrapper"
puts "======================================================================"
set bd_file [get_files system_bd.bd]
make_wrapper -files $bd_file -top
add_files -norecurse $proj_dir/${proj_name}.gen/sources_1/bd/system_bd/hdl/system_bd_wrapper.v
set_property top system_bd_wrapper [current_fileset]
update_compile_order -fileset sources_1

puts "======================================================================"
puts " SUCCESS: Vivado Project with Pure APB RISC-V created successfully!"
puts " Project: $proj_dir/$proj_name.xpr"
puts "======================================================================"
close_project
exit

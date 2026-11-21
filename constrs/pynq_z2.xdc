## ==============================================================================
## File: pynq_z2.xdc
## Description: Physical Constraints for 3-Stage RISC-V SoC on PYNQ (xc7z020clg400-1)
## ==============================================================================

## User LEDs (LD0, LD1, LD2, LD3)
set_property -dict { PACKAGE_PIN R14   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *led*[0]}];
set_property -dict { PACKAGE_PIN P14   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *led*[1]}];
set_property -dict { PACKAGE_PIN N16   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *led*[2]}];
set_property -dict { PACKAGE_PIN M14   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *led*[3]}];

## Slide Switch SW0 (Physical Clock Enable)
set_property -dict { PACKAGE_PIN M20   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *sw0*}];

## Push Buttons (BTN0, BTN1, BTN2, BTN3)
set_property -dict { PACKAGE_PIN D19   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *btn*[0]}];
set_property -dict { PACKAGE_PIN D20   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *btn*[1]}];
set_property -dict { PACKAGE_PIN L20   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *btn*[2]}];
set_property -dict { PACKAGE_PIN L19   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *btn*[3]}];

## UART (Arduino Shield Headers: D0 = RX, D1 = TX)
set_property -dict { PACKAGE_PIN T14   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *uart_rx*}];
set_property -dict { PACKAGE_PIN U12   IOSTANDARD LVCMOS33 } [get_ports -filter {NAME =~ *uart_tx*}];

current_design $::env(DESIGN_NAME)
set_units -time ns -capacitance pF
create_clock -name apb_clock -period $::env(CLOCK_PERIOD) [get_ports PCLK]
set inputs [get_ports {PRESETn PSEL PENABLE PWRITE PADDR[*] PWDATA[*] PSTRB[*] PPROT[*]}]
set_input_delay -clock apb_clock -min 0 $inputs
set_input_delay -clock apb_clock -max 4 $inputs
set_output_delay -clock apb_clock -min -0.5 [all_outputs]
set_output_delay -clock apb_clock -max 4 [all_outputs]
set_input_transition 0.2 $inputs
set_clock_transition 0.15 [get_clocks apb_clock]
set_clock_uncertainty 0.2 [get_clocks apb_clock]
set_load 0.02 [all_outputs]
if {![info exists ::env(OPENLANE_SDC_IDEAL_CLOCKS)] || !$::env(OPENLANE_SDC_IDEAL_CLOCKS)} {
    set_propagated_clock [all_clocks]
}

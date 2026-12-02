current_design $::env(DESIGN_NAME)
set_units -time ns -capacitance pF
create_clock -name apb_clock -period $::env(CLOCK_PERIOD) [get_ports CLK_PAD]
set inputs [get_ports {RESET_N_PAD REQ_PAD[*] DATA_PAD[*]}]
set outputs [get_ports {RESP_PAD[*] DATA_PAD[*]}]
set_input_delay -clock apb_clock -min 0 $inputs
set_input_delay -clock apb_clock -max 4 $inputs
set_output_delay -clock apb_clock -min -0.5 $outputs
set_output_delay -clock apb_clock -max 4 $outputs
set_input_transition 0.5 $inputs
set_clock_transition 0.25 [get_clocks apb_clock]
set_clock_uncertainty 0.2 [get_clocks apb_clock]
set_load 1.0 $outputs
set_max_fanout 8 [current_design]
if {![info exists ::env(OPENLANE_SDC_IDEAL_CLOCKS)] || !$::env(OPENLANE_SDC_IDEAL_CLOCKS)} {
    set_propagated_clock [all_clocks]
}

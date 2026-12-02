# Diagnostic STA view for registered-state read paths at slow PVT.
read_liberty /pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_slow_1p08V_125C.lib
read_db $::env(G5_READ_ODB)
read_sdc $::env(G5_READ_SDC)
read_spef $::env(G5_READ_SPEF)
foreach {signal value} {PRESETn 1 PSEL 1 PENABLE 1 PWRITE 0} {
    set_case_analysis $value [get_ports $signal]
}
foreach addr {0 4 8 12} {
    for {set bit 0} {$bit < 32} {incr bit} {
        set_case_analysis [expr {($addr >> $bit) & 1}] [get_ports [format {PADDR[%d]} $bit]]
    }
    puts [format {APB read offset 0x%02X} $addr]
    report_checks -from [all_registers -output_pins] -to [get_ports {PRDATA[*]}] \
        -path_delay max -group_path_count 1 -format full_clock_expanded -digits 4
}

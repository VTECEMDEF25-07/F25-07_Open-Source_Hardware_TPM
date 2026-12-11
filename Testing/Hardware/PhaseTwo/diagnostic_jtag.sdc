# JTAG constraints for the Phase Two test image on a DE25-Standard RevD
# with its onboard USB-Blaster III and a single FPGA in the chain.
# Test-Board.ps1 checks that the adapter is configured for 15 MHz.
set tck [get_ports -nowarn altera_reserved_tck]
if {[get_collection_size $tck] == 1} {
    set tck_period 66.666
    create_clock -name altera_reserved_tck -period $tck_period $tck
    # The source/probe uses the vendor's multi-bit handshake CDC in both
    # directions (enable_metastability=YES). TCK has independent phase.
    set_clock_groups -asynchronous -group [get_clocks altera_reserved_tck]

    # USB-Blaster III guide 864466, Table 10 (target perspective, 30 MHz):
    # TDI/TMS setup 16.47/16.79 ns, hold 16.49 ns, target TCO at most 5.95 ns.
    # The adapter drives TDI and TMS on falling TCK. Convert the target's
    # rising-edge setup and hold windows to that launch edge and reserve
    # 1 ns for board skew. The divider changes the period, keeping this
    # launch convention. The falling-edge model covers the hard TDI-to-TDO
    # route and the regular rising-edge input captures.
    set reference_half_period 16.667
    set board_margin 1.0
    set input_min [expr {16.49 - $reference_half_period - $board_margin}]
    set tdi_max [expr {$reference_half_period - 16.47 + $board_margin}]
    set tms_max [expr {$reference_half_period - 16.79 + $board_margin}]
    set_input_delay -clock altera_reserved_tck -clock_fall -max $tdi_max [get_ports altera_reserved_tdi]
    set_input_delay -clock altera_reserved_tck -clock_fall -min $input_min [get_ports altera_reserved_tdi]
    set_input_delay -clock altera_reserved_tck -clock_fall -max $tms_max [get_ports altera_reserved_tms]
    set_input_delay -clock altera_reserved_tck -clock_fall -min $input_min [get_ports altera_reserved_tms]

    # With the onboard divider-selected TCK and unchanged sampler phase,
    # 15 MHz permits an extra half-period over 30 MHz. Retain 1 ns margin.
    # Sources: guide 864466 Figures 16-17 and FT2232H data sheet section 4.6.
    set tdo_budget [expr {5.95 + $tck_period / 2.0 - $reference_half_period - $board_margin}]
    set_output_delay -clock altera_reserved_tck -clock_fall -max [expr {$tck_period - $tdo_budget}] [get_ports altera_reserved_tdo]
    set_output_delay -clock altera_reserved_tck -clock_fall -min 0.0 [get_ports altera_reserved_tdo]
    derive_clock_uncertainty
}

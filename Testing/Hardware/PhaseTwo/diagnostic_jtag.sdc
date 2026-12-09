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
    # Keep the more restrictive 30 MHz input windows with 1 ns board margin.
    set_input_delay -clock altera_reserved_tck -max [expr {$tck_period - 15.47}] [get_ports altera_reserved_tdi]
    set_input_delay -clock altera_reserved_tck -min 15.49 [get_ports altera_reserved_tdi]
    set_input_delay -clock altera_reserved_tck -max [expr {$tck_period - 15.79}] [get_ports altera_reserved_tms]
    set_input_delay -clock altera_reserved_tck -min 15.49 [get_ports altera_reserved_tms]

    # With the onboard divider-selected TCK and unchanged sampler phase,
    # 15 MHz permits an extra half-period over 30 MHz. Retain 1 ns margin.
    # Sources: guide 864466 Figures 16-17 and FT2232H data sheet section 4.6.
    set tdo_budget [expr {5.95 + ($tck_period - 33.334) / 2.0 - 1.0}]
    set_output_delay -clock altera_reserved_tck -clock_fall -max [expr {$tck_period - $tdo_budget}] [get_ports altera_reserved_tdo]
    set_output_delay -clock altera_reserved_tck -clock_fall -min 0.0 [get_ports altera_reserved_tdo]
    derive_clock_uncertainty
}

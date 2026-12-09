# File: run_keygen_host_regression.do
# Purpose: Run run keygen host regression support for Execution Engine.
# Original author: Makeda Solomon (earliest Git attribution)
# AI assistance: Existing implementation/verification disclosures retained below; Codex standardized this header.

# Codex-assisted combined regression: preserve every existing command route.
# Run with Questa: do {<repo>/Testing/Simulation/Execution Engine/run_keygen_host_regression.do}
onerror {quit -force -code 1}
onbreak {resume}
onerror {quit -force -code 1}
set bench_dir [file dirname [file normalize [status file]]]
set repo [file normalize [file join $bench_dir .. .. ..]]
set io_dir [file join $repo {Source Code} {IO Interface}]
set board_dir [file join $repo Project DE1]
set qsf_file [open [file join $board_dir de1_soc_top.qsf] r]
set qsf [read $qsf_file]
close $qsf_file
set rtl {}
foreach {match path} [regexp -all -inline -- {-name VERILOG_FILE "([^"]+)"} $qsf] {
    lappend rtl [file normalize [file join $board_dir $path]]
}
set build_dir [file join $repo build "keygen_host_[pid]_[clock clicks]"]
file mkdir $build_dir
cd $build_dir
vlib work
vlib vendor
set models {C:/intelFPGA_lite/24.1std/quartus/eda/sim_lib}
if {[info exists ::env(KEYGEN_ALTERA_MODELS)]} {set models $::env(KEYGEN_ALTERA_MODELS)}
vlog -work vendor [file join $models 220model.v] [file join $models altera_mf.v]
vlog -vlog01compat "+incdir+$io_dir" {*}$rtl
set sym_dir [file join $repo {Source Code} {Symmetric Module}]
set sym_bench [file join $repo Testing Simulation {Symmetric Module}]
vlog -vlog01compat {*}[glob -directory [file join $sym_dir AES] *.v] {*}[glob -directory [file join $sym_dir Controllers] *.v] [file join $sym_dir symmetric_top.v]
vlog -sv [file join $bench_dir tb_tpm2_pcr_extend_command.sv] [file join $bench_dir tb_tpm2_pcr_extend_spi.sv] [file join $sym_bench symmetric_test_ram.sv] [file join $bench_dir tb_keygen_encryptdecrypt2.sv] [file join $bench_dir tb_tpm2_pcr_command.sv] [file join $bench_dir tb_tpm2_pcr_spi.sv] [file join $bench_dir tb_tpm2_hash_command.sv] [file join $bench_dir tb_tpm2_hash_spi.sv]
foreach top {tb_tpm2_pcr_extend_command tb_tpm2_pcr_extend_spi tb_tpm2_pcr_command tb_tpm2_pcr_spi tb_tpm2_hash_command tb_tpm2_hash_spi tb_keygen_encryptdecrypt2} {
    vsim -L vendor -voptargs=+acc -onfinish stop work.$top
    run -all
    if {[examine -radix unsigned sim:/$top/passed] != 1} {
        error "$top did not pass"
    }
    quit -sim
}
vsim -L vendor -voptargs=+acc -gENABLE_AES_TEST=1 -onfinish stop work.tb_tpm2_hash_spi
run -all
if {[examine -radix unsigned sim:/tb_tpm2_hash_spi/passed] != 1} {
    error "SPI EncryptDecrypt2 did not pass"
}
quit -sim
vsim -L vendor -voptargs=+acc -gENABLE_AES_TEST=1 -gENABLE_GENERATED_AES_TEST=1 -onfinish stop work.tb_tpm2_hash_spi
run -all
if {[examine -radix unsigned sim:/tb_tpm2_hash_spi/passed] != 1} {error "Generated-slot SPI AES failed"}
quit -sim
vsim -L vendor -voptargs=+acc -gENABLE_EXTEND=0 -onfinish stop work.tb_tpm2_pcr_extend_command
run -all
if {[examine -radix unsigned sim:/tb_tpm2_pcr_extend_command/passed] != 1} { error "Disabled Extend failed" }
quit -sim
vsim -L vendor -voptargs=+acc -gEMPTY_MASK=0 -onfinish stop work.tb_tpm2_pcr_extend_command
run -all
if {[examine -radix unsigned sim:/tb_tpm2_pcr_extend_command/passed] != 1} { error "Empty-mask Extend failed" }
# Preserve the original host-command behavior as well as the new paths.
# The inherited bench uses $error/$stop, so check its counter and final
# entry explicitly instead of treating simulator exit zero as success.
quit -sim
# Preserve the newly merged GetRandom route and its shared-SHA ownership.
vlog -sv [file join $bench_dir tb_getrandom_engine.sv] [file join $bench_dir tb_tpm2_getrandom_spi.sv]
vsim -L vendor -voptargs=+acc -onfinish stop work.tb_getrandom_engine
run -all
if {[examine -radix unsigned sim:/tb_getrandom_engine/passed] != 1} {error "GetRandom owner/timeout/reset failed"}
quit -sim
foreach enabled {1 0} {
    vsim -L vendor -voptargs=+acc -gENABLE_RANDOM_TEST=$enabled -onfinish stop work.tb_tpm2_getrandom_spi
    run -all
    if {[examine -radix unsigned sim:/tb_tpm2_getrandom_spi/passed] != 1} {error "GetRandom/PCR Read regression failed"}
    quit -sim
}
vsim -L vendor -voptargs=+acc -gENABLE_EXTEND_TEST=1 -onfinish stop work.tb_tpm2_getrandom_spi
run -all
if {[examine -radix unsigned sim:/tb_tpm2_getrandom_spi/passed] != 1} {error "Combined GetRandom/PCR Extend SPI failed"}
quit -sim
vlog -sv [file join $repo Testing Simulation {IO Interface} tb_test.v]
vsim -L vendor -voptargs=+acc -onfinish stop work.tb_test
run 2 ms
if {[examine -radix unsigned sim:/tb_test/errors] != 0 ||
    [examine -radix unsigned sim:/tb_test/genEntry] != 240} {
    error "Original SPI command regression failed or did not finish"
}
echo "TPM_LEGACY_SPI_PASS entry=[examine -radix unsigned sim:/tb_test/genEntry] errors=[examine -radix unsigned sim:/tb_test/errors]"
quit -sim
vlog -sv [file join $bench_dir tb_keygen_engine.sv]
vsim -L vendor -voptargs=+acc -onfinish stop work.tb_keygen_engine
run -all
if {[examine -radix unsigned sim:/tb_keygen_engine/passed] != 1} {error "Internal keygen/GetRandom arbitration failed"}
echo "KEYGEN_HOST_REGRESSION_PASS"
quit -force -code 0

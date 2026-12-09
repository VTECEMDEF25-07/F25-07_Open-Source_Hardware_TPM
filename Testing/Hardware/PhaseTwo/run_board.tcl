# Run with quartus_stp -t run_board.tcl kat|live-rsa|live-aes.
load_package insystem_source_probe
load_package jtag
set mode [lindex $argv 0]
switch -- $mode {
    kat      { set config 4 }
    live-rsa { set config 12 }
    live-aes { set config 10 }
    default  { error "Choose kat, live-rsa or live-aes" }
}
set cables [lsearch -all -inline -glob [get_hardware_names] {DE25-Standard*USB-*}]
if {[llength $cables]!=1} {error "Expected one local DE25 cable"}
set cable [lindex $cables 0]
set devices [get_device_names -hardware_name $cable]
if {[llength $devices]!=1} {error "Expected one device on the local cable"}
set device [lindex $devices 0]
set indices {}
foreach row [get_insystem_source_probe_instance_info -hardware_name $cable -device_name $device] {
    if {[lindex $row 1]==4 && [lindex $row 2]==32 && [lindex $row 3] eq "P2QA"} {
        lappend indices [lindex $row 0]
    }
}
if {[llength $indices]!=1} {error "Expected one P2QA probe"}
set idx [lindex $indices 0]
proc drive {value} {
    global idx
    write_source_data -instance_index $idx -value [format %x $value] -value_in_hex
}
proc read_status {} {
    global idx
    set raw [read_probe_data -instance_index $idx -value_in_hex]
    if {![regexp -nocase {^d25[0-9a-f]{5}$} $raw]} {error "Unexpected image signature $raw"}
    scan $raw %x value
    return $value
}
start_insystem_source_probe -hardware_name $cable -device_name $device
set failed [catch {
    drive $config
    after 40
    if {(([read_status]>>16)&15)!=0} {error "Test controller busy"}
    drive [expr {$config+1}]
    set previous -1
    set deadline [expr {[clock seconds]+240}]
    while {1} {
        set word [read_status]
        set state [expr {($word>>16)&15}]
        if {$state!=$previous} {
            puts [format "%s state=%d probe=%08x" $mode $state $word]
            flush stdout
            set previous $state
        }
        if {$state==9} {
            if {(($word>>12)&15)!=0 || ($word&0xc0)!=0 ||
                (($word>>10)&3)!=(($config>>1)&3) ||
                ($mode ne "live-aes" && !(($word>>9)&1)) ||
                (($word>>8)&1)!=($mode eq "kat")} {error "Invalid terminal status"}
            puts "DE25_PHASE_TWO_PASS $mode"
            break
        }
        if {$state==10} {error [format "Hardware test failed, status %08x" $word]}
        if {[clock seconds]>$deadline} {error [format "Hardware test timed out, status %08x" $word]}
        after 100
    }
} reason]
catch {drive 0}
end_insystem_source_probe
if {$failed} {error $reason}

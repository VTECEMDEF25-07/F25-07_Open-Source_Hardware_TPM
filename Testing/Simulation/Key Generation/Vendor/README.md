# Keygen vendor verification

Set the commented `FPGA_IP_TYPE` define at the top of the selected board source:
0 = Generic, 1 = Altera, 2 = reserved Xilinx (unsupported). The parameter passes
through TPM_TOP and the enabled engine-owned keygen lifecycle to RAM/multiplier
wrappers. Keygen is disabled by default in both board projects.

From the repository root, use fresh absolute scratch directories:

```text
python "Testing/Simulation/Key Generation/Vendor/test_vendor_questa.py" --build PATH
python "Testing/Simulation/Key Generation/Vendor/test_vendor_quartus.py" --build OTHER_PATH
```

The Questa runner uses the engine-owned TPM propagation bench. Rerun it before
claiming current-tree acceptance; historical results do not validate the repaired
bench. Its scope covers
both backend lifecycles, resource propagation, board RAM families and differential
behavior. Xilinx, unknown/negative backends and unsupported RAM families must fail.
Source is compiled as Verilog-2001; only `.sv` benches use SystemVerilog.

Quartus elaborates the actual DE1 and DE25 projects and verifies rejection of
Xilinx by keygen's resource wrappers. It also maps an active Cyclone V scratch
RAM to M10K separately from the disabled board keygen path. These checks do not fit
or program either FPGA, establish full-keygen capacity/timing or test hardware.

Logs and manifests stay under the supplied scratch paths.

// File: tb_tpm_ip_type.sv
// Purpose: Check TPM-level backend propagation and inactive engine-owned keygen admission.
// Original author: Aaron Grossman
// AI assistance: Existing implementation/verification disclosures retained below; Codex standardized this header.

// Filename: tb_tpm_ip_type.sv
// Authors: Aaron Grossman; Project contributors; see Git history.
// Date: 2026-11-08
// General Description: Check TPM-level backend propagation and inactive engine-owned keygen admission.
// AI Disclosure: Codex assisted with coding and verification.
`timescale 1ns/1ps
// IP_TYPE: 0 = Generic, 1 = Altera, 2 = reserved Xilinx (unsupported).
module tb_tpm_ip_type;
    reg clock_50=0, reset_n=0;
    always #10 clock_50=~clock_50;
    genvar backend;
    generate for (backend=0; backend<3; backend=backend+1) begin : configurations
        localparam SELECTED_IP = backend == 0 ? 0 : 1;
        localparam SELECTED_FAMILY = backend == 2 ? "Cyclone V" : "Agilex 5";
        TPM_TOP #(.IP_TYPE(SELECTED_IP), .DEVICE_FAMILY(SELECTED_FAMILY),
                  .ENABLE_INTERNAL_KEYGEN(1)) dut (
            .CLOCK_50(clock_50), .RESET_n(reset_n),
            .SPI_CLOCK(1'b0), .SPI_CS_n(1'b1), .SPI_RST_n(reset_n),
            .SPI_MOSI(1'b0), .SPI_MISO(), .SPI_PIRQ_n(),
            .aes_key_request_ready_i(1'b0), .aes_key_reply_valid_i(1'b0),
            .aes_resolved_key_i(256'd0), .aes_key_reply_code_i(32'd0),
            .aes_slot_allow_i(1'b0)
        );
        initial begin
            if (dut.ee.keygen_enabled.protected_keygen.core.IP_TYPE != SELECTED_IP ||
                dut.ee.keygen_enabled.protected_keygen.core.engine.IP_TYPE != SELECTED_IP ||
                dut.ee.keygen_enabled.protected_keygen.core.engine.math.multiply.IP_TYPE != SELECTED_IP ||
                dut.ee.keygen_enabled.protected_keygen.core.engine.math.scratch.IP_TYPE != SELECTED_IP ||
                dut.ee.keygen_enabled.protected_keygen.core.engine.pair_check.multiplier.IP_TYPE != SELECTED_IP ||
                dut.ee.keygen_enabled.protected_keygen.core.engine.pair_check.private_ram.IP_TYPE != SELECTED_IP)
                $fatal(1,"TPM IP_TYPE did not reach all keygen resources");
            if (dut.ee.keygen_enabled.protected_keygen.core.engine.math.scratch.DEVICE_FAMILY != SELECTED_FAMILY ||
                dut.ee.keygen_enabled.protected_keygen.core.engine.pair_check.private_ram.DEVICE_FAMILY != SELECTED_FAMILY)
                $fatal(1,"Board family did not reach both private memories");
        end
        if (backend != 0) begin : check_vendor_memory
            initial begin
                if (dut.ee.keygen_enabled.protected_keygen.core.engine.math.scratch.altera_ip.implementation.DEVICE_FAMILY != SELECTED_FAMILY ||
                    dut.ee.keygen_enabled.protected_keygen.core.engine.math.scratch.altera_ip.implementation.RAM_BLOCK_TYPE !=
                    (backend == 2 ? "M10K" : "M20K"))
                    $fatal(1,"Incorrect vendor RAM family/block selection");
            end
        end
        always @(posedge clock_50) if (reset_n) begin
            #1;
            if ({dut.ee.keygen_enabled.protected_keygen.core.request_valid_i, dut.ee.keygen_enabled.protected_keygen.source_open_o,
                 dut.ee.keygen_enabled.protected_keygen.core.generation_valid_i, dut.ee.keygen_enabled.protected_keygen.core.result_valid_o,
                 dut.ee.keygen_enabled.protected_keygen.core.status_valid_o,
                 dut.ee.keygen_enabled.protected_keygen.completion_valid_o,
                 dut.ee.keygen_enabled.protected_keygen.slot_valid_o} !== 7'b0)
                $fatal(1,"Inactive TPM keygen lifecycle admitted work");
        end
    end endgenerate
    initial begin
        repeat(4) @(negedge clock_50);
        reset_n=1;
        repeat(6000) @(negedge clock_50);
        $display("PASS TPM_IP_TYPE backends=2 families=2 inactive_cycles=6000");
        $finish;
    end
endmodule

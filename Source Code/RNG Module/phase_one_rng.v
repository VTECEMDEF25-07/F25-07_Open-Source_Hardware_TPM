// File: phase_one_rng.v
// Purpose: Connect entropy health monitoring and gated random-output delivery.
// Original author: Aaron Grossman (earliest Git attribution)
// AI assistance: Existing implementation/verification disclosures retained below; Codex standardized this header.

// RNG owns raw-source health, sticky failure and output suppression.
// Physical entropy on the integrated image is unverified and needs later
// measurement. Simulated fault detection does not establish entropy adequacy.
// Codex assisted implementation. Production board defaults keep ENABLE=0.
module phase_one_rng #(
    parameter ENABLE=0,
    parameter [47:0] RESEED_INTERVAL=48'd1024
)(
    input wire clk, rst_n, request_i, timeout_i,
    output wire [255:0] random_o,
    output wire valid_o, fault_o,
    output wire [7:0] hash_data_o,
    output wire hash_valid_o, hash_last_o,
    input wire hash_ready_i,
    input wire [255:0] digest_i,
    input wire digest_valid_i
);
    wire health_fault, health_ready, reject_sample;
    reg failed;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) failed<=0;
        else if(health_fault || timeout_i) failed<=1;
    assign fault_o = reject_sample || health_fault || failed || timeout_i;
    generate if(ENABLE) begin : enabled
        wire [255:0] entropy_data, drbg_data;
        wire entropy_valid, raw_sample, raw_sample_valid, drbg_valid, entropy_needed;
        wire acquire_entropy = rst_n && entropy_needed && !(health_fault || failed || timeout_i);
        // Let the failing sample reach the detector's sticky register. Feeding
        // reject_sample back to enable would create a combinational loop and
        // prevent the detector from recording the sample it just rejected.
        // RCT and APT retain their history across pauses and see each sample
        // from every acquisition, including initial startup and reseed.
        entropy_source #(.CLEAR_ON_DISABLE(1)) entropy (
            .clk(clk), .rst_n(rst_n), .enable(acquire_entropy),
            .entropy_output(entropy_data), .entropy_valid(entropy_valid),
            .raw_sample(raw_sample), .raw_sample_valid(raw_sample_valid));
        entropy_health health (.clk(clk), .rst_n(rst_n),
            .sample_i(raw_sample), .sample_valid_i(raw_sample_valid),
            .fault_o(health_fault), .ready_o(health_ready), .reject_sample_o(reject_sample));
        // Keep outstanding SHA messages draining after a fault; resetting a
        // requester mid-message would strand shared SHA and break TPM2_Hash.
        random_number_generation #(.RESEED_INTERVAL(RESEED_INTERVAL)) drbg (
            .clk(clk), .rst_n(rst_n),
            .entropy_input(entropy_data),
            .entropy_valid(entropy_valid && health_ready && !fault_o),
            .entropy_needed(entropy_needed), .gen_req(request_i && !fault_o),
            .random_output(drbg_data), .random_valid(drbg_valid), .instantiated(),
            .hash_msg_data(hash_data_o), .hash_msg_valid(hash_valid_o),
            .hash_msg_last(hash_last_o), .hash_msg_ready(hash_ready_i),
            .hash_digest(digest_i), .hash_digest_valid(digest_valid_i));
        assign random_o = fault_o ? 256'd0 : drbg_data;
        assign valid_o = drbg_valid && !fault_o;
    end else begin : disabled
        assign health_fault=0; assign health_ready=0; assign reject_sample=0;
        assign random_o=0; assign valid_o=0;
        assign hash_data_o=0; assign hash_valid_o=0; assign hash_last_o=0;
    end endgenerate
endmodule

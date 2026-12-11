// File: pcr_registers.v
// Purpose: Store one SHA-256 PCR bank with two indexed reads and one write port.
// Original author: Makeda Solomon
// AI assistance: Existing implementation/verification disclosures retained below; Codex standardized this header.

// Filename: pcr_registers.v
// Author: Codex, Makeda Solomon
// Date: November 9, 2026
// Description: Store one SHA-256 PCR bank with two indexed reads and one write port.
// RESET_VALUES packs PCR 0 at the low end. The default models an empty
// bank for module tests. Platform startup and locality policy are upstream.
`default_nettype none
module pcr_registers #(
    parameter integer PCR_COUNT = 24,
    parameter integer INDEX_WIDTH = 5,
    parameter [PCR_COUNT*256-1:0] RESET_VALUES = {PCR_COUNT*256{1'b0}}
) (
    input wire clk, reset_n,
    input wire [INDEX_WIDTH-1:0] read_index, extend_index,
    output wire [255:0] read_data, extend_data,
    output wire read_valid,
    input wire write_enable,
    input wire [INDEX_WIDTH-1:0] write_index,
    input wire [255:0] write_data,
    output reg [31:0] update_counter
);
    (* ramstyle = "MLAB, no_rw_check" *) reg [255:0] bank [0:PCR_COUNT-1];
    reg [PCR_COUNT-1:0] written;
    reg last_write_valid;
    reg [INDEX_WIDTH-1:0] last_write_index;
    reg [255:0] last_write_data;
    wire write_valid = reset_n && write_enable && write_index < PCR_COUNT;
    wire extend_valid = reset_n && extend_index < PCR_COUNT;

    // Reset only the validity bits. Unwritten entries return their configured
    // reset values immediately, so pre-reset contents cannot be observed.
    assign read_valid = reset_n && read_index < PCR_COUNT;
    wire [255:0] read_bank = last_write_valid && read_index == last_write_index ?
                             last_write_data : bank[read_index];
    wire [255:0] extend_bank = last_write_valid && extend_index == last_write_index ?
                               last_write_data : bank[extend_index];
    assign read_data = !read_valid ? 256'b0 :
                       written[read_index] ? read_bank : RESET_VALUES[read_index*256 +: 256];
    assign extend_data = !extend_valid ? 256'b0 :
                         written[extend_index] ? extend_bank : RESET_VALUES[extend_index*256 +: 256];

    // Both readers see the just-committed digest without relying on the
    // FPGA memory's behavior when it reads and writes the same address.
    always @(posedge clk)
        if (write_valid) begin
            bank[write_index] <= write_data;
            last_write_index <= write_index;
            last_write_data <= write_data;
        end

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            written <= 0;
            last_write_valid <= 1'b0;
            update_counter <= 0;
        end else begin
            last_write_valid <= write_valid;
            if (write_valid) begin
                written[write_index] <= 1'b1;
                update_counter <= update_counter + 1'b1;
            end
        end
    end
endmodule
`default_nettype wire

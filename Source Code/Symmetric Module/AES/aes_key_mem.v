// File: aes_key_mem.v
// Purpose: Implement aes key mem for the AES subsystem.
// Original author: Joachim Strombergson
// Contributors: Makeda Solomon (repository contribution).
// Origin: Secworks AES core.
// Copyright and license: Original notice retained below.
// AI assistance: Codex standardized this header; no implementation change.

//======================================================================
//
// aes_key_mem.v
// -------------
// The AES key memory including round key generator.
//
//
// Author: Joachim Strombergson
// Copyright (c) 2013 Secworks Sweden AB
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or
// without modification, are permitted provided that the following
// conditions are met:
//
// 1. Redistributions of source code must retain the above copyright
//    notice, this list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright
//    notice, this list of conditions and the following disclaimer in
//    the documentation and/or other materials provided with the
//    distribution.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
// "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
// LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
// FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
// COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
// INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
// BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT,
// STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
// ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
// ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
//======================================================================

`default_nettype none

module aes_key_mem(
                   input wire            clk,
                   input wire            reset_n,

                   input wire [255 : 0]  key,
                   input wire            keylen,
                   input wire            init,

                   input wire    [3 : 0] round, // synchronous read address
                   output wire [127 : 0] round_key,
                   output wire           ready,
                   output wire           scrub_done,


                   output wire [31 : 0]  sboxw,
                   input wire  [31 : 0]  new_sboxw
                  );


  //----------------------------------------------------------------
  // Parameters.
  //----------------------------------------------------------------
  localparam AES_128_BIT_KEY = 1'h0;
  localparam AES_256_BIT_KEY = 1'h1;

  localparam AES_128_NUM_ROUNDS = 10;
  localparam AES_256_NUM_ROUNDS = 14;

  localparam CTRL_IDLE     = 3'h0;
  localparam CTRL_INIT     = 3'h1;
  localparam CTRL_GENERATE = 3'h2;
  localparam CTRL_DONE     = 3'h3;


  //----------------------------------------------------------------
  // Registers.
  //----------------------------------------------------------------
  (* ramstyle = "no_rw_check", ram_style = "block" *)
  reg [127 : 0] key_mem [0 : 15];
  reg [127 : 0] key_mem_new;
  reg           key_mem_we;
  reg [15 : 0]  key_mem_valid;
  reg [127 : 0] key_mem_read;
  reg           key_mem_read_valid;
  reg [3 : 0]   scrub_addr = 4'h0;
  reg           scrub_pending = 1'b1;
  reg           reset_request;
  reg           reset_seen = 1'b0;

  reg [127 : 0] prev_key0_reg;
  reg [127 : 0] prev_key0_new;
  reg           prev_key0_we;

  reg [127 : 0] prev_key1_reg;
  reg           prev_key1_we;

  reg [3 : 0] round_ctr_reg;
  reg [3 : 0] round_ctr_new;
  reg         round_ctr_rst;
  reg         round_ctr_inc;
  reg         round_ctr_we;

  reg [2 : 0] key_mem_ctrl_reg;
  reg [2 : 0] key_mem_ctrl_new;
  reg         key_mem_ctrl_we;

  reg         ready_reg;
  reg         ready_new;
  reg         ready_we;

  reg [7 : 0] rcon_reg;
  reg [7 : 0] rcon_new;
  reg         rcon_we;
  reg         rcon_set;
  reg         rcon_next;


  //----------------------------------------------------------------
  // Wires.
  //----------------------------------------------------------------
  reg [31 : 0]  tmp_sboxw;
  reg           round_key_update;
  wire          new_schedule = reset_n && init && (key_mem_ctrl_reg == CTRL_IDLE);
  wire          scrub_start = new_schedule || (reset_request && !reset_seen);
  wire          write_key = reset_n && key_mem_we;
  wire          scrub_step = scrub_pending && !scrub_start && !write_key;
  wire          scrub_write = scrub_step && !key_mem_valid[scrub_addr];
  wire [3 : 0]  write_addr = write_key ? round_ctr_reg : scrub_addr;
  wire [127 : 0] write_data = write_key ? key_mem_new : 128'h0;


  //----------------------------------------------------------------
  // Concurrent assignments for ports.
  //----------------------------------------------------------------
  assign round_key = key_mem_read_valid ? key_mem_read : 128'h0;
  assign ready     = ready_reg;
  assign scrub_done = !scrub_pending && !scrub_start;
  assign sboxw     = tmp_sboxw;


  //----------------------------------------------------------------
  // reg_update
  //
  // Update functionality for all registers in the core.
  // All registers are positive edge triggered with asynchronous
  // active low reset. All registers have write enable.
  //----------------------------------------------------------------
  always @ (posedge clk or negedge reset_n)
    begin: reg_update
      if (!reset_n)
        begin
          ready_reg        <= 1'b1;
          rcon_reg         <= 8'h0;
          round_ctr_reg    <= 4'h0;
          prev_key0_reg    <= 128'h0;
          prev_key1_reg    <= 128'h0;
          key_mem_ctrl_reg <= CTRL_IDLE;
        end
      else
        begin
          if (ready_we)
            ready_reg <= ready_new;

          if (rcon_we)
            rcon_reg <= rcon_new;

          if (round_ctr_we)
            round_ctr_reg <= round_ctr_new;

          if (prev_key0_we)
            prev_key0_reg <= prev_key0_new;

          if (prev_key1_we)
            prev_key1_reg <= key_mem_new;

          if (key_mem_ctrl_we)
            key_mem_ctrl_reg <= key_mem_ctrl_new;
        end
    end // reg_update


  //----------------------------------------------------------------
  // Keep the synchronous memory free of asynchronous resets so it maps
  // to block RAM. The datapaths request each key a cycle before using it.
  // They do not consume keys while the schedule is being written.
  //----------------------------------------------------------------
  always @(posedge clk)
    begin
      if (write_key || scrub_write)
        key_mem[write_addr] <= write_data;
      key_mem_read <= key_mem[round];
    end

  // Invalidate old keys immediately on reset or rekey.
  always @(posedge clk or negedge reset_n)
    begin
      if (!reset_n)
        begin
          key_mem_valid <= 16'h0;
          key_mem_read_valid <= 1'b0;
          reset_request <= 1'b1;
        end
      else
        begin
          reset_request <= 1'b0;
          if (new_schedule)
            begin
              key_mem_valid <= 16'h0;
              key_mem_read_valid <= 1'b0;
            end
          else
            begin
              key_mem_read_valid <= key_mem_valid[round];
              if (key_mem_we)
                key_mem_valid[round_ctr_reg] <= 1'b1;
            end
        end
    end

  // Continue clocked erasure even when the CFB worker holds reset low.
  // During rekey, expansion writes take precedence and replace old data.
  always @(posedge clk)
    begin
      reset_seen <= reset_request;
      if (scrub_start)
        begin
          scrub_addr <= 4'h0;
          scrub_pending <= 1'b1;
        end
      else if (scrub_step)
        begin
          scrub_addr <= scrub_addr + 1'b1;
          if (scrub_addr == 4'hf)
            scrub_pending <= 1'b0;
        end
    end


  //----------------------------------------------------------------
  // round_key_gen
  //
  // The round key generator logic for AES-128 and AES-256.
  //----------------------------------------------------------------
  always @*
    begin: round_key_gen
      reg [127 : 0] base_key;
      reg [31 : 0] w0, w1, w2, w3;
      reg [31 : 0] k0, k1, k2, k3;
      reg [31 : 0] schedule_word;
      reg          unrotated_subword;

      // Default assignments.
      key_mem_new   = 128'h0;
      key_mem_we    = 1'b0;
      prev_key0_new = 128'h0;
      prev_key0_we  = 1'b0;
      prev_key1_we  = 1'b0;

      rcon_set   = 1'b1;
      rcon_next  = 1'b0;

      // AES-128 combines the previous half with RotWord/SubWord/Rcon.
      // AES-256 combines the older half with the transformed newest word,
      // alternating the rotation/Rcon step and plain SubWord.
      base_key = keylen == AES_256_BIT_KEY ? prev_key0_reg : prev_key1_reg;
      {w0, w1, w2, w3} = base_key;
      tmp_sboxw = prev_key1_reg[31 : 0];
      unrotated_subword = (keylen == AES_256_BIT_KEY) && round_ctr_reg[0];
      schedule_word = unrotated_subword ? new_sboxw :
                      {new_sboxw[23 : 0], new_sboxw[31 : 24]} ^ {rcon_reg, 24'h0};
      k0 = w0 ^ schedule_word;
      k1 = w1 ^ k0;
      k2 = w2 ^ k1;
      k3 = w3 ^ k2;

      // Generate the specific round keys.
      if (round_key_update)
        begin
          rcon_set   = 1'b0;
          key_mem_we = 1'b1;
          if (round_ctr_reg == 0)
            begin
              key_mem_new = key[255 : 128];
              if (keylen == AES_256_BIT_KEY)
                begin
                  prev_key0_new = key[255 : 128];
                  prev_key0_we = 1'b1;
                end
              else
                begin
                  prev_key1_we = 1'b1;
                  rcon_next = 1'b1;
                end
            end
          else if ((keylen == AES_256_BIT_KEY) && (round_ctr_reg == 1))
            begin
              key_mem_new = key[127 : 0];
              prev_key1_we = 1'b1;
              rcon_next = 1'b1;
            end
          else
            begin
              key_mem_new = {k0, k1, k2, k3};
              prev_key1_we = 1'b1;
              rcon_next = (keylen == AES_128_BIT_KEY) || unrotated_subword;
              if (keylen == AES_256_BIT_KEY)
              begin
                prev_key0_new = prev_key1_reg;
                prev_key0_we  = 1'b1;
              end
            end
        end
    end // round_key_gen


  //----------------------------------------------------------------
  // rcon_logic
  //
  // Caclulates the rcon value for the different key expansion
  // iterations.
  //----------------------------------------------------------------
  always @*
    begin : rcon_logic
      reg [7 : 0] tmp_rcon;
      rcon_new = 8'h00;
      rcon_we  = 1'b0;

      tmp_rcon = {rcon_reg[6 : 0], 1'b0} ^ (8'h1b & {8{rcon_reg[7]}});

      if (rcon_set)
        begin
          rcon_new = 8'h8d;
          rcon_we  = 1'b1;
        end

      if (rcon_next)
        begin
          rcon_new = tmp_rcon[7 : 0];
          rcon_we  = 1'b1;
        end
    end


  //----------------------------------------------------------------
  // round_ctr
  //
  // The round counter logic with increase and reset.
  //----------------------------------------------------------------
  always @*
    begin : round_ctr
      round_ctr_new = 4'h0;
      round_ctr_we  = 1'b0;

      if (round_ctr_rst)
        begin
          round_ctr_new = 4'h0;
          round_ctr_we  = 1'b1;
        end

      else if (round_ctr_inc)
        begin
          round_ctr_new = round_ctr_reg + 1'b1;
          round_ctr_we  = 1'b1;
        end
    end


  //----------------------------------------------------------------
  // key_mem_ctrl
  //
  //
  // The FSM that controls the round key generation.
  //----------------------------------------------------------------
  always @*
    begin: key_mem_ctrl
      reg [3 : 0] num_rounds;

      // Default assignments.
      ready_new        = 1'b0;
      ready_we         = 1'b0;
      round_key_update = 1'b0;
      round_ctr_rst    = 1'b0;
      round_ctr_inc    = 1'b0;
      key_mem_ctrl_new = CTRL_IDLE;
      key_mem_ctrl_we  = 1'b0;

      if (keylen == AES_128_BIT_KEY)
        num_rounds = AES_128_NUM_ROUNDS;
      else
        num_rounds = AES_256_NUM_ROUNDS;

      case(key_mem_ctrl_reg)
        CTRL_IDLE:
          begin
            if (init)
              begin
                ready_new        = 1'b0;
                ready_we         = 1'b1;
                key_mem_ctrl_new = CTRL_INIT;
                key_mem_ctrl_we  = 1'b1;
              end
          end

        CTRL_INIT:
          begin
            round_ctr_rst    = 1'b1;
            key_mem_ctrl_new = CTRL_GENERATE;
            key_mem_ctrl_we  = 1'b1;
          end

        CTRL_GENERATE:
          begin
            round_ctr_inc    = 1'b1;
            round_key_update = 1'b1;
            if (round_ctr_reg == num_rounds)
              begin
                key_mem_ctrl_new = CTRL_DONE;
                key_mem_ctrl_we  = 1'b1;
              end
          end

        CTRL_DONE:
          begin
            ready_new        = 1'b1;
            ready_we         = 1'b1;
            key_mem_ctrl_new = CTRL_IDLE;
            key_mem_ctrl_we  = 1'b1;
          end

        default:
          begin
          end
      endcase // case (key_mem_ctrl_reg)

    end // key_mem_ctrl
endmodule // aes_key_mem

//======================================================================
// EOF aes_key_mem.v
//======================================================================

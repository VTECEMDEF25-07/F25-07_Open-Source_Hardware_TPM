// File: message_schedule.v
// Purpose: Expand SHA-256 message blocks into round words.
// Original author: Kyra Warncke (earliest Git attribution)
// AI assistance: Codex replaced the full schedule array with a 16-word sliding window.

// SHA-256 Message Schedule
// Takes 512-bit input of full or padded block
// Performs expansion to return 32-bit word outputs

module message_schedule(
	input wire clk,
	input wire reset_n,
	input wire [511:0] block_in,
	input wire block_valid,
	
	output reg [31:0] word_out,
	output reg [6:0] word_index,
	output reg word_valid,
	output reg schedule_done,
	output reg busy
);

    // At round t the window holds W[t] through W[t+15].
    reg [31:0] window [0:15];
    reg [5:0] count;
    reg emitting;
    integer i;
	// functions for calculations
	 
	// right rotate function
	function [31:0] rotr; 
		input [31:0] x;
		input [4:0] n;
		begin
			rotr = (x >> n) | (x << (32-n));
		end
	endfunction
	
	// lowercase sigma0 function
	function [31:0] sig0s;
		input [31:0] x; 
		begin
			sig0s = rotr(x, 7) ^ rotr(x, 18) ^ (x >> 3);
		end
	endfunction
	
	// lowercase sigma1 function
	function [31:0] sig1s;
		input [31:0] x;
		begin
			sig1s = rotr(x, 17) ^ rotr(x, 19) ^ (x >> 10);
		end
	endfunction
	
	
    wire [31:0] next_word = sig1s(window[14]) + window[9] +
                            sig0s(window[1]) + window[0];

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            word_out <= 0;
            word_index <= 0;
            word_valid <= 0;
            schedule_done <= 0;
            busy <= 0;
            count <= 0;
            emitting <= 0;
            for (i = 0; i < 16; i = i + 1)
                window[i] <= 0;
        end else begin
            word_valid <= 0;
            schedule_done <= 0;
            if (block_valid && !busy) begin
                for (i = 0; i < 16; i = i + 1)
                    window[i] <= block_in[511-i*32 -: 32];
                // Keep the existing block-to-first-word latency. The former
                // scheduler used 48 expansion cycles and one phase change.
                count <= 48;
                emitting <= 0;
                busy <= 1;
            end else if (busy && !emitting) begin
                if (count == 0)
                    emitting <= 1;
                else
                    count <= count - 1'b1;
            end else if (emitting) begin
                word_out <= window[0];
                word_index <= {1'b0, count};
                word_valid <= 1;
                for (i = 0; i < 15; i = i + 1)
                    window[i] <= window[i+1];
                window[15] <= count < 48 ? next_word : 32'd0;
                count <= count + 1'b1;
                if (count == 63) begin
                    busy <= 0;
                    emitting <= 0;
                    schedule_done <= 1;
                end
            end
        end
    end
endmodule

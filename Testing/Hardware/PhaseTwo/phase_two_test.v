// DE25 engineering image only. Start is held high until the host observes
// a terminal state. Change mode only while idle. No private readback.
module phase_two_test (
    input wire clk, reset_n, start, live,
    input wire [1:0] profile,
    output wire fixture, keygen_request_i, keygen_allow_i,
    output wire [1:0] keygen_profile_i,
    output wire [31:0] keygen_id_i,
    output wire keygen_completion_ready_i, keygen_release_i,
    input wire keygen_ready_o, keygen_completion_o, keygen_slot_valid_o,
    input wire [3:0] keygen_code_o,
    output wire rsa_request_valid_i, rsa_allow_i, rsa_operand_valid_i,
    output wire [31:0] rsa_request_id_i, rsa_operand_data_i,
    output wire [1:0] rsa_operation_i,
    output wire rsa_operand_last_i, rsa_result_ready_i, rsa_completion_ready_i,
    input wire rsa_request_ready_o, rsa_operand_ready_o, rsa_result_valid_o,
    input wire rsa_result_last_o, rsa_completion_valid_o,
    input wire [31:0] rsa_result_data_o, rsa_completion_id_o,
    input wire [3:0] rsa_completion_code_o,
    output wire [31:0] status,
    output wire aes_spi_grant
);
    localparam IDLE=0, GENERATE=1, GENERATED=2, REQUEST=3, SEND=4,
        RECEIVE=5, COMPLETE=6, DESTROY=7, SCRUB=8, PASS=9, FAIL=10, HOLD_AES=11;
    reg [3:0] state, error_code;
    reg [5:0] index;
    reg private_op, use_fixture, mismatch;
    reg [1:0] selected_profile;
    reg [31:0] known_words [0:255];
    reg [31:0] ciphertext [0:63];
    initial $readmemh("rsa_known.hex",known_words);
    wire [31:0] input_word = known_words[{private_op,1'b0,index}];
    wire [31:0] expected_word = known_words[{private_op,1'b1,index}];
    // Live round trip starts below 2^2047, so it is below every RSA2048 n.
    wire [31:0] message_word = {2'b01,4'h9,index,14'h376a,index};
    assign fixture = use_fixture && state!=IDLE;
    assign aes_spi_grant = state==HOLD_AES;
    assign keygen_request_i = state==GENERATE;
    assign keygen_allow_i = keygen_request_i;
    assign keygen_profile_i = selected_profile;
    assign keygen_id_i = 32'd42;
    assign keygen_completion_ready_i = state==GENERATED;
    assign keygen_release_i = state==DESTROY;
    assign rsa_request_valid_i = state==REQUEST;
    assign rsa_allow_i = rsa_request_valid_i;
    assign rsa_request_id_i = 32'h20480001;
    assign rsa_operation_i = {1'b0,private_op};
    assign rsa_operand_valid_i = state==SEND;
    assign rsa_operand_data_i = use_fixture ? input_word :
                                private_op ? ciphertext[index] : message_word;
    assign rsa_operand_last_i = index==63;
    assign rsa_result_ready_i = state==RECEIVE;
    // Accept early errors even when the engine returns no data.
    assign rsa_completion_ready_i = state==SEND || state==RECEIVE || state==COMPLETE;
    assign status = {12'hD25, state, error_code, selected_profile, private_op,
                     use_fixture, mismatch, keygen_slot_valid_o, index};

    always @(posedge clk or negedge reset_n) begin
        if(!reset_n) begin
            state<=IDLE; index<=0; private_op<=0; use_fixture<=0;
            selected_profile<=0; error_code<=0; mismatch<=0;
        end else if(rsa_completion_ready_i && rsa_completion_valid_o &&
                    (state!=COMPLETE || rsa_completion_code_o!=0 ||
                     rsa_completion_id_o!=rsa_request_id_i)) begin
            error_code<=rsa_completion_code_o==0 ? 4'hf : rsa_completion_code_o;
            state<=DESTROY;
        end else case(state)
            IDLE: if(start) begin
                private_op<=0; index<=0; mismatch<=0; error_code<=0;
                selected_profile<=profile; use_fixture<=!live && (profile==1 || profile==2);
                state<=GENERATE;
            end
            GENERATE: if(keygen_ready_o) state<=GENERATED;
            GENERATED: if(keygen_completion_o) begin
                if(keygen_code_o!=0 || !keygen_slot_valid_o) begin
                    error_code<=keygen_code_o==0 ? 4'hf : keygen_code_o;
                    state<=DESTROY;
                end else if(selected_profile==2) state<=REQUEST;
                else state<=use_fixture ? HOLD_AES : DESTROY;
            end
            HOLD_AES: if(live) state<=DESTROY;
            REQUEST: if(rsa_request_ready_o) begin index<=0; state<=SEND; end
            SEND: if(rsa_operand_ready_o) begin
                index<=index+1'b1;
                if(index==63) state<=RECEIVE;
            end
            RECEIVE: if(rsa_result_valid_o) begin
                if(!private_op) ciphertext[index]<=rsa_result_data_o;
                if(rsa_result_last_o!=(index==63) ||
                   (use_fixture && rsa_result_data_o!=expected_word) ||
                   (!use_fixture && private_op && rsa_result_data_o!=message_word))
                    mismatch<=1;
                index<=index+1'b1;
                if(index==63) state<=COMPLETE;
            end
            COMPLETE: if(rsa_completion_valid_o) begin
                if(private_op || mismatch) state<=DESTROY;
                else begin private_op<=1; state<=REQUEST; end
            end
            // Completion acknowledgment precedes release of the RSA lease.
            // Keep requesting destruction until the slot accepts it.
            DESTROY: if(!keygen_slot_valid_o) state<=SCRUB;
            SCRUB: if(keygen_ready_o && !keygen_slot_valid_o)
                state<=mismatch || error_code!=0 ? FAIL : PASS;
            PASS, FAIL: if(!start) state<=IDLE;
            default: state<=FAIL;
        endcase
    end
endmodule

// File: keygen_rsa_engine.v
// Purpose: Connects the dedicated RSA controller to candidate services and shared arithmetic.
// Original author: Aaron Grossman
// AI assistance: Existing implementation/verification disclosures retained below; Codex standardized this header.

// Filename: keygen_rsa_engine.v
// Modules: keygen_rsa_engine
// Authors: Aaron Grossman; Project contributors; see Git history.
// Date: 2026-10-13
// General Description: Connects the dedicated RSA controller to candidate services and shared arithmetic.
// AI Disclosure: Codex and GPT-6 Astra assisted with coding and verification.

// Shared protected arithmetic/services fabric for either RSA controller.

// IP_TYPE: 0 = Generic, 1 = Altera, 2 = reserved Xilinx (unsupported).
module keygen_rsa_engine #(parameter IP_TYPE = 0, parameter DEVICE_FAMILY = "Agilex 5") (
    input wire clock_i, input wire reset_n_i, output wire ready_o,
    input wire cmd_valid_i, output wire cmd_ready_o,
    input wire [7:0] cmd_op_i,
    input wire [31:0] cmd_arg0_i,cmd_arg1_i,cmd_arg2_i,cmd_arg3_i,
    output wire rsp_valid_o,input wire rsp_ready_i,output wire [7:0] rsp_status_o,
    input wire generation_valid_i,output wire generation_ready_o,
    input wire [31:0] generation_data_i,input wire generation_failed_i,
    input wire mem_read_en_i,input wire [11:0] mem_address_i,
    output wire mem_ready_o,output wire mem_read_valid_o,output wire [31:0] mem_read_data_o
);
    localparam [1:0] NONE=0, MATH=1, SERVICE=2, PAIR=3;
    localparam [1:0] PAIR_START=0, PAIR_TRANSFER=1, PAIR_READ_WAIT=2, PAIR_RESPONSE=3;
    reg [1:0] target_reg, pair_state;
    reg [7:0] pair_response_status;
    wire service_select=cmd_op_i>=8'h30 && cmd_op_i<=8'h33;
    wire pair_select=cmd_op_i==8'h34;
    wire math_cmd_ready,math_rsp_valid,service_cmd_ready,service_rsp_valid;
    wire [7:0] math_rsp_status,service_rsp_status;
    wire private_ready,private_read_valid;
    wire [31:0] private_read_data,service_write_data;
    wire service_write_en,service_read_en;
    wire [11:0] service_address;
    wire pair_start_ready,pair_result_valid,pair_factor_request,pair_modulus_valid;
    wire [5:0] pair_word_index;
    wire [31:0] pair_checked_word;
    wire [3:0] pair_status;
    wire pair_transfer=reset_n_i && target_reg==PAIR && pair_state==PAIR_TRANSFER;
    wire pair_read=pair_transfer && pair_factor_request;
    wire pair_write=pair_transfer && pair_modulus_valid;
    wire pair_factor_valid=reset_n_i && target_reg==PAIR && pair_state==PAIR_READ_WAIT && private_read_valid;
    // P and Q are consecutive 32-word operands. The checked 64-word N follows.
    wire [11:0] pair_address=(pair_write ? 12'd224 : 12'd160)+{6'd0,pair_word_index};
    assign ready_o=reset_n_i && target_reg==NONE && math_cmd_ready && service_cmd_ready;
    assign cmd_ready_o=ready_o && ((service_select || pair_select) ? private_ready : math_cmd_ready);
    assign rsp_valid_o=reset_n_i && ((target_reg==MATH && math_rsp_valid) ||
        (target_reg==SERVICE && service_rsp_valid) || (target_reg==PAIR && pair_state==PAIR_RESPONSE));
    assign rsp_status_o=(target_reg==MATH) ? math_rsp_status :
        (target_reg==PAIR) ? pair_response_status : service_rsp_status;
    assign mem_ready_o=reset_n_i && target_reg==NONE && !cmd_valid_i && private_ready;
    assign mem_read_valid_o=reset_n_i && target_reg==NONE && private_read_valid;
    assign mem_read_data_o=mem_read_valid_o ? private_read_data : 32'd0;
    always @(posedge clock_i or negedge reset_n_i) begin
        if(!reset_n_i) begin
            target_reg<=NONE;pair_state<=PAIR_START;pair_response_status<=0;
        end else if(cmd_valid_i && cmd_ready_o) begin
            target_reg<=pair_select ? PAIR : (service_select ? SERVICE : MATH);
            if(pair_select) begin
                if((cmd_arg0_i | cmd_arg1_i | cmd_arg2_i | cmd_arg3_i)!=0) begin
                    pair_state<=PAIR_RESPONSE;pair_response_status<=8'h01;
                end else begin
                    pair_state<=PAIR_START;pair_response_status<=0;
                end
            end
        end else if(rsp_valid_o && rsp_ready_i) target_reg<=NONE;
        else if(target_reg==PAIR) begin
            case(pair_state)
                PAIR_START: if(pair_start_ready) pair_state<=PAIR_TRANSFER;
                PAIR_TRANSFER: if(pair_result_valid) begin
                    pair_response_status<=pair_status==0 ? 8'h00 : (pair_status==2 ? 8'h10 : 8'h04);
                    pair_state<=PAIR_RESPONSE;
                end else if(pair_read && private_ready) pair_state<=PAIR_READ_WAIT;
                PAIR_READ_WAIT: if(pair_factor_valid) pair_state<=PAIR_TRANSFER;
                PAIR_RESPONSE: ;
            endcase
        end
    end
    keygen_math_compact #(.MAX_LIMBS(32), .IP_TYPE(IP_TYPE), .DEVICE_FAMILY(DEVICE_FAMILY)) math (
        .clock_i(clock_i),.reset_n_i(reset_n_i),
        .cmd_valid_i(cmd_valid_i && target_reg==NONE && !service_select && !pair_select),.cmd_ready_o(math_cmd_ready),
        .cmd_op_i(cmd_op_i),.cmd_arg0_i(cmd_arg0_i),.cmd_arg1_i(cmd_arg1_i),.cmd_arg2_i(cmd_arg2_i),.cmd_arg3_i(cmd_arg3_i),
        .rsp_valid_o(math_rsp_valid),.rsp_ready_i(rsp_ready_i && target_reg==MATH),.rsp_status_o(math_rsp_status),
        .mem_write_en_i(pair_write || (service_write_en && target_reg==SERVICE)),
        .mem_read_en_i(pair_read || (service_read_en && target_reg==SERVICE) ||
            (mem_read_en_i && target_reg==NONE && !cmd_valid_i)),
        .mem_address_i((target_reg==PAIR) ? pair_address : (target_reg==SERVICE) ? service_address : mem_address_i),
        .mem_write_data_i(pair_write ? pair_checked_word : service_write_data),.mem_ready_o(private_ready),
        .mem_read_valid_o(private_read_valid),.mem_read_data_o(private_read_data)
    );
    keygen_rsa_services services (
        .clock_i(clock_i),.reset_n_i(reset_n_i),
        .cmd_valid_i(cmd_valid_i && cmd_ready_o && service_select),.cmd_ready_o(service_cmd_ready),
        .cmd_op_i(cmd_op_i),.cmd_arg0_i(cmd_arg0_i),.cmd_arg1_i(cmd_arg1_i),.cmd_arg2_i(cmd_arg2_i),.cmd_arg3_i(cmd_arg3_i),
        .rsp_valid_o(service_rsp_valid),.rsp_ready_i(rsp_ready_i && target_reg==SERVICE),.rsp_status_o(service_rsp_status),
        .generation_valid_i(generation_valid_i),.generation_ready_o(generation_ready_o),
        .generation_data_i(generation_data_i),.generation_failed_i(generation_failed_i),
        .mem_write_en_o(service_write_en),.mem_read_en_o(service_read_en),.mem_address_o(service_address),
        .mem_write_data_o(service_write_data),.mem_ready_i(private_ready && target_reg==SERVICE),
        .mem_read_valid_i(private_read_valid && target_reg==SERVICE),.mem_read_data_i(private_read_data),
        .pair_start_valid_o(),.pair_start_ready_i(1'b0),.pair_p_o(),.pair_q_o(),
        .pair_result_valid_i(1'b0),.pair_result_ready_o(),.pair_n_i(2048'd0),.pair_status_i(4'd0)
    );
    keygen_pair_check #(.IP_TYPE(IP_TYPE), .DEVICE_FAMILY(DEVICE_FAMILY), .STREAM_MODULUS(1)) pair_check (
        .clock_i(clock_i),.reset_n_i(reset_n_i),
        .start_valid_i(target_reg==PAIR && pair_state==PAIR_START),.start_ready_o(pair_start_ready),
        .p_i(1024'd0),.q_i(1024'd0),.result_valid_o(pair_result_valid),.result_ready_i(pair_transfer),
        .n_o(),.status_o(pair_status),.private_d_valid_o(),.private_d_ready_i(1'b0),.private_d_o(),
        .factor_word_i(pair_factor_valid ? private_read_data : 32'd0),
        .word_ready_i(pair_factor_valid || (pair_write && private_ready)),
        .factor_request_o(pair_factor_request),.d_word_valid_o(),.n_word_valid_o(pair_modulus_valid),
        .word_index_o(pair_word_index),.checked_word_o(pair_checked_word)
    );
endmodule

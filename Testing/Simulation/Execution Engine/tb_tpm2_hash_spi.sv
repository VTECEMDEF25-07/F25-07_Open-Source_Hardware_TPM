// File: tb_tpm2_hash_spi.sv
// Purpose: Exercise tpm2 hash spi behavior in simulation.
// Original author: Makeda Solomon (earliest Git attribution)
// AI assistance: Codex standardized this header; no implementation change.

`timescale 1ns/1ns
module tb_tpm2_hash_spi #(parameter ENABLE_AES_TEST = 0, ENABLE_GENERATED_AES_TEST=0);
reg clk=0, clk100=0, rst=0, sck=0, cs=1, mosi=0;
wire miso, irq;
always #10 clk=~clk;
always #5 clk100=~clk100;
localparam [255:0] KEY = 256'h000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f;
wire key_request, key_reply_ready;
wire [31:0] key_handle;
reg key_reply_valid=0, allow_use=1;
reg [31:0] key_reply_code=0;
integer lookups=0;

always @(posedge clk) begin
  if (key_request) begin
    lookups <= lookups + 1;
    key_reply_valid <= 1;
    key_reply_code <= key_handle != 32'h80000000 ? 32'h18b : allow_use ? 0 : 32'h9a2;
  end else if (key_reply_ready)
    key_reply_valid <= 0;
end

TPM_TOP #(.ENABLE_ENCRYPTDECRYPT2(ENABLE_AES_TEST),
 .ENABLE_AES_KEY_FIXTURE(ENABLE_AES_TEST && !ENABLE_GENERATED_AES_TEST),
 .ENABLE_INTERNAL_KEYGEN(ENABLE_GENERATED_AES_TEST), .ENABLE_AES_SLOT_CONSUMER(ENABLE_GENERATED_AES_TEST)) dut(.CLOCK_50(clk),.RESET_n(rst),
.SPI_CLOCK(sck),.SPI_CS_n(cs),.SPI_RST_n(rst),.SPI_MOSI(mosi),.SPI_MISO(miso),.SPI_PIRQ_n(irq),
.aes_key_request_o(key_request), .aes_key_request_ready_i(1'b1), .aes_key_handle_o(key_handle),
.aes_key_reply_valid_i(key_reply_valid), .aes_key_reply_ready_o(key_reply_ready),
.aes_resolved_key_i(KEY), .aes_key_reply_code_i(key_reply_code), .aes_slot_allow_i(allow_use));
reg keygen_fixture_request=0, random_fixture_valid=0;
generate if(ENABLE_GENERATED_AES_TEST) begin : generated_slot_fixture
  // Public simulation fixture at the conditioned source boundary, never RTL
  // fallback logic or a host command. Full keygen and protected slot are real.
  initial begin
    force dut.ee.keygen_request_i=keygen_fixture_request;
    force dut.ee.keygen_profile_i=2'd1;
    force dut.ee.keygen_allow_i=1'b1;
    force dut.random_data=KEY;
    force dut.random_valid=random_fixture_valid;
    force dut.rng_fault=1'b0;
  end
  always @(posedge clk) random_fixture_valid<=rst && dut.random_request && !random_fixture_valid;
  task automatic check_complete;
    wait(!dut.aes_command_enabled.aes_command.busy_o && !dut.ee.aes_slot_reserved_o);
    if(!dut.ee.keygen_slot_valid_o) $fatal(1,"SPI consumption destroyed generated key");
    for(integer j=0;j<1024;j++) if(dut.aes_command_enabled.aes_command.payload[j]!==0)
      $fatal(1,"SPI response copy did not release/erase owned scratch");
    $display("TPM2_GENERATED_AES_SPI_PASS commands=7 external_key_requests=0 scratch=1024");
  endtask
end else begin : generated_slot_fixture
  task automatic check_complete; begin end endtask
end endgenerate
reg [7:0] packet[0:1073], response[0:1062];
reg passed=0;
integer engine_hash_starts=0, engine_hash_replies=0;
always @(posedge clk) if (rst) begin
  if (dut.ee.current_state_o == 10 && dut.ee.active_code == 32'h17d)
    engine_hash_starts <= engine_hash_starts+1;
  if (dut.hash_request && (!dut.ee.hash_active || dut.ee.current_state_o != 11))
    $fatal(1,"SPI Hash bypassed execution engine");
  if (dut.ee.response_valid_o && dut.ee.hash_active && dut.ee.active_code == 32'h17d) begin
    if (dut.ee.current_state_o != 9) $fatal(1,"Hash reply outside engine completion");
    engine_hash_replies <= engine_hash_replies+1;
  end
end
task automatic shift(input [7:0] val,output reg [7:0] got);
  for(integer i=7;i>=0;i=i-1) begin
    mosi=val[i]; #33; sck=1; got[i]=miso; #33; sck=0;
  end
endtask
task automatic transfer(input bit rd,input [15:0] addr,input integer count,input integer offset=0);
reg [7:0] got; integer n, first_data;
begin
  #100; cs=0; #100;
  shift((rd?8'hc0:8'h40)|(count-1),got);
  shift(8'hd4,got); shift(addr[15:8],got); shift(addr[7:0],got);
  n=0;
  while(!got[0] && n<40) begin shift(rd ? 8'd0 : packet[offset],got); n=n+1; end
  // The inherited serializer can consume the first write byte while
  // returning the ready indication on MISO.
  first_data = !rd && n != 0 ? 1 : 0;
  if(!got[0]) $fatal(1,"SPI wait timeout addr=%h",addr);
  for(n=first_data;n<count;n=n+1) begin
     shift(rd ? 8'd0 : packet[offset+n],got);
     if(rd) response[offset+n]=got;
  end
  #100; cs=1; #100;
end endtask
task automatic write_one(input [15:0] addr,input [7:0] val);
begin packet[0]=val; transfer(0,addr,1); end
endtask
task automatic finish_cmd(input integer count);
integer i;
begin
 write_one(16'h0018,8'h20);
 i=0;
 do begin transfer(1,16'h0018,1); i=i+1; end while((response[0]===8'hff || !response[0][4]) && i<300);
 if(response[0]===8'hff || !response[0][4]) $fatal(1,"No dataAvail sts=%h code=%h size=%h op=%h",response[0],dut.commandCode,dut.commandSize,dut.op_state);
 for(integer offset=0;offset<count;offset=offset+64)
   transfer(1,16'h0024,count-offset>64 ? 64 : count-offset,offset);
end endtask
localparam [255:0] ABC=256'hba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad;
localparam [319:0] PLAINTEXT = 320'h000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f2021222324252627;
localparam [319:0] CIPHERTEXT = 320'he9c2ed89b63155e1f87d96dd3aeaa6815992bae8ff869e17a1af95bd78d810cef497f7aca9d80b4f;
localparam [127:0] IV = 128'h101112131415161718191a1b1c1d1e1f;
localparam [127:0] FEEDBACK = 128'hf497f7aca9d80b4f0000000000000000;

task automatic aes_packet(input bit decrypt,input [31:0] handle,
                          input [319:0] data,input bit malformed,input [31:0] rc);
  reg [231:0] prefix;
  reg [167:0] trailer;
  reg [631:0] expected_reply;
  begin
    write_one(16'h0018,8'h40);
    write_one(16'h0018,8'h40);
    prefix = {16'h8002,32'd90,32'h193,handle,32'd9,32'h40000009,16'd0,
              8'd0,16'd0,16'd40};
    trailer = {7'd0,decrypt,16'h0043,16'd16,IV};
    for (integer i=0;i<29;i=i+1) packet[i]=prefix[231-i*8 -:8];
    for (integer i=0;i<40;i=i+1) packet[29+i]=data[319-i*8 -:8];
    for (integer i=0;i<21;i=i+1) packet[69+i]=trailer[167-i*8 -:8];
    if (malformed) packet[17]=8;
    transfer(0,16'h0024,64);
    transfer(0,16'h0024,26,64);
    finish_cmd(rc == 0 ? 79 : 10);
    if (rc == 0) begin
      expected_reply = {16'h8002,32'd79,32'd0,32'd60,16'd40,
                        (decrypt ? PLAINTEXT : CIPHERTEXT),16'd16,FEEDBACK,40'h0000010000};
      for (integer i=0;i<79;i=i+1)
        if (response[i] !== expected_reply[631-i*8 -:8])
          $fatal(1,"AES reply byte %0d expected %h got %h",i,expected_reply[631-i*8 -:8],response[i]);
    end else if ({response[0],response[1],response[2],response[3],response[4],
                  response[5],response[6],response[7],response[8],response[9]} !==
                 {16'h8001,32'd10,rc})
      $fatal(1,"Unexpected AES error response, expected %h got %h",rc,
             {response[6],response[7],response[8],response[9]});
  end
endtask
// OpenSSL AES-256-CFB oracle for the 1024 bytes 00..ff repeated four times.
localparam [8191:0] FULL_CIPHERTEXT = {
    256'he9c2ed89b63155e1f87d96dd3aeaa6815992bae8ff869e17a1af95bd78d810ce,
    256'hf497f7aca9d80b4fd8b4625a25695d61951eaf6533654d7c9e0d5e17d25fafb6,
    256'h71a58cc881d0f208ce2c779e8c6385de8342ac3b050b44517a0eaac377f97859,
    256'ha3b426e8d5cb90bd036249dccdcc61bb5564ac6816545e48885f11bf5d506bb4,
    256'ha6340a968a493f9b214eac46f4b73683f47e31d98b6c234f0fa0234c0db48423,
    256'h8c13f75661782cf30cdf3631f01918d405897878718a6b88e2b27271b45b228e,
    256'hf390fc1faf886ad51835ad1f21c8340e75de4973601cb4d78d21c99cb072106e,
    256'hcc97d84efdb8208e098ecd2f698b38fa469f572b0d2d183e847948c94045588b,
    256'h921a7b70a31ba1c602d13c4e128cfe4fb00854c8756bb9d77e250a00b2d9ccbc,
    256'hc78300cbc24defe9826858a70506f11ce8968266645516cf129e524bb9036f31,
    256'h7328ee95b11d0d8b687b10e7ac32a33ee84664a15b7c8ed58a86529b638a2f47,
    256'hf36b1b7e2ac3a0041bb0f65f14886d33ce40512d6557051f9158ded9361a11f7,
    256'hff468377631c2c964a72f888136d9c411b79857f87d7f6252c210ef14ec3cd14,
    256'hca90516a4e5a4270b71a0297c464960b02a1fcf4663951d1a1cb7f8ac5ed7420,
    256'hdf3e33f8119a2abb2f8125910bc41996565495ee50cfb63e56bc7adb4f06b315,
    256'hcc0a004517827f05e172b02f19c2560b92d9ebcd6d33beec569b5073f3227015,
    256'hc14af9d506a36b95b3cac3593c886a887c5e88b8d71e1a2083a9af39dafd988c,
    256'h4a27b269b5c0cc37dce6fbe60aabf618cfe8c2f3ee63bb4eb3825f122e9550ad,
    256'h167a995504c7176971da585d71e4b2ee7541dd54a473e9660a6f3a5d721468bf,
    256'hef94f04718c196927e722233d8686d3dafa47b6330af30087b959f6dc42074a0,
    256'h3a105711538ab20bf1a73796950e57717d9afa10868834464cb4d90911c275c9,
    256'h016ba3a02596c9fafde6a119ab66955b9bfe41510c5f9816bf3f28db6f704d53,
    256'h50f76a868b0eae4b986442590b08fde78eee37527140dbe0ad1f8f3e0ecdfdd9,
    256'h74458db81253b41ecfc52ed0a83e1faf2b535f4d2611e99ca2ef889fae1dba96,
    256'h99e1742ba9c190ecacdffa0968cb9ea85e5a8b72912a415b429a1eaa39671756,
    256'hd2fea78493162fdba28fe5993a03de2fb83aaedc1a8bb232f5d58624ea7fea69,
    256'he37b206833d5f2ce9756bf0d6058e2ff96fa31d6e8d29cfabc7a3f5464db476a,
    256'h21ea643aba7f7d7acc2a0db084afeb347a54a1f8c19d48825e7d5453cd75136c,
    256'hb308efb11c884b23284a7f04f7843b47a2543b6c359ae236697488f41b8a8ed6,
    256'hb04f234e0551a851ce1b7cc5b4a36824c7fef89759d5c7d29d2150133543578b,
    256'h0f561d3654eacc66f36e259e1d3c8734814966e8cbfa3d3926f54af5d4586129,
    256'h11d0ba751c51b356b42ad199b664d04814c7abddbec033dd3b1d847e8349d373
};

task automatic aes_full_packet(input bit decrypt);
  reg [231:0] prefix;
  reg [167:0] trailer;
  reg [127:0] expected_header;
  reg [183:0] expected_tail;
  reg [7:0] expected_byte;
  begin
    write_one(16'h0018,8'h40);
    write_one(16'h0018,8'h40);
    prefix = {16'h8002,32'd1074,32'h193,32'h80000000,32'd9,32'h40000009,
              16'd0,8'd0,16'd0,16'd1024};
    trailer = {7'd0,decrypt,16'h0043,16'd16,IV};
    for(integer i=0;i<29;i++) packet[i]=prefix[231-i*8 -:8];
    for(integer i=0;i<1024;i++) packet[29+i]=decrypt ? FULL_CIPHERTEXT[8191-i*8 -:8] : i[7:0];
    for(integer i=0;i<21;i++) packet[1053+i]=trailer[167-i*8 -:8];
    for(integer offset=0;offset<1074;offset=offset+64)
      transfer(0,16'h0024,1074-offset>64 ? 64 : 1074-offset,offset);

    // Read the FIFO immediately after SPI status advertises dataAvail.
    finish_cmd(1063);
    expected_header={16'h8002,32'd1063,32'd0,32'd1044,16'd1024};
    expected_tail={16'd16,FULL_CIPHERTEXT[127:0],40'h0000010000};
    for(integer i=0;i<16;i++)
      if(response[i]!==expected_header[127-i*8 -:8])
        $fatal(1,"Full AES SPI header byte %0d got %h",i,response[i]);
    for(integer i=0;i<1024;i++) begin
      expected_byte=decrypt ? i[7:0] : FULL_CIPHERTEXT[8191-i*8 -:8];
      if(response[16+i]!==expected_byte)
        $fatal(1,"Full AES SPI payload byte %0d got %h",i,response[16+i]);
    end
    for(integer i=0;i<23;i++)
      if(response[1040+i]!==expected_tail[183-i*8 -:8])
        $fatal(1,"Full AES SPI trailer byte %0d got %h",i,response[1040+i]);
    $display("TPM2_AES_FULL_SPI_PASS decrypt=%0d bytes=1024",decrypt);
  end
endtask

initial begin
 #3; rst=1; #7; rst=0; #200; rst=1; #1000;
 write_one(16'h0000,8'h02); transfer(1,16'h0000,1);
 if (response[0] !== 8'ha1) $fatal(1,"Locality 0 was not granted");
 repeat (4) begin
 write_one(16'h0018,8'h40);
 write_one(16'h0018,8'h40);
 {packet[0],packet[1],packet[2],packet[3],packet[4],packet[5],packet[6],packet[7],packet[8],packet[9],packet[10],packet[11]}=96'h80010000000c000001440000;
 transfer(0,16'h0024,10); packet[0]=0; packet[1]=0; transfer(0,16'h0024,2);
 finish_cmd(10);
 if({response[6],response[7],response[8],response[9]} !== 0) $fatal(1,"Startup rc %h",{response[6],response[7],response[8],response[9]});
 write_one(16'h0018,8'h40);
 write_one(16'h0018,8'h40);
 {packet[0],packet[1],packet[2],packet[3],packet[4],packet[5],packet[6],packet[7],packet[8],packet[9],packet[10],packet[11],packet[12],packet[13],packet[14],packet[15],packet[16],packet[17],packet[18],packet[19],packet[20]}=168'h8001000000150000017d0003616263000b40000007;
 transfer(0,16'h0024,21);
 finish_cmd(52);
 if({response[0],response[1],response[2],response[3],response[4],response[5],response[6],response[7],response[8],response[9],response[10],response[11]} !== 96'h800100000034000000000020)
 $fatal(1,"Bad hash header %h",{response[0],response[1],response[2],response[3],response[4],response[5],response[6],response[7],response[8],response[9],response[10],response[11]});
 for(integer n=0;n<32;n=n+1) if(response[12+n]!==ABC[255-n*8 -:8]) $fatal(1,"Wrong digest byte %d",n);
 if({response[44],response[45],response[46],response[47],response[48],response[49],response[50],response[51]}!==64'h8024400000070000) $fatal(1,"Bad ticket");
 end
 $display("TPM2_HASH_SPI_ENGINE_ROUTE starts=%0d replies=%0d",engine_hash_starts,engine_hash_replies);
 if (engine_hash_starts != 4 || engine_hash_replies != 4)
   $fatal(1,"Expected four engine-owned SPI Hash commands, starts=%0d replies=%0d",
          engine_hash_starts,engine_hash_replies);
 if (ENABLE_AES_TEST) begin
   if(ENABLE_GENERATED_AES_TEST) begin
     wait(dut.ee.keygen_ready_o); @(negedge clk); keygen_fixture_request=1;
     @(negedge clk); keygen_fixture_request=0;
     wait(dut.ee.keygen_slot_valid_o);
   end
   aes_packet(0,32'h80000000,PLAINTEXT,0,0);
   aes_packet(1,32'h80000000,CIPHERTEXT,0,0);
   if(ENABLE_GENERATED_AES_TEST) begin
     aes_full_packet(0);
     aes_full_packet(1);
   end
   aes_packet(0,32'h80000001,PLAINTEXT,0,32'h18b);
   allow_use=0;
   aes_packet(0,32'h80000000,PLAINTEXT,0,32'h9a2);
   aes_packet(0,32'h80000000,PLAINTEXT,1,32'h144);
   if (lookups != (ENABLE_GENERATED_AES_TEST ? 0 : 4)) $fatal(1,"Wrong external fixture requests %0d",lookups);
   if(ENABLE_GENERATED_AES_TEST) begin
     generated_slot_fixture.check_complete();
   end
   $display("TPM2_ENCRYPTDECRYPT2_SPI_PASS");
 end else begin
   aes_packet(0,32'h80000000,PLAINTEXT,0,32'h143);
   if (lookups != 0) $fatal(1,"Disabled AES command issued key request");
 end
 passed=1;
 $display("TPM2_HASH_SPI_PASS"); $finish;
end
initial begin #5000000; $fatal(1,"SPI global timeout"); end
endmodule

"""Prepare a programmable DE25 engineering image from the board-capacity build.

Run with a new output directory, then compile de25_soc_top in its Project/DE25.
The public fixture feeds only the key generator while its KAT mode is active.
Live key generation and the SPI GetRandom path keep the existing RNG service.
"""
import argparse
import json
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
BENCH = ROOT / 'Testing/Simulation/Asymmetric Module'
sys.path.insert(0, str(BENCH))
from probe_de25_rsa_capacity import PORTS, prepare, replace_once


def write_vectors(project):
    subprocess.run([sys.executable, str(BENCH/'run_rsa_adapter.py'), 'prepare'], check=True)
    vectors = (ROOT/'build/rsa-adapter/rsa_vectors.hex').read_text().splitlines()
    words = [v[i:i+8] for v in vectors for i in range(0, 512, 8)]
    assert len(words) == 256
    (project/'rsa_known.hex').write_text('\n'.join(words)+'\n')
    corpus = ROOT/'Testing/Simulation/Key Generation/reference/expected_keys.json'
    key = json.loads(corpus.read_text())['results'][0]['key']
    draws = [v for factor in ['p', 'q'] for v in [int(key[factor], 16),2,2,2,2,2]]
    words = [f'{(v >> shift) & 0xffffffff:08x}' for v in draws for shift in range(992,-1,-32)]
    (project/'rsa_draws.hex').write_text('\n'.join(words)+'\n')


def build(output):
    project, _, _ = prepare(output)
    write_vectors(project)
    top = project/'de25_soc_top.v'
    text = top.read_text()
    first = text.index(', input wire qa_aes_allow_i')
    end = text.index('\n);', first)
    text = text[:first] + text[end:]
    declarations = '\n'.join(f'wire [{width-1}:0] qa_{p};' for p,width in PORTS.items())
    connections = ',\n        '.join(f'.{p}(qa_{p})' for p in PORTS)
    issuer = '''
    wire [3:0] test_control;
    wire [31:0] test_status;
    wire fixture;
    wire qa_aes_allow_i;
    altsource_probe #(.probe_width(32), .source_width(4), .instance_id("P2QA"),
        .source_initial_value("0"), .enable_metastability("YES"),
        .sld_auto_instance_index("YES")) status_port (
        .probe(test_status), .source(test_control), .source_clk(clock_50), .source_ena(1'b1));
    phase_two_test board_test (.clk(clock_50), .reset_n(tpm_release_reg[1]),
        .start(test_control[0]), .profile(test_control[2:1]), .live(test_control[3]),
        .status(test_status), .fixture(fixture), .aes_spi_grant(qa_aes_allow_i),
        CONNECTIONS);
    '''.replace('CONNECTIONS', connections)
    text = replace_once(text, '    TPM_TOP #', declarations+'\n'+issuer+'\n    TPM_TOP #')
    top.write_text(replace_once(text,'.qa_keygen_request_i(qa_keygen_request_i)',
                                '.fixture(fixture), .qa_keygen_request_i(qa_keygen_request_i)'))
    tpm = project/'TPM_TOP.v'
    text = replace_once(tpm.read_text(), 'input wire aes_slot_allow_i,',
                        'input wire fixture, input wire aes_slot_allow_i,')
    tpm.write_text(replace_once(text,'.keygen_request_i(qa_keygen_request_i)',
                                '.fixture_i(fixture), .keygen_request_i(qa_keygen_request_i)'))

    original = ROOT/'Source Code/Execution Engine/execution_engine.v'
    engine = project/'execution_engine.v'
    text = replace_once(original.read_text(), '\n\t\tclock_i,', '\n        fixture_i,\n\t\tclock_i,')
    text = replace_once(text, 'input         clock_i;', 'input fixture_i;\n    input         clock_i;')
    fixture_rom = '''
    reg [31:0] draws [0:383];
    reg [8:0] draw_index;
    reg draw_exhausted;
    // Public AES-256 CFB test key, most significant word first.
    localparam [255:0] AES_KAT_KEY = 256'h603deb1015ca71be2b73aef0857d77811f352c073b6108d72d9810a30914dff4;
    wire aes_fixture = keygen_profile_i==1;
    wire [31:0] draw_word = aes_fixture ? AES_KAT_KEY[255-draw_index[2:0]*32 -:32] : draws[draw_index];
    wire draw_available = aes_fixture ? draw_index<8 : draw_index<384;
    initial $readmemh("rsa_draws.hex",draws);
    always @(posedge clock_i or negedge reset_n_i) begin
        if(!reset_n_i) begin
            draw_index<=0; draw_exhausted<=0;
        end else if(!fixture_i || kg_open) begin
            draw_index<=0; draw_exhausted<=0;
        end else if(kg_word_ready) begin
            if(draw_available) draw_index<=draw_index+1'b1;
            else draw_exhausted<=1;
        end
    end
    '''
    text = replace_once(text, '    execution_engine_keygen #', fixture_rom+'\n    execution_engine_keygen #')
    for port, real, alternative in [
            ('source_grant_i','kg_grant',"1'b1"), ('source_closed_i','kg_closed',"1'b1"),
            ('source_word_i','kg_word','draw_word'),
            ('source_valid_i','kg_word_valid','draw_available'),
            ('source_fault_i','kg_fault','draw_exhausted')]:
        text = replace_once(text, f'.{port}({real})', f'.{port}(fixture_i ? ({alternative}) : {real})')
    text = replace_once(text, '.key_open_i(kg_open)', '.key_open_i(kg_open && !fixture_i)')
    engine.write_text(text)
    qsf = project/'de25_soc_top.qsf'
    settings = '\n'.join(line for line in qsf.read_text().splitlines()
                         if 'VIRTUAL_PIN' not in line and 'virtual_issuer.sdc' not in line)
    settings = replace_once(settings, original.as_posix(), engine.as_posix())
    qsf.write_text(
        settings +
        f'\nset_global_assignment -name VERILOG_FILE "{(HERE/"phase_two_test.v").as_posix()}"\n' +
        f'set_global_assignment -name SDC_FILE "{(HERE/"diagnostic_jtag.sdc").as_posix()}"\n'
    )
    return project


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    print(build(parser.parse_args().output.resolve()))

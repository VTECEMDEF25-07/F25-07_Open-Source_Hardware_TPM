# Symmetric Module: AI disclosure and AI Use Statement

Contributor attribution is retained in the source files and Git history. The following statement summarizes the AI assistance recorded for this module and its supporting tests.

| Required field | Record |
|---|---|
| Tool | OpenAI Codex. Historical model names and versions are not established by the available records. |
| Purpose | Verilog refactoring, testbench development, debugging, independent reference comparisons, and technical documentation. |
| Extent | AI assistance included the symmetric top-level module, CFB worker, primitive controller, KDFa controller, session parameter controller, supporting testbenches, software-HMAC demonstration, and waveform documentation. Existing contributor and upstream credits are retained. |
| Method | AI supported iterative development and revision of controller logic and verification infrastructure. Self-checking testbenches exercised controller behavior, while software reference calculations provided expected cryptographic results. |
| Verification | Verification included Questa simulations, independent AES-CFB reference comparisons, software HMAC-SHA256 calculations, and memory-interface tests. Results apply to the tested revisions and configurations and do not establish complete TPM integration or hardware-HMAC validation. See the [verification procedures](../../Testing/Simulation/Symmetric%20Module/README.md). |

## Existing attribution records

- [Source Code/Symmetric Module/AES/aes.v](../../Source%20Code/Symmetric%20Module/AES/aes.v)
- [Source Code/Symmetric Module/AES/aes_core.v](../../Source%20Code/Symmetric%20Module/AES/aes_core.v)
- [Source Code/Symmetric Module/AES/aes_decipher_block.v](../../Source%20Code/Symmetric%20Module/AES/aes_decipher_block.v)
- [Source Code/Symmetric Module/AES/aes_encipher_block.v](../../Source%20Code/Symmetric%20Module/AES/aes_encipher_block.v)
- [Source Code/Symmetric Module/AES/aes_inv_sbox.v](../../Source%20Code/Symmetric%20Module/AES/aes_inv_sbox.v)
- [Source Code/Symmetric Module/AES/aes_key_mem.v](../../Source%20Code/Symmetric%20Module/AES/aes_key_mem.v)
- [Source Code/Symmetric Module/AES/aes_sbox.v](../../Source%20Code/Symmetric%20Module/AES/aes_sbox.v)
- [Source Code/Symmetric Module/Controllers/cfb_block.v](../../Source%20Code/Symmetric%20Module/Controllers/cfb_block.v)
- [Source Code/Symmetric Module/Controllers/kdfa_control.v](../../Source%20Code/Symmetric%20Module/Controllers/kdfa_control.v)
- [Source Code/Symmetric Module/Controllers/primitive_controller.v](../../Source%20Code/Symmetric%20Module/Controllers/primitive_controller.v)
- [Source Code/Symmetric Module/Controllers/session_parameter_controller.v](../../Source%20Code/Symmetric%20Module/Controllers/session_parameter_controller.v)
- [Source Code/Symmetric Module/symmetric_top.v](../../Source%20Code/Symmetric%20Module/symmetric_top.v)
- [Testing/Simulation/Symmetric Module/check_symmetric_ram.py](../../Testing/Simulation/Symmetric%20Module/check_symmetric_ram.py)
- [Testing/Simulation/Symmetric Module/hmac_stream_test_service.sv](../../Testing/Simulation/Symmetric%20Module/hmac_stream_test_service.sv)
- [Testing/Simulation/Symmetric Module/professor_demo/hmac_python_bridge.sv](../../Testing/Simulation/Symmetric%20Module/professor_demo/hmac_python_bridge.sv)
- [Testing/Simulation/Symmetric Module/professor_demo/hmac_reference_service.py](../../Testing/Simulation/Symmetric%20Module/professor_demo/hmac_reference_service.py)
- [Testing/Simulation/Symmetric Module/professor_demo/README.md](../../Testing/Simulation/Symmetric%20Module/professor_demo/README.md)
- [Testing/Simulation/Symmetric Module/professor_demo/run_demo.py](../../Testing/Simulation/Symmetric%20Module/professor_demo/run_demo.py)
- [Testing/Simulation/Symmetric Module/symmetric_test_ram.sv](../../Testing/Simulation/Symmetric%20Module/symmetric_test_ram.sv)
- [Testing/Simulation/Symmetric Module/tb_cfb_block.sv](../../Testing/Simulation/Symmetric%20Module/tb_cfb_block.sv)
- [Testing/Simulation/Symmetric Module/tb_kdfa_control.sv](../../Testing/Simulation/Symmetric%20Module/tb_kdfa_control.sv)
- [Testing/Simulation/Symmetric Module/tb_session_parameter_controller.sv](../../Testing/Simulation/Symmetric%20Module/tb_session_parameter_controller.sv)
- [Testing/Simulation/Symmetric Module/tb_symmetric_ram.sv](../../Testing/Simulation/Symmetric%20Module/tb_symmetric_ram.sv)
- [Testing/Simulation/Symmetric Module/WAVEFORM_GUIDE.md](../../Testing/Simulation/Symmetric%20Module/WAVEFORM_GUIDE.md)

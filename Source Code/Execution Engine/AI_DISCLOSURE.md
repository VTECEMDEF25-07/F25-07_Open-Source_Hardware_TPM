# Execution Engine: AI disclosure and AI Use Statement

Contributor attribution is retained in the source files and Git history. The following statement summarizes the AI assistance recorded for this module and its supporting tests.

| Required field | Record |
|---|---|
| Tool | OpenAI Codex. Earlier model names and versions are not established by the available records. |
| Purpose | Implementation assistance recorded for protected key-generation and RSA consumers and the PCR profile; source-header standardization and technical documentation. |
| Extent | Assistance applies to the source, test, and documentation files identified below, within the scope described by their individual credits. Header standardization records documentation work only. Original contributor and upstream implementation credits remain applicable. |
| Method | AI assistance is recorded for internal key-generation and RSA integration and the PCR command profile. Interface and lifecycle documents describe the resulting coordination and ownership contracts. Original prompt transcripts are not included in this statement. |
| Verification | Module-specific verification procedures and limitations are documented in the [supporting verification record](../../Testing/Simulation/Execution%20Engine/KEYGEN_VALIDATION.md). Results apply to the revisions and configurations identified in those records; they do not establish a fresh run against this documentation update or complete TPM compliance. Contributors remain responsible for reviewing and understanding the submitted work. |

## Existing attribution records

- [Source Code/Execution Engine/execution_engine.v](../../Source%20Code/Execution%20Engine/execution_engine.v)
- [Source Code/Execution Engine/execution_engine_keygen.v](../../Source%20Code/Execution%20Engine/execution_engine_keygen.v)
- [Source Code/Execution Engine/execution_engine_pcr.v](../../Source%20Code/Execution%20Engine/execution_engine_pcr.v)
- [Source Code/Execution Engine/execution_engine_rsa.v](../../Source%20Code/Execution%20Engine/execution_engine_rsa.v)
- [Source Code/Execution Engine/input_output_signal_structure.v](../../Source%20Code/Execution%20Engine/input_output_signal_structure.v)
- [Source Code/Execution Engine/PCR_PROFILE.md](../../Source%20Code/Execution%20Engine/PCR_PROFILE.md)
- [Source Code/Execution Engine/startup_procedures_check.v](../../Source%20Code/Execution%20Engine/startup_procedures_check.v)
- [Testing/Simulation/Execution Engine/aes_slot_synthesis.v](../../Testing/Simulation/Execution%20Engine/aes_slot_synthesis.v)
- [Testing/Simulation/Execution Engine/PCR_EXTEND_VALIDATION.md](../../Testing/Simulation/Execution%20Engine/PCR_EXTEND_VALIDATION.md)
- [Testing/Simulation/Execution Engine/run_aes_generated_slot.py](../../Testing/Simulation/Execution%20Engine/run_aes_generated_slot.py)
- [Testing/Simulation/Execution Engine/run_aes_slot_regressions.py](../../Testing/Simulation/Execution%20Engine/run_aes_slot_regressions.py)
- [Testing/Simulation/Execution Engine/run_keygen_lifecycle.py](../../Testing/Simulation/Execution%20Engine/run_keygen_lifecycle.py)
- [Testing/Simulation/Execution Engine/synthesize_aes_slot.py](../../Testing/Simulation/Execution%20Engine/synthesize_aes_slot.py)
- [Testing/Simulation/Execution Engine/tb_aes128_generated_slot.sv](../../Testing/Simulation/Execution%20Engine/tb_aes128_generated_slot.sv)
- [Testing/Simulation/Execution Engine/tb_aes_generated_slot.sv](../../Testing/Simulation/Execution%20Engine/tb_aes_generated_slot.sv)
- [Testing/Simulation/Execution Engine/tb_execution_engine_fsm.v](../../Testing/Simulation/Execution%20Engine/tb_execution_engine_fsm.v)
- [Testing/Simulation/Execution Engine/tb_execution_engine_handle_valid.v](../../Testing/Simulation/Execution%20Engine/tb_execution_engine_handle_valid.v)
- [Testing/Simulation/Execution Engine/tb_execution_engine_header_valid.v](../../Testing/Simulation/Execution%20Engine/tb_execution_engine_header_valid.v)
- [Testing/Simulation/Execution Engine/tb_execution_engine_session_valid.v](../../Testing/Simulation/Execution%20Engine/tb_execution_engine_session_valid.v)
- [Testing/Simulation/Execution Engine/tb_getrandom_engine.sv](../../Testing/Simulation/Execution%20Engine/tb_getrandom_engine.sv)
- [Testing/Simulation/Execution Engine/tb_keygen_encryptdecrypt2.sv](../../Testing/Simulation/Execution%20Engine/tb_keygen_encryptdecrypt2.sv)
- [Testing/Simulation/Execution Engine/tb_keygen_engine.sv](../../Testing/Simulation/Execution%20Engine/tb_keygen_engine.sv)
- [Testing/Simulation/Execution Engine/tb_keygen_slot.sv](../../Testing/Simulation/Execution%20Engine/tb_keygen_slot.sv)
- [Testing/Simulation/Execution Engine/tb_tpm2_getrandom_spi.sv](../../Testing/Simulation/Execution%20Engine/tb_tpm2_getrandom_spi.sv)
- [Testing/Simulation/Execution Engine/tb_tpm2_hash_command.sv](../../Testing/Simulation/Execution%20Engine/tb_tpm2_hash_command.sv)
- [Testing/Simulation/Execution Engine/tb_tpm2_hash_spi.sv](../../Testing/Simulation/Execution%20Engine/tb_tpm2_hash_spi.sv)
- [Testing/Simulation/Execution Engine/tb_tpm2_pcr_command.sv](../../Testing/Simulation/Execution%20Engine/tb_tpm2_pcr_command.sv)
- [Testing/Simulation/Execution Engine/tb_tpm2_pcr_extend_command.sv](../../Testing/Simulation/Execution%20Engine/tb_tpm2_pcr_extend_command.sv)
- [Testing/Simulation/Execution Engine/tb_tpm2_pcr_extend_spi.sv](../../Testing/Simulation/Execution%20Engine/tb_tpm2_pcr_extend_spi.sv)
- [Testing/Simulation/Execution Engine/tb_tpm2_pcr_spi.sv](../../Testing/Simulation/Execution%20Engine/tb_tpm2_pcr_spi.sv)

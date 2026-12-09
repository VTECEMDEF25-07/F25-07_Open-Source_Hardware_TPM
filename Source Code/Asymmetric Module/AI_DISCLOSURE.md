<!--
Filename: AI_DISCLOSURE.md
Authors: Sam McCrowell; project contributors; see Git history.
Date: 2026-12-09
General Description: Records AI assistance used for asymmetric RTL and verification.
AI Disclosure: Codex assisted with RSA consumer RTL, timing review, and new testbench updates.
-->

# Asymmetric Module: AI disclosure and AI Use Statement

Contributor attribution is retained in the source files and Git history. The following statement summarizes the AI assistance recorded for this module and its supporting tests.

| **Required field** | **Record** |
|---|---|
| Tool | OpenAI Codex (GPT-6 model). |
| Purpose | RTL implementation assistance, timing-debugging, testbench and runner updates, and verification. |
| Extent | For montgomery_mult.v, Codex reviewed timing paths and recommended registering the intermediate sum between the wide addition stages; the corresponding pipeline/FSM revision was materially AI-influenced. The headers of rsa_modexp.v and rsa_controller.v state that Codex standardized their headers only, with no implementation change. For the newly added asymmetric tests, Codex corrected the two Python runners' RTL/testbench paths, updated the testbench port connections to match the RTL, and increased the RSA testbench cycle limits. No pre-existing testbenches were changed. |
| Method | The student asked Codex to inspect compilation/timing output, recommend a timing change, and help run the new asymmetric tests. Codex inspected the RTL/testbench interfaces, corrected paths and port mappings, adjusted RSA test timeouts based on observed fixed-schedule latency, then compiled and ran the tests. |
| Verification | Verilator 5.020 simulations under WSL passed: 48 small-width Montgomery cases, 18 full-width Montgomery vectors checked against Python reference calculations, 32 small-width modular-exponentiation cases, 23 controller cases, and one 2048-bit modular-exponentiation vector checked against Python pow() (16,801,798 cycles). These results verify the tested RTL and vectors; they do not establish that the design meets the 50 MHz timing target or passes FPGA fit. No hardware test was performed. |

## Existing attribution records

- [Source Code/Asymmetric Module/montgomery_mult.v](../../Source%20Code/Asymmetric%20Module/montgomery_mult.v)
- [Source Code/Asymmetric Module/rsa_controller.v](../../Source%20Code/Asymmetric%20Module/rsa_controller.v)
- [Source Code/Asymmetric Module/rsa_modexp.v](../../Source%20Code/Asymmetric%20Module/rsa_modexp.v)
- [Testing/Simulation/Asymmetric Module/package_rsa_evidence.py](../../Testing/Simulation/Asymmetric%20Module/package_rsa_evidence.py)
- [Testing/Simulation/Asymmetric Module/rsa_slot_synthesis.v](../../Testing/Simulation/Asymmetric%20Module/rsa_slot_synthesis.v)
- [Testing/Simulation/Asymmetric Module/run_protected_d.py](../../Testing/Simulation/Asymmetric%20Module/run_protected_d.py)
- [Testing/Simulation/Asymmetric Module/run_rsa_adapter.py](../../Testing/Simulation/Asymmetric%20Module/run_rsa_adapter.py)
- [Testing/Simulation/Asymmetric Module/run_rsa_fast.py](../../Testing/Simulation/Asymmetric%20Module/run_rsa_fast.py)
- [Testing/Simulation/Asymmetric Module/run_rsa_retry.py](../../Testing/Simulation/Asymmetric%20Module/run_rsa_retry.py)
- [Testing/Simulation/Asymmetric Module/run_rsa_vendor.py](../../Testing/Simulation/Asymmetric%20Module/run_rsa_vendor.py)
- [Testing/Simulation/Asymmetric Module/synthesize_rsa_slot.py](../../Testing/Simulation/Asymmetric%20Module/synthesize_rsa_slot.py)
- [Testing/Simulation/Asymmetric Module/tb_protected_d.sv](../../Testing/Simulation/Asymmetric%20Module/tb_protected_d.sv)
- [Testing/Simulation/Asymmetric Module/tb_rsa_adapter.sv](../../Testing/Simulation/Asymmetric%20Module/tb_rsa_adapter.sv)
- [Testing/Simulation/Asymmetric Module/tb_rsa_generated.sv](../../Testing/Simulation/Asymmetric%20Module/tb_rsa_generated.sv)
- [Testing/Simulation/Asymmetric Module/tb_rsa_retry.sv](../../Testing/Simulation/Asymmetric%20Module/tb_rsa_retry.sv)
- [Testing/Simulation/Asymmetric Module/tb_montgomery_mult.v](../../Testing/Simulation/Asymmetric%20Module/tb_montgomery_mult.v)
- [Testing/Simulation/Asymmetric Module/tb_montgomery_mult_vectors.v](../../Testing/Simulation/Asymmetric%20Module/tb_montgomery_mult_vectors.v)
- [Testing/Simulation/Asymmetric Module/tb_rsa_controller.v](../../Testing/Simulation/Asymmetric%20Module/tb_rsa_controller.v)
- [Testing/Simulation/Asymmetric Module/tb_rsa_modexp.v](../../Testing/Simulation/Asymmetric%20Module/tb_rsa_modexp.v)
- [Testing/Simulation/Asymmetric Module/tb_rsa_modexp_vectors.v](../../Testing/Simulation/Asymmetric%20Module/tb_rsa_modexp_vectors.v)
- [Testing/Simulation/Asymmetric Module/test_montgomery_mult_2048.py](../../Testing/Simulation/Asymmetric%20Module/test_montgomery_mult_2048.py)
- [Testing/Simulation/Asymmetric Module/test_rsa_modexp_2048.py](../../Testing/Simulation/Asymmetric%20Module/test_rsa_modexp_2048.py)

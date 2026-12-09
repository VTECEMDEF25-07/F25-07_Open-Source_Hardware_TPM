<!--
Filename: AI_DISCLOSURE.md
Authors: Sam McCrowell; project contributors; see Git history.
Date: 2026-12-09
General Description: Records AI assistance used for asymmetric RTL and verification.
AI Disclosure: Codex assisted with RSA consumer RTL, timing review, and new testbench updates.
-->

# AI disclosure and AI Use Statement

**Contributor:** Sam McCrowell

| **Required field** | **Record** |
|---|---|
| Tool | OpenAI Codex (GPT-6 model). |
| Purpose | RTL implementation assistance, timing-debugging, testbench and runner updates, and verification. |
| Extent | For montgomery_mult.v, Codex reviewed timing paths and recommended registering the intermediate sum between the wide addition stages; the corresponding pipeline/FSM revision was materially AI-influenced. The headers of rsa_modexp.v and rsa_controller.v state that Codex standardized their headers only, with no implementation change. For the newly added asymmetric tests, Codex corrected the two Python runners' RTL/testbench paths, updated the testbench port connections to match the RTL, and increased the RSA testbench cycle limits. No pre-existing testbenches were changed. |
| Method | The student asked Codex to inspect compilation/timing output, recommend a timing change, and help run the new asymmetric tests. Codex inspected the RTL/testbench interfaces, corrected paths and port mappings, adjusted RSA test timeouts based on observed fixed-schedule latency, then compiled and ran the tests. |
| Verification | Verilator 5.020 simulations under WSL passed: 48 small-width Montgomery cases, 18 full-width Montgomery vectors checked against Python reference calculations, 32 small-width modular-exponentiation cases, 23 controller cases, and one 2048-bit modular-exponentiation vector checked against Python pow() (16,801,798 cycles). These results verify the tested RTL and vectors; they do not establish that the design meets the 50 MHz timing target or passes FPGA fit. No hardware test was performed. |

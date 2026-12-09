# RNG module

Author: Aaron Grossman (organization notes; original source authorship preserved).

The original standalone sources came from PR #38; original source authorship is preserved.

- `RNG.v`: standalone RNG command/response wrapper.
- `entropy_source.v`, `ring_osc.v`: entropy-source implementation and oscillator model.
- `random_number_generation.v`: the supplied RNG processing state machine.
- `tpm2_get_random.v`: standalone TPM2_GetRandom byte-stream handler.
- `entropy_capture.v`, `uart.v`: raw-sample capture and UART transfer; these are required by the DE25 entropy-capture feature, not by the standalone `RNG` wrapper.

Hash_DRBG now implements SHA-256 instantiate, reseed and 256-bit generate operations through an external hash byte-stream interface. The external SHA service must be connected by the integrator; it is not implemented by `RNG.v`. The standalone `RNG.v` wrapper ties `rng_fault` low. The integrated TPM instead uses `phase_one_rng` with raw-source health checks and fault suppression, plus `rng_word_service` to share the DRBG between GetRandom and keygen. Both features default off in board builds. Physical entropy qualification remains open; see the [engine lifecycle](../Execution%20Engine/KEYGEN_LIFECYCLE.md).

See [RNG simulations](../../Testing/Simulation/RNG%20Module/README.md) and [DE25 entropy capture](../../Testing/Hardware/RNG%20Module/README.md).

## AI use and attribution

See the [AI Use Statement](AI_DISCLOSURE.md) for the tool, purpose, extent, method, verification, and supporting file credits.

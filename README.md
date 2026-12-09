<!-- Authors: Aaron Grossman (changes in this PR); existing project contributors; see Git history. -->
# Open-source hardware TPM

Virginia Tech Lenovo-sponsored senior design project.

The full Phase Two engineering image fits the DE25 at **31,815 of 46,800
ALMs (68%)**. The physical board generated a fresh RSA-2048 key, completed
public and private operations and erased the slot. Use the
[DE25 Phase Two build and hardware tests](Testing/Hardware/PhaseTwo/README.md)
to reproduce the enabled configuration.

## Layout

- `Project/DE1/`: DE1-SoC Quartus project, board wrapper, pins and constraints (direct 50 MHz, no PLL).
- `Project/DE25/`: DE25 Quartus project, board wrapper, PLL, pins, constraints and Fan Controller.
- `Source Code/`: shared TPM top and reusable module folders, including the standalone RNG sources.
- `Testing/Simulation/`: module testbenches, RNG benches and DE25 cooling regression scripts/models.
- `Testing/Hardware/`: physical-board capture assets, host testers and testing procedures.

## Open and compile

1. Open the board's Quartus project:
   - DE1-SoC: `Project/DE1/de1_soc_top.qpf` in Quartus Lite/Standard with Cyclone V support.
   - DE25 Standard RevD: `Project/DE25/de25_soc_top.qpf` in Quartus Pro 26.1 with Agilex 5 support.
2. Select **Processing > Start Compilation** in Quartus.

Keep the complete repository together: project source paths are relative. Generated outputs are ignored; source, constraints, project settings and required test inputs remain tracked.

## DE25 SPI wiring configuration

Set `DE25_SPI_TARGET` on line 8 of [`Project/DE25/de25_spi_pins.tcl`](Project/DE25/de25_spi_pins.tcl) before compiling:

```tcl
set DE25_SPI_TARGET usb_adapter
```

- `usb_adapter` (default): USB-to-SPI adapter on the even-numbered JP1 signal contacts.
- `lenovo_tester`: Raspberry Pi running Lenovo's TPM tester on the adjacent odd-numbered JP1 signal contacts.

Change the setting, recompile `Project/DE25/de25_soc_top.qpf`, and program the resulting SOF. The setting selects physical pins through Quartus Tcl constraints; it is separate from the HDL `FPGA_IP_TYPE` resource selection. See the [DE25 wiring table](Project/DE25/README.md#spi-wiring-selection) for connector pins and Pi connections. The Lenovo pin map still requires physical validation.

The [common SPI guide](Source%20Code/IO%20Interface/SPI.md) defines host timing and test commands.

See [board setup](Project/README.md) for board details and [simulation instructions](Testing/Simulation/README.md) for simulations. Each board's VALIDATION.md records build results and timing/hardware limitations.

Key generation: [design and review](Source%20Code/Key%20Generation/README.md), [simulation runners](Testing/Simulation/Key%20Generation/README.md). The portable core remains separate from TPM command integration.


## Phase Two handoff capability matrix

The default configuration below follows the December 8, 2026 handoff.
The optimization branch ports the earlier RAM-backed arithmetic to merged
main and adds a separately buildable engineering profile.

| Capability | Default board configuration | Optional / internal support and limits |
| --- | --- | --- |
| SPI and inherited routing | Connected | Legacy authorization placeholders do not establish complete TPM semantics. Physical acceptance is image-specific. |
| TPM2_Hash | Enabled | No-session SHA-256 with TPM_RH_NULL; simulated SPI tested. |
| PCR_Read / GetCapability PCR bank discovery | Enabled | Limited documented PCR profile; not complete capability enumeration. |
| PCR_Extend | Disabled: ENABLE_PCR_EXTEND=0 | Optional tested profile; real authorization/locality and persistence remain open. |
| GetRandom | Disabled: ENABLE_GETRANDOM=0 | Optional RNG health/failure handling; physical entropy unqualified. |
| EncryptDecrypt2 | Disabled: ENABLE_ENCRYPTDECRYPT2=0 | AES-256 CFB, 16-byte IV, up to 1024 payload bytes. Handle/empty-password/allow fixtures are not production authorization. |
| AES/RSA generation | Disabled: ENABLE_INTERNAL_KEYGEN=0 | Internal protected volatile slot; no standard host creation command. |
| Generated AES consumption | Disabled: ENABLE_AES_SLOT_CONSUMER=0 | AES-256 optional packet route; AES-128 internal decoded worker only. Known-key fixture separately disabled: ENABLE_AES_KEY_FIXTURE=0. |
| RSA-2048 consumption | Internal-only; board requests inactive and consumer disabled | The engineering profile passes public/private known answers and live key generation on the DE25. Standard RSA host commands and padding remain open. |
| Standard object lifecycle / RSA commands | Unsupported by these integrations | Create/CreatePrimary/CreateLoaded/Load/ReadPublic/FlushContext and RSA Encrypt/Decrypt/Sign/VerifySignature need real implementations; inherited placeholders do not count. |
| Production security services | Incomplete | Real sessions/policy, handles/Names, wrapping, hierarchy seeds, NV persistence and entropy qualification remain open. |

The [engineering image results](Testing/Hardware/PhaseTwo/README.md) cover
physical acceptance on this branch. Earlier tests are recorded in the
[engine profiles](Source%20Code/Execution%20Engine/README.md),
[RSA contract](Source%20Code/Execution%20Engine/RSA_PROTECTED_CONSUMER.md)
and [RSA simulation history](Testing/Simulation/Asymmetric%20Module/RSA_VALIDATION.md).

See [the consolidated handoff backlog](FUTURE_WORK.md) for priorities, proposed owners and acceptance criteria.

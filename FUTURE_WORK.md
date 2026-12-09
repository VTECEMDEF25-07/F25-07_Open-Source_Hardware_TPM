# Phase Two closeout and Phase Three handoff

Audited December 8, 2026 against develop 701af27 (PR58 and PR59). PR60 is closed/unmerged. This is the canonical backlog, consolidating FUTURE_WORK.md and futurework.md; the latter redirects here.

Owner roles below are proposed responsibilities, not confirmed personal assignments. Assign named owners when accepting the work. See the [capability matrix](README.md#phase-two-handoff-capability-matrix).

P0: handoff closeout. P1: enabled hardware acceptance, or explicit transfer as unresolved work. P2: Phase Three implementation. Documentation alone does not close an item.

| ID | Priority | Work | Proposed owner | Acceptance criteria |
| --- | --- | --- | --- | --- |
| H01 | P0 | Freeze/package baseline | Phase Two release coordinator | Approved commit, source ZIP, checksum and evidence manifest agree; replace PR58-only archive; reconcile stale PR62 scope when promotion is authorized. |
| H02 | P0 | Reproducible tools/tests | Verification owner | Configurable tool paths, versions/vendor libraries, indexed commands/pass markers; reproduce from a second checkout; resolve current Questa/WSL startup blockers. |
| H03 | P0 | Final regression | Verification owner + subsystem leads | Agreed SPI/Hash/PCR/RNG/AES/keygen/RSA suite against frozen inputs, retained logs/hashes; distinguish Generic/vendor, fresh/retained evidence and deferred long tests. |
| H04 | P0 | Requirements/ownership handoff | Phase Two leads + Phase Three lead | Every requirement has implemented/tested/deferred status and evidence; named owners; board defaults and fixture/internal-only interfaces documented. |
| H05 | P0 before public release | Licensing | Team/faculty release owner | Approved repository license and third-party attribution/redistribution inventory. No repository-level license was found in audited tree. |
| B01 | P1 | RSA area/timing repair | Asymmetric RTL lead + FPGA implementation owner | Fit RSA2048 with intended AES/keygen composition on selected device and meet timing; preserve numerical/reset/erasure tests. Current DE25 harness: 59,220/46,800 ALMs; fit timed out at 1,800 seconds. PR60 numbers cannot qualify merged code. |
| B02 | P1 | Exact board build | FPGA implementation owner | Record board/revision, feature parameters, tools, pins, constraints and SOF hash; complete fit/all-corner timing; review warnings. Historical default-image results are not enabled-image signoff. |
| B03 | P1 | SPI/Lenovo physical acceptance | IO lead + board test owner | Exact-image eight C suites, repeated commands/reset, actual clock measurement and selected pin-map verification including Lenovo Pi. DE1 physical acceptance remains open. |
| B04 | P1 | RNG physical qualification | RNG lead + verification owner | Predefined criteria, raw pre-conditioning samples per image/board/configuration, offline assessment and recorded decision. Runtime stuck/biased-source checks are insufficient. |
| B05 | P1 | Sustained operation | System test owner | Traceable duration/throughput criteria and complete exact-image logs; record 72-hour requirement status without claiming unperformed testing. |
| P01 | P2 | Object/creation/loading commands | Phase Three object/command owner | Implement prerequisites and positive/negative cases below; sensitive state stays out of host scratch. |
| P02 | P2 | Authorization/locality/sessions/policy | Phase Three security-interface owner | Matching authorization before work/mutation; denied, interrupted and stale requests tested. |
| P03 | P2 | Seeds/wrapping/NV lifecycle | Phase Three persistence owner | Protected parent/seed lifecycle, repeatable primary derivation, unwrap validation and consistent restart/interruption behavior. |
| P04 | P2 | RSA host commands/padding | Phase Three asymmetric/command owner | Declared standard schemes and marshalling; independent vectors plus malformed/unauthorized rejection. Raw internal arithmetic is not complete TPM RSA support. |
| P05 | P2 | PCR lifecycle | Phase Three PCR/persistence owner | Profile-defined locality/Startup/Reset/Shutdown/save/restore; rejected requests preserve PCRs/counter; test resume/interruption. |

## Retained SPI follow-ups


- [ ] Complete physical high-speed acceptance on DE25 and physical testing on
  DE1. Reviewed DE25 image `80597de` passes all eight C suites at 1/15 MHz SPI,
  but configured 30 MHz times out during command execution. Its SOF hash and
  timing results are in the DE25 validation document.
- [ ] Verify a true 24 MHz hardware clock. The existing FTDI/libMPSSE setup
  configures 30 MHz from a 24 MHz request. Earlier PR-image tests failed at
  that setting; unmodified main later passed it, while the reviewed merge
  fails again. Investigate waveforms and the execution timeout.
- [ ] Resolve full-TPM minimum-frame timing before reducing the current
  ≥100 ns CS setup/hold/high contract. A historical 5/5/50 ns replay failed
  13 original assertions even though the isolated serializer passed.

See the [SPI contract](Source%20Code/IO%20Interface/SPI.md) and
[DE1](Project/DE1/VALIDATION.md) / [DE25](Project/DE25/VALIDATION.md) validation.



## Detailed Phase Three prerequisites

The following details are preserved from the former futurework.md.


## Validate RNG entropy for each implemented FPGA image

FPGA fitting can change the entropy source's physical placement, routing, and
sampling behavior. Bind the entropy evidence to the exact programmed image and
board profile, including the image identifier, board revision, and sampling
configuration.

- Provide built-in raw-sample collection and a self-test, or require an
  external hardware capture. Collect raw samples before conditioning and
  assess them offline.
- Define acceptance criteria before testing. Record the capture conditions,
  assessment method, results, and pass or fail decision for each image and
  board profile before relying on the RNG for cryptographic use.

The existing stuck- and biased-source checks detect runtime faults and stop
random output on detection. They do not establish the physical source's
entropy.

## Complete the Phase Three PCR handoff

- Replace the configured empty-password PCR profile with the real Phase Three
  authorization and session interface. Apply the profile's locality policy
  before any PCR mutation.
- Implement external NV and profile-defined Startup, PCR Reset, Shutdown,
  state save, and restore. Keep PCR bank updates and the update counter
  consistent through rejected requests, interruptions, and resume.
- Add end-to-end tests for authorization and locality rejection, unchanged PCRs
  and counter on rejection, and bank and counter behavior after resume.

## Connect key generation to standard TPM object commands

The internal AES-128/AES-256 and RSA-2048 integrations use one protected volatile
slot. Simulation covers generation, complete-result commit, protected consumers,
terminal ownership, release and clearing. The RSA consumer derives checked d
inside a reserved lease while preserving the published n/e/p/q slot format.
These interfaces add no host-facing TPM command codes. Testbench allow/deny
decisions are fixtures, not production authorization. See the
[protected RSA boundary and limits](Source%20Code/Execution%20Engine/RSA_PROTECTED_CONSUMER.md)
and [validation](Testing/Simulation/Asymmetric%20Module/RSA_VALIDATION.md);
simulation does not establish enabled-image fit, timing or physical acceptance.

### Command prerequisites

| Command | What remains to implement |
| --- | --- |
| `TPM2_ReadPublic` | Resolve a loaded object by its transient handle and marshal its public area, Name, and qualified Name. The basic read requires no object-use authorization. |
| `TPM2_FlushContext` | Release a valid transient object, invalidate its handle, and clear sensitive state before reusing the slot. The first slice can cover transient objects. |
| `TPM2_Create` | Validate the public template and sensitive inputs, authorize the storage parent, call the appropriate generator, and package the result in a private blob protected for that parent. |
| `TPM2_Load` | Authorize the parent, verify and unwrap the private blob, and install the object under a transient handle without regenerating its key. |
| `TPM2_CreateLoaded` | Implement the required parent or hierarchy rules, authorization, and protected object handling for creation followed immediately by loading. |
| `TPM2_CreatePrimary` | Authorize the hierarchy and derive a repeatable generation stream from its protected primary seed and the relevant creation inputs. Connect that stream to the existing core and load the resulting object. |

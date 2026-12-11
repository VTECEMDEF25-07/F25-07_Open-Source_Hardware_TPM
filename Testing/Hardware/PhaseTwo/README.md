# Phase Two on the DE25

This directory builds an engineering image for the DE25 Standard RevD
(A5ED013BB32AE4SCS). It includes the existing SPI command path, cooling
controller, SHA/PCR, RNG, AES-256 CFB, protected key generation and RSA-2048.
The test controller supplies the internal key-generation and RSA request
handshakes. Standard TPM object creation, authorization and RSA commands
remain Phase Three work.

## Optimized fit and persistent boot

The December 11 delivery build uses **18,650 of 46,800 ALMs (40%)**, down
41.4% from the previous fit. It retains 2,048-bit RSA and uses 25,210
dedicated registers, 37 RAM blocks and eight DSP blocks. Four-corner
timing passed with worst setup and hold margins of +0.388 ns and
+0.009 ns. Overall Design Closure still reports 60 high-severity Design
Assistant findings across nine rules, the same counts as the previous fit.

Quartus programmed and verified the MT25QU128 boot flash. After a physical
power cycle, the board passed the JTAG RSA-2048 known-answer test without a
SOF download. External SPI at 15 MHz passed Startup, SHA-256, reads of all
24 PCRs, two chained PCR extensions, GetRandom and AES-256-CFB encryption
and decryption including 1,024-byte payloads. The
[cold-boot record](cold_boot_evidence.json) identifies the tested source,
SOF and JIC and includes the JTAG trace and SPI results.

## Previous measured fit

Quartus Prime Pro 26.1 placed and routed the engineering profile from
`7ddde59` for the physical DE25. It uses **31,815 of 46,800 ALMs (68%)**,
44,680 dedicated registers, 33 of 358 RAM blocks, 8 of 376 DSP blocks and
one PLL. This leaves 14,985 ALMs available. The 50 MHz core has 1.667 ns
of setup margin. Across all four timing corners, the worst setup, hold,
recovery and removal margins were +0.385, +0.012, +2.546 and +0.047 ns.
The SPI timing audit passed. Directed TimeQuest checks found zero unconstrained
clock, input or output path counts and no ignored timing exceptions.

RSA-2048 retains 64 32-bit limbs for the operand, exponent and modulus. The
Montgomery engine uses RAM-backed operands and a pipelined multiply instead
of full-width register arithmetic. Key generation checks prime bounds as
each limb arrives. Synchronous block RAM holds all 1,024 AES payload bytes.
In isolated Quartus synthesis, the packet subsystem fell from 10,790 to
3,409 estimated ALMs and from 13,317 to 5,117 registers. AES advertises
data availability after the complete response reaches the SPI FIFO.

The physical entropy source runs while the DRBG collects its seed or reseed.
The design retains the eight-cycle oscillator warm-up, the original health
thresholds and sticky source faults. The asynchronous raw input to the first
sampler flip-flop is excluded from synchronous setup analysis. The sampler
interstage and both reset pins remain timed. Quartus still emits design-rule
diagnostics for clock crossings, reset and I/O paths, and the intentional
ring oscillators. The build and hardware checks cover the engineering image;
entropy qualification and TPM conformance require separate evidence.

## Previous physical results

The programmed SOF SHA-256 was
`32c5ff434007cbae81dd20690c14ff76736ebb69223a7974b90fce1c6e32a771`.
The known-answer test matched both full 2,048-bit results and confirmed
destruction. A second test used the board RNG to generate a fresh RSA key,
ran a public/private round trip, and cleared the slot. The JTAG test run
took 71 seconds for this draw.

At both **100 kHz and 15 MHz SPI**, the board passed Startup, SHA-256,
three pages covering all 24 SHA-256 PCRs, and GetRandom. AES-256 CFB
matched the two-block NIST vector and the independent 1,024-byte packet
oracle in both directions. The large packet test checked the full
1,063-byte response, including the returned IV and authorization fields.
After one reset and Startup, 1,026 consecutive GetRandom requests returned
distinct, nonzero 32-byte blocks across the configured reseed interval.
Live AES generation also passed after 180 seconds of idle time.
The [machine-readable record](evidence.json) identifies the exact SOF,
per-clock timing margins, physical test results and raw report hashes.

## Build and load

From the repository root in PowerShell, with the Agilex 5 Quartus Prime Pro
26.1 license configured, choose a **new** output directory. Short paths help
avoid Windows path-length limits.

```powershell
$test = (Resolve-Path 'Testing/Hardware/PhaseTwo').Path
$bin = 'C:/altera_pro/26.1/quartus/bin64'
$out = 'build/p2-de25'
python "$test/build_image.py" $out
if ($LASTEXITCODE) { throw 'Image preparation failed' }
Push-Location "$out/Project/DE25"
try {
    & "$bin/quartus_sh.exe" --flow compile de25_soc_top
    if ($LASTEXITCODE) { throw 'Quartus compilation failed' }
    & "$bin/quartus_sta.exe" -t ../verify_spi_timing.tcl DE25
    if ($LASTEXITCODE) { throw 'Board timing audit failed' }
    $sof = (Resolve-Path output_files/de25_soc_top.sof).Path
} finally { Pop-Location }
& "$test/Test-Board.ps1" -Mode kat -ProgramSof $sof
```

The programming runner identifies the local USB cable, device ID and 15 MHz
JTAG rate, takes the shared board mutex and programs SRAM. The image starts
idle. A reset or new configuration invalidates protected slots. Cooling stays
under the Terasic board controller.

## Exercise the hardware

1. **RSA known answers.** The `kat` invocation above submits public candidate
   and witness words to the real key generator. The controller compares all
   64 output words for each of two independent modular exponentiation
   vectors, checks completion and waits for slot destruction. Python derives
   the expected results from the repository's verified fixture.
2. **TPM commands over SPI.** Supply the dedicated FT232H serial and the
   programmed SOF. Each run records the SOF hash in a new JSON report.
3. **AES over SPI.** The AES run acquires a slot holding the public NIST
   AES-256 CFB fixture. It checks encryption, decryption, returned IVs and
   response framing, then encrypts and decrypts a 1,024-byte payload before
   releasing the slot.
4. **Live key generation.** `live-aes` takes its key material from the board
   RNG. `live-rsa` runs generation followed by a public/private round trip
   of a 64-word representative. RNG health, completion errors and the
   generation deadline can affect these tests. An individual success is
   functional evidence, not an entropy assessment.

```powershell
python "$test/test_spi.py" --serial FTA6H280 --sof $sof --output "$out/spi.json"
python "$test/test_spi.py" --serial FTA6H280 --sof $sof --aes-kat --output "$out/aes.json"
python "$test/test_spi.py" --serial FTA6H280 --sof $sof --live-aes --output "$out/live-aes.json"
python "$test/test_spi.py" --serial FTA6H280 --sof $sof --live-rsa --output "$out/live-rsa.json"
python "$test/test_spi.py" --serial FTA6H280 --sof $sof --reseed-run --output "$out/reseed.json"
```

The engineering JTAG interface reports test progress, completion status and
slot validity. Private key words have no JTAG or SPI readback port. Directed
RSA draws feed only the key-generation requester during a fixture test. The
ordinary GetRandom command uses the board RNG.

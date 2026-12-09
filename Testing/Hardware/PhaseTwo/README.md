# Phase Two on the DE25

This directory builds an engineering image for the DE25 Standard RevD
(A5ED013BB32AE4SCS). It includes the existing SPI command path, cooling
controller, SHA/PCR, RNG, AES-256 CFB, protected key generation and RSA-2048.
The test controller supplies the internal key-generation and RSA request
handshakes. Standard TPM object creation, authorization and RSA commands
remain Phase Three work.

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
2. **TPM commands over SPI.** Use the dedicated FT232H serial and the SHA-256
   of the same programmed image. Each run creates a new JSON report.
3. **AES over SPI.** The AES run acquires a slot holding the public NIST
   AES-256 CFB fixture. It checks encryption, decryption, returned IVs and
   response framing before releasing the slot.
4. **Live key generation.** `live-aes` takes its key material from the board
   RNG. `live-rsa` runs generation followed by a public/private round trip
   of a 64-word representative. RNG health, completion errors and the
   generation deadline can affect these tests. An individual success is
   functional evidence, not an entropy assessment.

```powershell
python "$test/test_spi.py" --serial FTA6H280 --sof $sof --output "$out/spi.json"
python "$test/test_spi.py" --serial FTA6H280 --sof $sof --aes-kat --output "$out/aes.json"
& "$test/Test-Board.ps1" -Mode live-aes
& "$test/Test-Board.ps1" -Mode live-rsa
```

The engineering JTAG interface reports test progress, completion status and
slot validity. Private key words have no JTAG or SPI readback port. Directed
RSA draws feed only the key-generation requester during a fixture test. The
ordinary GetRandom command uses the board RNG.

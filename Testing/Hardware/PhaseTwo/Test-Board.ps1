param(
    [Parameter(Mandatory)][ValidateSet('kat','live-aes','live-rsa','aes-open','aes-close')][string]$Mode,
    [string]$ProgramSof,
    [string]$QuartusBin = 'C:/altera_pro/26.1/quartus/bin64'
)
$ErrorActionPreference = 'Stop'
$mutex = [Threading.Mutex]::new($false, 'Local\CodexDE25Hardware')
$held = $false
try {
    try { $held = $mutex.WaitOne(0) }
    catch [Threading.AbandonedMutexException] { $held = $true }
    if (!$held) { throw 'DE25 is in use by another board session' }
    $chain = & "$QuartusBin/jtagconfig.exe"
    $cables = @($chain | Where-Object { $_ -match '^\d+\) DE25-Standard \[USB-\d+\]$' })
    if ($LASTEXITCODE -ne 0 -or $cables.Count -ne 1) { throw 'Could not identify exactly one local DE25' }
    $entry = [array]::IndexOf($chain,$cables[0])
    if ($chain[$entry+1] -notmatch '^\s*4364C0DD\s') { throw 'Unexpected DE25 JTAG device' }
    $cable = $cables[0] -replace '^\d+\) ', ''
    $clock = & "$QuartusBin/jtagconfig.exe" --getparam $cable JtagClock
    $rates = @($clock | Where-Object { $_ -match '^\s*(?:JtagClock\s*[:=]\s*)?\d+M\s*$' })
    if ($LASTEXITCODE -ne 0 -or $rates.Count -ne 1 -or
        $rates[0] -notmatch '^\s*(?:JtagClock\s*[:=]\s*)?15M\s*$') {
        throw "The phase-two test image requires a 15 MHz JTAG clock on $cable"
    }
    if ($ProgramSof) {
        $image = (Resolve-Path -LiteralPath $ProgramSof).Path
        if ([IO.Path]::GetExtension($image) -ne '.sof') { throw 'Expected a volatile SRAM image (.sof)' }
        Get-FileHash -LiteralPath $image | Format-List
        & "$QuartusBin/quartus_pgm.exe" -c $cable -m jtag -o "p;$image@1"
        if ($LASTEXITCODE -ne 0) { throw 'Volatile JTAG programming failed' }
    }
    & "$QuartusBin/quartus_stp.exe" -t "$PSScriptRoot/run_board.tcl" $Mode
    if ($LASTEXITCODE -ne 0) { throw "Board test failed ($Mode)" }
} finally {
    if ($held) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}

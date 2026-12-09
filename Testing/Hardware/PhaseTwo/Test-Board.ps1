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
    if ($ProgramSof) {
        $image = (Resolve-Path -LiteralPath $ProgramSof).Path
        if ([IO.Path]::GetExtension($image) -ne '.sof') { throw 'Expected a volatile SRAM image (.sof)' }
        $chain = & "$QuartusBin/jtagconfig.exe"
        $cables = @($chain | Where-Object { $_ -match '^\d+\) DE25-Standard \[USB-\d+\]$' })
        if ($LASTEXITCODE -ne 0 -or $cables.Count -ne 1) { throw 'Could not identify exactly one local DE25' }
        $entry = [array]::IndexOf($chain,$cables[0])
        if ($chain[$entry+1] -notmatch '^\s*4364C0DD\s') { throw 'Unexpected DE25 JTAG device' }
        $cable = $cables[0] -replace '^\d+\) ', ''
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

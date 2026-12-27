# One PowerShell process for a whole scenario. scene.ps1 still owns session
# validation, exclusive locks, receipts, input and owner-checked shutdown.
param([Parameter(Mandatory)][string]$Session)
$ErrorActionPreference = 'Stop'
[Console]::InputEncoding = [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$driver = Join-Path $PSScriptRoot 'scene.ps1'
$opened = $false
try {
    while ($null -ne ($line = [Console]::ReadLine())) {
        $request = $line | ConvertFrom-Json
        $options = @{Session=$Session;StopGraceSeconds=8}
        foreach ($p in $request.PSObject.Properties) {
            if ($p.Name -notin @('command','scene','preset','language','x','y','toX','toY','duration','button',
                                'phase','action','key','name','noCapture','clipSeconds','timeout')) {
                throw "Unexpected scene option: $($p.Name)"
            }
            $options[$p.Name] = $p.Value
        }
        if (($options.command -eq 'start') -eq $opened) { throw 'Expected one start per sequence.' }
        $reply = (& $driver @options | Out-String).Trim()
        $value = $reply | ConvertFrom-Json
        if ($options.command -eq 'start') { $opened = $value.ok -eq $true }
        if ($options.command -eq 'stop') { $opened = $false }
        [Console]::WriteLine(($value | ConvertTo-Json -Compress -Depth 30))
        if (-not $value.ok -or -not $opened) { break }
    }
} finally {
    # Never repeat a game action, even if its answer was lost.
    if ($opened) { & $driver stop -Session $Session -StopGraceSeconds 8 | Out-Null }
}

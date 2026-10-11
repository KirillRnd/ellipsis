param([Parameter(Mandatory)][string]$Directory)
$ErrorActionPreference = 'Stop'
$qaProcessStarted = $false
try {
    $config = Get-Content -LiteralPath (Join-Path $Directory 'launch.json') -Raw | ConvertFrom-Json
    if (Test-Path -LiteralPath (Join-Path $Directory 'cancel_start')) { exit 1 }
    $launch = [Diagnostics.ProcessStartInfo]::new()
    $launch.FileName = $config.engine
    $launch.Arguments = $config.arguments
    $launch.WorkingDirectory = $config.repo
    $launch.UseShellExecute = $false
    $launch.CreateNoWindow = $true
    $launch.RedirectStandardOutput = $true
    $launch.RedirectStandardError = $true
    $launch.EnvironmentVariables['APPDATA'] = Join-Path $Directory 'profile'
    $launch.EnvironmentVariables['LOCALAPPDATA'] = Join-Path $Directory 'profile'
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $launch
    [void]$process.Start()
    $qaProcessStarted = $true
    $metadata = @{pid=$process.Id;engine=$config.engine;start_ticks=$process.StartTime.ToUniversalTime().Ticks.ToString();directory=$Directory;main_menu=$config.main_menu}
    $metadata | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Directory 'process.json.tmp') -Encoding utf8
    Move-Item -LiteralPath (Join-Path $Directory 'process.json.tmp') -Destination (Join-Path $Directory 'process.json')
    if (Test-Path -LiteralPath (Join-Path $Directory 'cancel_start')) { $process.Kill() }
    $outFile = [IO.File]::Create((Join-Path $Directory 'stdout.log'))
    $errFile = [IO.File]::Create((Join-Path $Directory 'stderr.log'))
    $outCopy = $process.StandardOutput.BaseStream.CopyToAsync($outFile)
    $errCopy = $process.StandardError.BaseStream.CopyToAsync($errFile)
    $process.WaitForExit()
    $outCopy.GetAwaiter().GetResult()
    $errCopy.GetAwaiter().GetResult()
    $outFile.Dispose(); $errFile.Dispose()
    @{exit_code=$process.ExitCode;pid=$process.Id} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Directory 'exit.json') -Encoding utf8
} catch {
    $qaHostFailure = $_
    if ($qaProcessStarted -and -not $process.HasExited) { $process.Kill() }
    $qaHostFailure | Out-String | Set-Content -LiteralPath (Join-Path $Directory 'host_error.log')
    exit 1
}

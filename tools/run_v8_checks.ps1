param(
    [ValidateSet('smoke', 'performance', 'visual')][string]$Suite = 'smoke',
    [string]$Filter = '*',
    [int]$TimeoutSeconds = 180
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$enginePath = Join-Path $repoRoot 'Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe'
$projectPath = Join-Path $repoRoot 'godot'
$runPath = Join-Path $repoRoot ('build/v8_checks/' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '_' + $Suite)
New-Item -ItemType Directory -Force -Path $runPath | Out-Null
if (-not (Test-Path -LiteralPath $enginePath)) { throw "Godot not found: $enginePath" }

$pattern = switch ($Suite) {
    'smoke' { '*_smoke.gd' }
    'performance' { '*_benchmark.gd' }
    'visual' { '*_visual_capture.gd' }
}
$tests = @(Get-ChildItem -LiteralPath (Join-Path $projectPath 'tests') -Filter $pattern |
    Where-Object { $_.BaseName -like $Filter } | Sort-Object Name)
if ($tests.Count -eq 0) { throw "No $Suite tests match '$Filter'." }
$results = @()
foreach ($test in $tests) {
    $profilePath = Join-Path $runPath ($test.BaseName + '_profile')
    New-Item -ItemType Directory -Force -Path $profilePath | Out-Null
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $enginePath
    $start.WorkingDirectory = $repoRoot
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.EnvironmentVariables['APPDATA'] = $profilePath
    $start.EnvironmentVariables['LOCALAPPDATA'] = $profilePath
    $mode = if ($Suite -eq 'visual') { '--windowed --resolution 1280x720' } else { '--headless' }
    # Only use a fixed clock for tests that declare it in their invocation.
    # Mixer tests need real time.
    if ($Suite -eq 'smoke') {
        $header = Get-Content -LiteralPath $test.FullName -Encoding UTF8 -TotalCount 6
        if (($header -join " ") -match '(?:^|\s)--fixed-fps\s+(\d+)\b') {
            $mode += " --fixed-fps $($Matches[1])"
        }
    }
    $start.Arguments = "$mode --path `"$projectPath`" --script res://tests/$($test.Name)"
    if ($Suite -eq 'performance' -and $test.BaseName -eq 'resonance_performance_benchmark') {
        $start.Arguments += ' -- --exhaustive'
    }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $watch = [Diagnostics.Stopwatch]::StartNew()
    [void]$process.Start()
    $stdout = $process.StandardOutput.ReadToEndAsync()
    $stderr = $process.StandardError.ReadToEndAsync()
    $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
    if ($timedOut) { $process.Kill(); $process.WaitForExit() }
    $log = $stdout.GetAwaiter().GetResult() + $stderr.GetAwaiter().GetResult()
    $watch.Stop()
    $logPath = Join-Path $runPath ($test.BaseName + '.log')
    [IO.File]::WriteAllText($logPath, $log, [Text.UTF8Encoding]::new($false))
    $errors = $log -match '(?m)^(SCRIPT ERROR|ERROR):|ObjectDB instances (were )?leaked|resources still in use at exit|Orphan StringName'
    $passed = -not $timedOut -and $process.ExitCode -eq 0 -and -not $errors
    $results += [pscustomobject]@{
        test = $test.Name; passed = $passed; exit_code = $process.ExitCode
        timeout = $timedOut; seconds = [math]::Round($watch.Elapsed.TotalSeconds, 3)
        log = $logPath; profile = $profilePath
    }
    $process.Dispose()
    Write-Host "$(if ($passed) {'PASS'} else {'FAIL'}) $($test.Name) ($($results[-1].seconds)s)"
    # Retain each isolated profile and log, including failed runs, for diagnosis.
    $results | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $runPath 'results.json') -Encoding utf8
}
Write-Host "Results: $runPath"
if (@($results | Where-Object { -not $_.passed }).Count -gt 0) { exit 1 }

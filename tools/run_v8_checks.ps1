param(
    [ValidateSet('smoke', 'performance', 'visual')][string]$Suite = 'smoke',
    [string]$Filter = '*',
    [ValidateRange(1,86400)][int]$TimeoutSeconds = 180,
    # Exact headless script names (without .gd). Also accepts tests without a _smoke suffix.
    [string]$NamedTests,
    [ValidatePattern('^[a-zA-Z0-9_/-]+(,[a-zA-Z0-9_/-]+)*$')][string]$VioletRooms
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$enginePath = Join-Path $repoRoot 'Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe'
$projectPath = Join-Path $repoRoot 'godot'
$runPath = Join-Path $repoRoot ('build/v8_checks/' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '_' + $Suite)
if (-not (Test-Path -LiteralPath $enginePath)) { throw "Godot not found: $enginePath" }

$pattern = switch ($Suite) {
    'smoke' { '*_smoke.gd' }
    'performance' { '*_benchmark.gd' }
    'visual' { '*_visual_capture.gd' }
}
$named = $PSBoundParameters.ContainsKey('NamedTests')
$testDir = Join-Path $projectPath 'tests'
if ($named) {
    if ($Suite -ne 'smoke' -or $Filter -ne '*') { throw 'NamedTests cannot be combined with a suite or filter.' }
    $tests = @(
        foreach ($name in ($NamedTests.Split(',') | Select-Object -Unique)) {
            if ($name -cnotmatch '^[a-zA-Z0-9_]+$' -or $name -match '_(benchmark|visual_capture)$') {
                throw "Not a headless test name: $name"
            }
            Get-Item -LiteralPath (Join-Path $testDir "$name.gd") -ErrorAction Stop
        }
    )
} else {
    $tests = @(Get-ChildItem -LiteralPath $testDir -Filter $pattern |
        Where-Object { $_.BaseName -like $Filter } | Sort-Object Name)
}
if ($tests.Count -eq 0) { throw "No $Suite tests match '$Filter'." }
if ($VioletRooms -and $tests.BaseName -notcontains 'violet_presets') { throw 'VioletRooms requires violet_presets.' }
New-Item -ItemType Directory -Path $runPath | Out-Null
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
        } elseif ($named -and ($test.BaseName -like '*_journey' -or $test.BaseName -in @('prologue_voyage_first','prologue_voyage_fields','prologue_voyage_route','chapter_handoff','violet_interface','chapter_through','last_road','lilac_palace','path_bench'))) {
            # These routes use frame counts. The clock is specified in the walkthrough, not the header.
            $mode += " --fixed-fps 30"
        }
    }
    $start.Arguments = "$mode --path `"$projectPath`" --script res://tests/$($test.Name)"
    if ($VioletRooms -and $test.BaseName -eq 'violet_presets') {
        $start.Arguments += " -- --rooms=$VioletRooms"
    }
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
    $fault = '(?m)^(SCRIPT ERROR|ERROR):|ObjectDB instances (were )?leaked|resources still in use at exit|Orphan StringName'
    if ($named) { $fault += '|^\s+(SCRIPT ERROR|ERROR):|\b[1-9][0-9]* (failures?|failed)\b' }
    $errors = $log -match $fault
    $passed = -not $timedOut -and $process.ExitCode -eq 0 -and -not $errors
    $results += [pscustomobject]@{
        test = $test.Name; passed = $passed; exit_code = $process.ExitCode
        timeout = $timedOut; seconds = [math]::Round($watch.Elapsed.TotalSeconds, 3)
        log = $logPath; profile = $profilePath; mode = $mode; arguments = $start.Arguments
    }
    $process.Dispose()
    $count = if ($named -and $log -match '(\d+) checks\b') { ", $($Matches[1]) checks" } else { '' }
    Write-Host "$(if ($passed) {'PASS'} else {'FAIL'}) $($test.Name) ($($results[-1].seconds)s$count)"
    # Retain each isolated profile and log, including failed runs, for diagnosis.
    $json = if ($named) { ConvertTo-Json -InputObject $results -Depth 5 } else { $results | ConvertTo-Json -Depth 5 }
    Set-Content -LiteralPath (Join-Path $runPath 'results.json') -Value $json -Encoding utf8
    if ($named -and -not $passed) {
        if ($timedOut) { Write-Host "Timeout after $TimeoutSeconds s" }
        $lines = $log -split '\r?\n'
        $startLine = 0
        while ($startLine -lt $lines.Count -and $lines[$startLine] -notmatch $fault) { $startLine++ }
        if ($startLine -eq $lines.Count) { $startLine = [Math]::Max(0, $lines.Count - 6) }
        for ($i = $startLine; $i -lt [Math]::Min($lines.Count, $startLine + 7); $i++) {
            Write-Host $lines[$i].Substring(0, [Math]::Min(250, $lines[$i].Length))
        }
        Write-Host "Log: $logPath"
        Write-Host "Not run: $($tests.Count - $results.Count)"
        break
    }
}
Write-Host "Results: $runPath"
if (@($results | Where-Object { -not $_.passed }).Count -gt 0) { exit 1 }

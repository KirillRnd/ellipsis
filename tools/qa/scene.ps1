[CmdletBinding()]
param(
    [Parameter(Position=0)][string]$Command = 'help',
    [string]$Scene = '1.1', [ValidateSet('ru','en')][string]$Language = 'ru',
    [ValidateSet('entry','interactive')][string]$Preset = 'entry',
    [string]$Session = '', [string]$Name = '', [string]$RequestId = '',
    [double]$X = -1, [double]$Y = -1, [double]$ToX = -1, [double]$ToY = -1,
    [ValidateSet('left','right')][string]$Button = 'left',
    [string]$Key = '', [string]$Action = '',
    [ValidateSet('tap','down','up','hold')][string]$Phase = 'tap',
    [double]$Duration = 0.2, [double]$Timeout = 30,
    [string]$Engine = '', [switch]$MainMenu,
    [ValidateSet('gl_compatibility','forward_plus')][string]$Renderer = 'gl_compatibility',
    [string]$Resolution = '1280x720',
    [switch]$NoCapture, [ValidateRange(0,8)][double]$ClipSeconds = 0,
    [ValidateRange(2,12)][int]$StopGraceSeconds = 2
)
$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$sessions = Join-Path $PSScriptRoot 'sessions'
$version = 'qa-entry-3'
$resolutions = @('960x540','1280x720','1600x900','1280x800','1024x768','1920x1080')
$ids = @('1.1','1.2','1.3','1.4','2.1','2.2','2.3','3.1','3.2','3.3','4.1','4.2','4.3','4.4')
$qaLaunchLock = $null
function Write-Json($Path, $Value) {
    $json = ConvertTo-Json -InputObject $Value -Depth 30
    [IO.File]::WriteAllText("$Path.tmp", $json, [Text.UTF8Encoding]::new($false))
    [IO.File]::Move("$Path.tmp", $Path)
}
function Read-Json($Path) { Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json }
function Show-Json($Value) { ConvertTo-Json -InputObject $Value -Depth 30 }
function Owned-Process($Metadata) {
    $candidate = Get-Process -Id $Metadata.pid -ErrorAction SilentlyContinue
    if ($null -eq $candidate) { return $null }
    if ($candidate.StartTime.ToUniversalTime().Ticks.ToString() -ne [string]$Metadata.start_ticks) {
        throw 'PID belongs to another process; session is stale. No process touched.'
    }
    if ($candidate.Path -ne $Metadata.engine) { throw 'Process identity mismatch. No process touched.' }
    return $candidate
}
function Wait-Reply($Path, $Metadata, $Seconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $Seconds) {
        if (Test-Path -LiteralPath $Path) { return Read-Json $Path }
        $running = Owned-Process $Metadata
        if ($null -eq $running -or $running.HasExited) { throw "Godot exited before reply. See $($Metadata.directory)/stdout.log, stderr.log and engine.log." }
        Start-Sleep -Milliseconds 50
    }
    if (Test-Path -LiteralPath $Path) { return Read-Json $Path }
    throw "Timeout waiting for $Path. Request is NOT retried. Use reply -RequestId <same ID> or status; stop ends only this session."
}
try {
    if ([Array]::IndexOf($resolutions, $Resolution) -lt 0) { throw "Unsupported -Resolution. Choose $($resolutions -join ', ')." }
    if ($PSBoundParameters.ContainsKey('Resolution') -and $Command -ne 'start') { throw 'Set -Resolution when starting the session.' }
    if ($Command -in @('help','list','start','goto')) {
        $ids += 'lab'
        $ids += @('voyage:home','voyage:table','voyage:camp','voyage:a1','voyage:boom','voyage:ship',
            'voyage:a2','voyage:third','voyage:winch','voyage:a3','voyage:pair','voyage:oath','voyage:duel',
            'voyage:legacy','voyage:map','voyage:solo','voyage:flight')
        $chapterData = Join-Path $repo 'godot/chapter/data.json'
        if (Test-Path -LiteralPath $chapterData) {
            $ids += (Get-Content -LiteralPath $chapterData -Raw -Encoding UTF8 | ConvertFrom-Json).rooms.PSObject.Properties.Name
        }
        $violetData = Join-Path $repo 'godot/chapter/r26.json'
        if (Test-Path -LiteralPath $violetData) {
            $screens = (Get-Content -LiteralPath $violetData -Raw -Encoding UTF8 | ConvertFrom-Json).screens
            foreach ($screen in $screens.PSObject.Properties) {
                if ($screen.Value.disc -eq 0 -or $screen.Name -in @('beacon','z18','z19')) {
                    $ids += 'r26:' + $screen.Name
                }
            }
            $ids += 'r26:z12-return'
        }
    }
    if ($Command -in @('help','list')) {
        Show-Json @{version=$version; resolutions=$resolutions; pointer_space=@(1280,720); capture=@{format='JPEG';extension='.jpg';quality=0.85;viewport=@(1280,720);png_duplicate=$false}; scenes=$ids; presets=@{entry='Prologue with prerequisites or chapter room with opening dialogue and no seeded outcomes';interactive='Dismiss prologue introduction by Enter or open chapter room without automatic dialogue'}; commands=@('start','goto','click','hover','drag','key','action','wait','capture','status','checkpoint','restore','reply','stop','measure'); measurement='measure -Name <name> -Duration 0.5..30; actual frame_post_draw wall intervals, optional field CPU timers; captures occur outside the measured interval'; renderers=@('gl_compatibility','forward_plus'); checkpoint='durable_game_save_resume; not a live wave/combat snapshot'; runbook='docs/v8/qa/DIRECT_SCENE_ENTRY.md'}
        return
    }
    if ($Command -notin @('start','goto','click','hover','drag','key','action','wait','capture','status','checkpoint','restore','reply','stop','measure')) { throw 'Unknown command. Use help.' }
    if ($Timeout -le 0 -or $Timeout -gt 120) { throw 'Timeout must be >0 and <=120 seconds.' }
    if ($ClipSeconds -gt 0 -and ($ClipSeconds -lt 0.25 -or $Command -notin @('click','hover','drag','key','action','wait'))) {
        throw 'ClipSeconds requires 0.25..8 seconds on an input or wait command.'
    }
    if ($Duration -lt 0 -or $Duration -gt 30) { throw 'Duration must be 0..30 seconds.' }
    if ($Command -in @('start','goto') -and $Scene -cnotin $ids) { throw "Unknown scene '$Scene'. Use list." }
    if ($Command -in @('checkpoint','restore','measure') -and $Name -notmatch '^[A-Za-z0-9_-]{1,48}$') { throw 'Checkpoint/measurement name: letters/digits/_/- only, 1..48 characters.' }
    if ($Command -in @('click','hover','drag') -and ($X -lt 0 -or $X -ge 1280 -or $Y -lt 0 -or $Y -ge 720)) { throw 'X/Y must be inside viewport 1280x720.' }
    if ($Command -eq 'drag' -and ($ToX -lt 0 -or $ToX -ge 1280 -or $ToY -lt 0 -or $ToY -ge 720)) { throw 'ToX/ToY must be inside viewport.' }
    if ($Command -eq 'key' -and [string]::IsNullOrWhiteSpace($Key)) { throw 'Specify -Key, e.g. Enter, E, W or Escape.' }
    if ($Command -eq 'action' -and [string]::IsNullOrWhiteSpace($Action)) { throw 'Specify -Action, e.g. move_up.' }
    if ($Command -eq 'start') {
        New-Item -ItemType Directory -Path $sessions -Force | Out-Null
        $qaLaunchLock = [IO.File]::Open((Join-Path $sessions 'launch.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        $foreign = @(Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'Godot*' })
        if ($foreign.Count -gt 0) { throw "Godot already running (PID $($foreign.ProcessId -join ',')). Stop its owner session first; no process touched." }
        if ([string]::IsNullOrEmpty($Engine)) { $Engine = Join-Path $repo 'Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64.exe' }
        $Engine = [IO.Path]::GetFullPath($Engine)
        if (-not (Test-Path -LiteralPath $Engine -PathType Leaf) -or [IO.Path]::GetFileName($Engine) -ne 'Godot_v4.7-stable_win64.exe') { throw 'Engine must be the existing large Godot_v4.7-stable_win64.exe; console wrapper is not supported.' }
        if ([string]::IsNullOrEmpty($Session)) { $Session = 'qa_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + [Guid]::NewGuid().ToString('N').Substring(0,8) }
        if ($Session -notmatch '^[A-Za-z0-9_-]{1,80}$') { throw 'Session must be a name, not a path (letters/digits/_/- only).' }
        $dir = Join-Path $sessions $Session
        if (Test-Path -LiteralPath $dir) { throw 'Session already exists. Choose a new name; old results are retained.' }
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        foreach ($child in @('requests','responses','receipts','captures','checkpoints','profile','saves')) { New-Item -ItemType Directory -Path (Join-Path $dir $child) | Out-Null }
        Write-Json (Join-Path $dir 'config.json') @{version=$version;session=$Session;scene=$Scene;language=$Language;preset=$Preset;resolution=$Resolution;capture_ready=(-not $NoCapture)}
        $arguments = "--path `"$(Join-Path $repo 'godot')`" --windowed --resolution $Resolution --log-file `"$(Join-Path $dir 'engine.log')`""
        if (-not $MainMenu) { $arguments += " --rendering-method $Renderer --script res://scripts/qa/ChapterSceneEntry.gd -- --qa-session `"$dir`"" }
        # A helper retains redirected streams for the entire session, after this CLI returns.
        $helperPath = Join-Path $PSScriptRoot 'host.ps1'
        $hostExe = (Get-Process -Id $PID).Path
        # Arguments go in a JSON launch file to avoid quoting a command inside a command.
        Write-Json (Join-Path $dir 'launch.json') @{engine=$Engine;arguments=$arguments;repo=$repo;main_menu=[bool]$MainMenu}
        $helper = Start-Process -FilePath $hostExe -ArgumentList @('-NoProfile','-File',"`"$helperPath`"",'-Directory',"`"$dir`"") -WindowStyle Hidden -PassThru
        $watch = [Diagnostics.Stopwatch]::StartNew()
        while (-not (Test-Path -LiteralPath (Join-Path $dir 'process.json'))) {
            if ($helper.HasExited) { throw "Host exited. See $dir/host_error.log." }
            if ($watch.Elapsed.TotalSeconds -gt $Timeout) {
                [IO.File]::WriteAllText((Join-Path $dir 'cancel_start'), 'timeout')
                throw "Launch host timeout; cancellation recorded. Session retained at $dir."
            }
            Start-Sleep -Milliseconds 50
        }
        $metadata = Read-Json (Join-Path $dir 'process.json')
        if ($MainMenu) { Show-Json @{ok=$true;ready=$false;session=$Session;pid=$metadata.pid;mode='ordinary_main_menu';note='Process started without QA channel; this is not a captured ready reply. Stop uses verified owner PID';directory=$dir}; return }
        try { $reply = Wait-Reply (Join-Path $dir 'ready.json') $metadata ([Math]::Max(0.01,$Timeout-$watch.Elapsed.TotalSeconds)) }
        catch { $owned = Owned-Process $metadata; if ($null -ne $owned) { $owned.Kill(); $owned.WaitForExit(5000) | Out-Null }; throw }
        Show-Json $reply
        if (-not $reply.ok) { exit 1 }
        return
    }
    if ($Session -notmatch '^[A-Za-z0-9_-]{1,80}$') { throw 'Specify -Session <name returned by start>; paths are not accepted.' }
    $dir = Join-Path $sessions $Session
    $metadataPath = Join-Path $dir 'process.json'
    if (-not (Test-Path -LiteralPath $metadataPath)) { throw 'Unknown session; no files touched.' }
    $metadata = Read-Json $metadataPath
    if ($Command -eq 'reply') {
        if ($RequestId -notmatch '^[a-f0-9]{32}$') { throw 'reply requires -RequestId returned by the command.' }
        $responsePath = Join-Path $dir "responses/$RequestId.json"
        if (Test-Path -LiteralPath $responsePath) { Show-Json (Read-Json $responsePath); return }
        Show-Json @{ok=$false;id=$RequestId;state= $(if (Test-Path -LiteralPath (Join-Path $dir "receipts/$RequestId.json")) {'dispatched_no_reply_do_not_repeat'} else {'pending_or_not_submitted'});error='No response yet; action is never automatically retried'}
        return
    }
    $owned = Owned-Process $metadata
    if ($Command -eq 'stop' -and ($null -eq $owned -or $metadata.main_menu)) {
        if ($null -ne $owned) { $owned.Kill(); $owned.WaitForExit(5000) | Out-Null }
        Show-Json @{ok=$true;session=$Session;stopped=$true;already_exited=($null -eq $owned)}
        return
    }
    if ($null -eq $owned) { throw "Session has exited. Logs retained at $dir." }
    $lockPath = Join-Path $dir 'client.lock'
    $lock = $null
    # Read-only diagnostic status and emergency stop remain reachable during another wait.
    if ($Command -notin @('status','stop')) { $lock = [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None) }
    try {
        if ([string]::IsNullOrEmpty($RequestId)) { $RequestId = [Guid]::NewGuid().ToString('N') }
        if ($RequestId -notmatch '^[a-f0-9]{32}$') { throw 'RequestId must be a lowercase 32-digit UUID hex string.' }
        $requestPath = Join-Path $dir "requests/$RequestId.json"
        $responsePath = Join-Path $dir "responses/$RequestId.json"
        if (Test-Path -LiteralPath $requestPath) { throw 'Request ID already exists. Use reply to inspect it; no action resent.' }
        $request = @{id=$RequestId;command=$Command;scene=$Scene;preset=$Preset;x=$X;y=$Y;to_x=$ToX;to_y=$ToY;button=$Button;key=$Key;action=$Action;phase=$Phase;duration=$Duration;name=$Name;expires_unix=([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()/1000.0+$Timeout)}
        $request.capture_frame = (-not $NoCapture)
        $request.clip_seconds = $ClipSeconds
        Write-Json $requestPath $request
        Write-Verbose "RequestId=$RequestId"
        $replyTimeout = if ($Command -eq 'stop') { [Math]::Min($Timeout,[double]$StopGraceSeconds) } elseif ($Command -eq 'status') { [Math]::Min($Timeout,2.0) } else { $Timeout }
        try { $reply = Wait-Reply $responsePath $metadata $replyTimeout }
        catch {
            if ($Command -eq 'stop') {
                $owned = Owned-Process $metadata
                if ($null -ne $owned) { $owned.Kill(); if (-not $owned.WaitForExit(5000)) { throw 'Owned process did not exit after forced stop' } }
                Show-Json @{ok=$true;session=$Session;stopped=$true;forced=($null -ne $owned);id=$RequestId;capture=@{attempted=$false;fresh=$false;frame=''};note='Engine reply unavailable; verified owner process stopped. Outstanding input is never replayed.'}
                return
            }
            if ($Command -eq 'status') {
                $diagnosticPath = Join-Path $dir 'diagnostic.json'
                $diagnostic = if (Test-Path -LiteralPath $diagnosticPath) { Read-Json $diagnosticPath } else { $null }
                $running = Owned-Process $metadata
                Show-Json @{ok=$false;session=$Session;id=$RequestId;error='Diagnostic reply timed out; no input resent';process_running=($null -ne $running);last_engine_diagnostic=$diagnostic;diagnostic_is_cached=$true;capture=@{attempted=$false;fresh=$false;frame=''};directory=$dir}
                exit 1
            }
            throw "RequestId=$RequestId. $_"
        }
        if ($Command -eq 'stop') {
            $forced = $false
            if (-not $owned.WaitForExit(1000 * $StopGraceSeconds)) { $owned = Owned-Process $metadata; if ($null -ne $owned) { $owned.Kill(); if (-not $owned.WaitForExit(5000)) { throw 'Owned process did not exit after forced stop' }; $forced = $true } }
            $reply | Add-Member -NotePropertyName stopped -NotePropertyValue $true
            $reply | Add-Member -NotePropertyName forced -NotePropertyValue $forced
            if ($forced) { $reply.ok = $true }
        }
        Show-Json $reply
        if (-not $reply.ok) { exit 1 }
    } finally { if ($null -ne $lock) { $lock.Dispose() } }
} catch {
    Show-Json @{ok=$false;error=$_.Exception.Message;session=$Session;command=$Command}
    exit 1
} finally {
    if ($null -ne $qaLaunchLock) { $qaLaunchLock.Dispose() }
}

param([string]$Output = '')
$ErrorActionPreference = 'Stop'
$cli = Join-Path $PSScriptRoot 'scene.ps1'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
if (-not $Output) { $Output = Join-Path $root ('build/qa_entry_verify/' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff')) }
if (Test-Path -LiteralPath $Output) { throw 'Verification output already exists; select a new directory.' }
New-Item -ItemType Directory -Path $Output | Out-Null
$script:checks = @()
$script:trace = @()
$session = 'verify_' + [Guid]::NewGuid().ToString('N').Substring(0,12)
function Check($Value,$Label) {
    $script:checks += @{passed=[bool]$Value;label=$Label}
    if (-not $Value) { throw "Verification failed: $Label" }
}
function QA([string]$Cmd,[hashtable]$Options=@{}) {
    $text = (& $cli $Cmd -Session $session @Options) -join "`n"
    $reply = $text | ConvertFrom-Json
    $script:trace += @{command=$Cmd;args=$Options;reply=$reply}
    Check $reply.ok "command $Cmd succeeds"
    return $reply
}
function Shot($Reply,$Name) {
    Check (Test-Path -LiteralPath $Reply.status.frame) "fresh capture for $Name"
    $frameExtension = [IO.Path]::GetExtension($Reply.status.frame)
    Check ($frameExtension -eq '.jpg') "JPEG capture extension for $Name"
    Copy-Item -LiteralPath $Reply.status.frame -Destination (Join-Path $Output ($Name + $frameExtension))
}
function Finish-Talk($Reply) {
    for ($i=0; $i -lt 100 -and ($Reply.status.dialogue -or $Reply.status.tutorial); $i++) { $Reply = QA key @{Key='Enter'} }
    Check (-not $Reply.status.dialogue -and -not $Reply.status.tutorial) 'dialogue/tutorial finish through actual input'
    return $Reply
}
try {
    $r = QA start @{Scene='1.1';Timeout=30}
    Check ($r.status.scene -eq '1.1' -and $r.status.dialogue -and $r.status.preparation -eq 'ordinary_initial_entry') 'ordinary 1.1 entry retains opening dialogue'
    Shot $r '01_opening'
    $r = Finish-Talk $r
    $r = QA hover @{X=430;Y=382}
    Shot $r '01_table_hover'
    $r = QA click @{X=430;Y=382}
    Check ($r.status.scene -eq '1.2' -and $r.status.document -eq 'blueprint') 'table input opens actual 1.2 document'
    $r = Finish-Talk $r
    Shot $r '02_document'
    $card = $r.status.blueprint_cards[0].center
    $vertex = $r.status.blueprint_vertices[0]
    $r = QA drag @{X=$card[0];Y=$card[1];ToX=$vertex[0];ToY=$vertex[1]}
    Check ($r.status.layout.vertex_instance_ids[0] -eq 'prologue-cyan-babylon') 'drag prepares required vertex'
    Shot $r '02_ready'
    $r = QA click @{X=1238;Y=40}
    Check ($r.status.scene -eq '1.3') 'closing ready document enters 1.3'
    $r = Finish-Talk $r
    $r = QA checkpoint @{Name='before_cyan'}
    $r = QA click @{X=635;Y=385;Button='right'}
    Check ($r.status.placed_count -eq 1 -and $r.status.cyan_outcome -eq '') 'real RMB places unsolved Cyan'
    $r = QA click @{X=700;Y=580}
    $r = QA wait @{Duration=3}
    Check ($r.status.cyan_outcome -eq 'cyan_solved' -and $r.status.scene -eq '1.3' -and $r.status.dialogue) 'real wave reaches target, shows authored reaction'
    Shot $r '03_success'
    $r = QA checkpoint @{Name='after_cyan'}
    $r = Finish-Talk $r
    Check ($r.status.scene -eq '1.4' -and $r.status.controls_available) 'actual reaction leads to playable arena'
    Shot $r '04_playable'
    $before = $r.status.player_position[1]
    $r = QA action @{Action='move_up';Phase='hold';Duration=0.15}
    Check ($r.status.player_position[1] -lt $before) 'mapped action moves actual player'
    $r = QA key @{Key='W';Phase='down'}
    $r = QA wait @{Duration=0.1}
    $r = QA key @{Key='W';Phase='up'}
    Check ($r.status.player_position[1] -lt $before) 'key down/wait/up moves player'
    $r = QA restore @{Name='before_cyan'}
    Check ($r.status.scene -eq '1.3' -and $r.status.cyan_outcome -eq '') 'checkpoint restores unsolved own state'
    Shot $r '03_restored_before'
    $r = QA restore @{Name='after_cyan'}
    Check ($r.status.scene -eq '1.3' -and $r.status.cyan_outcome -eq 'cyan_solved' -and $r.status.dialogue) 'checkpoint restores actual accepted reaction'
    Shot $r '03_restored_after'
    $r = QA capture
    $id = $r.id
    $r = QA reply @{RequestId=$id}
    Check ($r.id -eq $id) 'reply returns stored response without dispatch'
    $all = @('1.1','1.2','1.3','1.4','2.1','2.2','2.3','3.1','3.2','3.3','4.1','4.2','4.3','4.4')
    foreach ($sceneId in $all) {
        $r = QA goto @{Scene=$sceneId}
        Check ($r.status.scene -eq $sceneId) "entry renders scene $sceneId"
        $expected = if ($sceneId -eq '1.1') {0} elseif ($sceneId -in @('1.2','1.3','1.4')) {1} elseif ($sceneId -in @('2.1','2.2','2.3')) {2} else {3}
        Check (@($r.status.equipped).Count -eq $expected) "inventory prerequisites for $sceneId"
        if ($sceneId -eq '1.3') { Check ($r.status.cyan_outcome -eq '') 'goto does not seed Cyan success' }
        if ($sceneId -eq '4.2') { Check (-not $r.status.arena_exit_open -and $r.status.player_health -eq 30) '4.2 begins unwon with intact player' }
        Shot $r ('entry_'+$sceneId.Replace('.','_'))
    }
    $r = QA goto @{Scene='1.3';Preset='interactive'}
    Check ($r.status.controls_available -and -not $r.status.dialogue -and $r.status.cyan_outcome -eq '') 'interactive preset dismisses only introduction'
    $r = QA key @{Key='E'}
    $r = QA click @{X=845;Y=365}
    $r = QA wait @{Duration=1.1}
    Check ($r.status.cyan_outcome -eq 'pry_bypass' -and $r.status.pry_bypasses -eq 1) 'real E+LMB alternative goes through game handlers'
    Shot $r '03_pry'
    $r = QA stop
    $session = 'verify_en_' + [Guid]::NewGuid().ToString('N').Substring(0,12)
    $r = QA start @{Scene='1.3';Language='en';Preset='interactive'}
    Check ($r.status.scene -eq '1.3' -and $r.status.language -eq 'en' -and @($r.status.equipped).Count -eq 1) 'direct EN 1.3 prepared start'
    Shot $r 'en_03_direct'
    $r = QA goto @{Scene='4.2'}
    Check ($r.status.scene -eq '4.2' -and @($r.status.equipped).Count -eq 3) 'late EN 4.2 prepared start'
    Shot $r 'en_42_direct'
    $r = QA stop
} finally {
    $script:trace | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath (Join-Path $Output 'trace.json') -Encoding utf8
    $script:checks | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $Output 'checks.json') -Encoding utf8
    & $cli stop -Session $session | Out-Null
}
Write-Output "PASS $($script:checks.Count) checks; evidence: $Output"

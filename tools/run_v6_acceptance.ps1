param(
	[switch]$IncludeVisualCaptures,
	[switch]$ExhaustivePerformance
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$godot = Join-Path $repoRoot "Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64_console.exe"
$project = Join-Path $repoRoot "godot"
$profileRoot = Join-Path $repoRoot ".godot_acceptance_profile"
$env:APPDATA = $profileRoot
$env:LOCALAPPDATA = $profileRoot

if (-not (Test-Path -LiteralPath $godot)) {
	throw "Godot console executable not found: $godot"
}

$headlessTests = @(
	"res://tests/v6_3_foundation_smoke.gd",
	"res://tests/adventure_arena_architecture_smoke.gd",
	"res://tests/adventure_vertical_slice_smoke.gd",
	"res://tests/arena_shared_resonance_smoke.gd",
	"res://tests/audio_assets_smoke.gd",
	"res://tests/audio_runtime_smoke.gd",
	"res://tests/crossbar_input_smoke.gd",
	"res://tests/developer_room_smoke.gd",
	"res://tests/input_bindings_smoke.gd",
	"res://tests/main_menu_smoke.gd",
	"res://tests/onboarding_hud_smoke.gd",
	"res://tests/progress_state_smoke.gd",
	"res://tests/prologue_assets_smoke.gd",
	"res://tests/scene_ui_contract_smoke.gd",
	"res://tests/settings_architecture_smoke.gd",
	"res://tests/prologue_four_rooms_smoke.gd",
	"res://tests/prologue_main_handoff_smoke.gd",
	"res://tests/wave_gap_consistency_smoke.gd"
)

function Invoke-GodotCheck([string[]]$Arguments, [string]$Label) {
	Write-Host "[v6.3] $Label"
	$output = & $godot @Arguments 2>&1 | Out-String
	Write-Host $output
	if ($LASTEXITCODE -ne 0) {
		throw "$Label failed with exit code $LASTEXITCODE"
	}
	$leakPatterns = @("ObjectDB instances (were )?leaked", "resources still in use at exit", "Orphan StringName")
	foreach ($pattern in $leakPatterns) {
		if ($output -match $pattern) {
			throw "$Label reported a shutdown leak matching: $pattern"
		}
	}
}

try {
	foreach ($test in $headlessTests) {
		Invoke-GodotCheck @("--headless", "--path", $project, "--script", $test) $test
	}
	$benchmarkArgs = @("--headless", "--path", $project, "--script", "res://tests/resonance_performance_benchmark.gd")
	if ($ExhaustivePerformance) {
		$benchmarkArgs += @("--", "--exhaustive")
	}
	Invoke-GodotCheck $benchmarkArgs "resonance performance budget"

	if ($IncludeVisualCaptures) {
		Invoke-GodotCheck @("--path", $project, "--script", "res://tests/adventure_visual_capture.gd") "Adventure GPU captures"
		Invoke-GodotCheck @("--path", $project, "--script", "res://tests/prologue_four_rooms_visual_capture.gd") "Prologue GPU captures"
	}
}
finally {
	$resolvedTarget = [IO.Path]::GetFullPath($profileRoot)
	if (-not $resolvedTarget.StartsWith($repoRoot + [IO.Path]::DirectorySeparatorChar)) {
		throw "Refusing to clean a directory outside the repository: $resolvedTarget"
	}
	if (Test-Path -LiteralPath $resolvedTarget) {
		Remove-Item -LiteralPath $resolvedTarget -Recurse -Force
	}
}

Write-Host "v6.3 acceptance: PASS"

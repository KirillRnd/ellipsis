# Regenerate the keyed, transparent parts used by TrialBoard.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root 'godot/assets/arena/mechanisms'
New-Item -ItemType Directory -Path $out -Force | Out-Null
$parts = @('bar_red','bar_blue','hatch','stone','ladder','vane','plate','wheel')
for ($n = 0; $n -lt $parts.Count; $n++) {
    $atlas = 1 + [Math]::Floor($n / 4)
    $source = Join-Path $root "production/chapter_one/stage_r4/arena/hardware$atlas.png"
    $x = ($n % 2) * 640
    $y = [Math]::Floor(($n % 4) / 2) * 640
    $target = Join-Path $out ($parts[$n] + '.png')
    magick $source -resize '1280x1280!' -crop "640x640+$x+$y" +repage `
        -alpha set -channel A -fx 'min(1,max(0,1.1-(g-max(r,b))*1.6))' +channel `
        -channel G -fx 'min(g,max(r,b)+0.02)' +channel `
        -background none -bordercolor none -border 1 -fuzz 4% -trim +repage `
        -resize '380x380>' -border 2 -depth 8 -strip "PNG32:$target"
    if ($LASTEXITCODE) {throw "Cannot key $target"}
}

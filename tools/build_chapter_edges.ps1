# Converts the generated outpaintings into matched pairs of PNG strips.
# The intact inner painting, its cutouts and all coordinates stay in the game.
[CmdletBinding()]
param([string[]]$Only)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$inDir = Join-Path $root 'production/chapter_one/stage_r4/wide'
$outDir = Join-Path $root 'godot/chapter/edges'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$rooms = (Get-Content -Encoding UTF8 -Raw -LiteralPath (Join-Path $root 'godot/chapter/data.json') | ConvertFrom-Json).rooms
$clean = @{
    bank='bank_aligned'; ferry='empty'; lev='lev_empty'
    song='song_empty'; court='court_empty'; river='river_empty'
    war='war_empty'; cat='cat_empty'; line='line_empty'
}
$variants = @('camp_after','song11','song12_pilot','song13','cat31','cat32','cat33')
$ids = @($rooms.PSObject.Properties.Name) + $variants
foreach ($id in $ids) {
    if ($Only -and ($Only -notcontains $id)) { continue }
    $room = $rooms.($id -replace '(\d+(_pilot)?|_after)$','')
    if ($id -notin $variants) { $room = $rooms.$id }
    if ($room.kind -eq 'arena') { continue }
    $name = if ($clean.ContainsKey($id)) { $clean[$id] } else { $id }
    $inputFile = Join-Path $inDir "$name.png"
    $output = Join-Path $outDir "$id.png"
    if (-not (Test-Path -LiteralPath $inputFile)) { throw "Missing $inputFile" }
    $ratio = $room.art[2] / $room.art[3]
    $sides = $ratio -lt (16/9)
    # 2px fully opaque past the join, followed by 14px of soft transition.
    if ($sides) {
        $size = [int][Math]::Ceiling((1280-720*$ratio)/2) + 16
        $slice = "$($size)x720"
        $near='West'; $far='East'; $join='+append'; $axis='i'
    } else {
        $size = [int][Math]::Ceiling((720-1280/$ratio)/2) + 16
        $slice = "1280x$size"
        $near='North'; $far='South'; $join='-append'; $axis='j'
    }
    $alpha = "min(1,max(0,(abs($axis+0.5-$size)-0.5)/14))"
    & magick $inputFile -resize '1280x720!' -alpha off '(' +clone -gravity $near -crop "$slice+0+0" +repage ')' '(' -clone 0 -gravity $far -crop "$slice+0+0" +repage ')' -delete 0 $join -alpha set -channel A -fx $alpha +channel -depth 8 -strip "PNG32:$output"
    if ($LASTEXITCODE -ne 0) { throw "ImageMagick failed on $id" }
    Write-Output "$id $slice"
}

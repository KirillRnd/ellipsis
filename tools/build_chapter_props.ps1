# Rebuild the scene sprites from the approved chroma-key sheets; never
# re-export the inventory atlas into the stage. Use the same lighting.
[CmdletBinding()]
param([string[]]$Only)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$art = Join-Path $root 'production/chapter_one/stage_r4'
$outDir = Join-Path $root 'godot/chapter/props'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$sets = @{}
$sets['bell'] = @('bell')
$sets['set1'] = @('zoom-01.01','zoom-01.02','zoom-02.01','zoom-02.02')
$sets['set2'] = @('zoom-03.01','zoom-03.02','zoom-03.03','zoom-04.01')
$sets['set3'] = @('zoom-04.02','zoom-05.01','zoom-05.02','zoom-06.01')
$sets['set4'] = @('zoom-06.02','zoom-06.03','zoom-07.01','zoom-07.02')
$sets['set5'] = @('zoom-08.01','zoom-08.02','zoom-08.03','zoom-09.02')
$sets['set6'] = @('zoom-09.03','zoom-10.01','zoom-10.02','saddle')
foreach ($sheet in ($sets.Keys | Sort-Object)) {
    if ($Only -and $sheet -notin $Only) { continue }
    $src = Join-Path $art "key/$sheet.png"
    $names = $sets[$sheet]
    $step = if ($names.Count -eq 1) { 1 } else { 2 }
    for ($i=0; $i -lt $names.Count; $i++) {
        $file = Join-Path $outDir ($names[$i]+'.png')
        # Moderate chroma provides edge antialiasing. Remove remaining green
        # spill on the soft fringe before reducing each sprite to runtime size.
        if ($step -gt 1) {
            $select = @('-resize','1280x1280!', '-crop', "640x640+$($i%2*640)+$([Math]::Floor($i/2)*640)",'+repage')
        } else { $select = @('-resize','640x640>') }
        & magick $src @select -alpha set -channel A -fx 'min(1,max(0,1.1-(g-max(r,b))*1.6))' +channel -channel G -fx 'min(g,max(r,b)+0.02)' +channel -background none -bordercolor none -border 1 -fuzz 4% -trim +repage -resize '380x380>' -border 2 -depth 8 -strip "PNG32:$file"
        if ($LASTEXITCODE -ne 0) { throw "Cannot extract $file" }
        & magick identify -format "%f %wx%h\n" $file
    }
}
foreach ($n in 1..4) {
    if ($Only -and "clear$n" -notin $Only) { continue }
    $crop = @('','352x280+624+224','642x242+592+14','847x420+220+255','360x340+1140+0')[$n]
    & magick (Join-Path $art "mechanism/clear$n.png") -resize 1500x1000! -crop $crop +repage -strip (Join-Path $outDir "clear$n.png")
    if ($LASTEXITCODE -ne 0) { throw "Cannot prepare cleared background $n" }
}

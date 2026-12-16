# Rebuild the remaining loose pickups from their real scene details.
# Inputs are preserved PNG files returned by the built-in generator.
$ErrorActionPreference = 'Stop'
$output = Join-Path $PSScriptRoot '../../../../godot/chapter/loose'
New-Item -ItemType Directory -Force -Path $output | Out-Null

function Export-LooseCutout($name, $sheet, $region) {
    $source = Join-Path $PSScriptRoot "$sheet.png"
    $dest = Join-Path $output "$name.png"
    $selection = if ($region) { @('-resize','1200x1200!', '-crop',$region,'+repage') }
    & magick $source @selection -alpha set -channel A -fx 'min(1,max(0,1.08-(g-max(r,b))*1.6))' +channel -channel G -fx 'min(g,max(r,b)+0.02)' +channel -bordercolor none -border 2 -fuzz '4%' -trim +repage -resize '220x150>' -border 2 -depth 8 -strip "PNG32:$dest"
    if ($LASTEXITCODE -ne 0) { throw "Cannot extract $name" }
}
function Export-LooseRepair($name, $sheet, $size, $mask) {
    # Hide the item and its shadow, feathering only a few pixels in the joint.
    $source = Join-Path $PSScriptRoot "$sheet.png"
    $dest = Join-Path $output "$name.png"
    & magick $source -resize "$size!" -blur 0x0.95 '(' -size $size xc:black -fill white -draw $mask -blur '0x3.0' ')' -alpha off -compose CopyOpacity -composite -depth 8 -strip "PNG32:$dest"
    if ($LASTEXITCODE -ne 0) { throw "Cannot prepare the surface under $name" }
}
Export-LooseCutout 'district.05' 'sheet' '420x280+390+135'
Export-LooseCutout 'cat.03' 'sheet' '410x207+249+817'
Export-LooseCutout 'cat.05' 'sheet' '365x220+662+777'
Export-LooseCutout 'stores.02' 'sales_key' ''
Export-LooseRepair 'district' 'districtcrop' '276x276' 'polygon 88,144 108,119 114,81 149,86 201,106 200,136 167,158 136,168 86,160'
Export-LooseRepair 'cat' 'cat_emptycrop' '600x300' 'polygon 125,123 319,134 328,110 388,106 497,119 552,165 539,202 123,196'
Export-LooseRepair 'cat32' 'cat32crop' '600x300' 'polygon 125,129 319,133 334,112 398,111 511,125 545,166 538,202 123,196'
Export-LooseRepair 'stores' 'sales_clean' '400x316' 'polygon 130,149 155,145 268,127 279,167 249,181 133,189'
Export-LooseCutout 'after.02' 'last_key' '1190x586+5+5'
Export-LooseCutout 'river.04' 'last_key' '1140x575+30+614'
# Keep the nail in the door jamb when the ring is removed.
& magick (Join-Path $output 'river.04.png') '(' -size 142x154 xc:black -fill white -draw 'circle 69,17 83,17 roundrectangle 62,21 77,54 6,5' -blur '0x0.6' ')' -alpha off -compose CopyOpacity -composite -depth 8 -strip ("PNG32:" + (Join-Path $output 'nail.png'))
if ($LASTEXITCODE -ne 0) { throw 'Cannot extract chalk support' }

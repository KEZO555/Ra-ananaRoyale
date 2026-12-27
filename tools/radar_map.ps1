# Draws the street map for the Unreal radar from public/map.json (centre) and data/map-city.json (the rest): source-assets/hud/radar_map.png, 8192 px,
# north up, a square of +-2720 m around game (-706, -769): unreal/scripts/city_frame.py. Used by unreal/scripts/game_rules.py.
Add-Type -AssemblyName System.Drawing
$m = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\public\map.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$o = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\data\map-city.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$bo = ([IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\data\city-border.json')) | ConvertFrom-Json).border
$m = @{ a = @($o.a) + @($m.a); b = @($o.b) + @($m.b); r = @($o.r) + @($m.r) }; $CX = -706.0; $CZ = -769.0; $HALF = 2720.0
$N = 8192; $k = $N / (2 * $HALF)
$b = New-Object Drawing.Bitmap $N, $N; $g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'
function Get-Points($p) { ,([Drawing.PointF[]]@($p | ForEach-Object { New-Object Drawing.PointF (($_[0] - $CX + $HALF) * $k), (($_[1] - $CZ + $HALF) * $k) })) }
function Get-Color($h) { [Drawing.ColorTranslator]::FromHtml($h) }
$g.Clear((Get-Color '#14160f'))      # outside the city: darker
$in = New-Object Drawing.SolidBrush (Get-Color '#23271f'); $g.FillPolygon($in, (Get-Points $bo))
$green = New-Object Drawing.SolidBrush (Get-Color '#3f5a30')
foreach ($a in $m.a) { if ($a.p.Count -gt 2) { $g.FillPolygon($green, (Get-Points $a.p)) } }
$house = New-Object Drawing.SolidBrush (Get-Color '#6b6252')
foreach ($x in $m.b) { if ($x.p.Count -gt 2) { $g.FillPolygon($house, (Get-Points $x.p)) } }
$main = 'motorway', 'trunk', 'primary', 'secondary'; $street = 'tertiary', 'residential', 'living_street', 'unclassified', 'pedestrian'
foreach ($pass in 0, 1, 2, 3) {   # dark edge, paths and service lanes, streets, main streets on top (Ahuza is one)
  foreach ($r in $m.r) {
    if ($r.p.Count -lt 2) { continue }
    $kind = 1; if ($street -contains $r.k) { $kind = 2 } elseif ($main -contains $r.k) { $kind = 3 }
    if ($pass -eq 0) { if ($kind -eq 1) { continue }; $c = '#15170f'; $w = [Math]::Max($r.w, 8) + 5 } elseif ($pass -ne $kind) { continue }
    elseif ($kind -eq 1) { $c = '#7a7768'; $w = 2.5 } elseif ($kind -eq 2) { $c = '#cfcbbb'; $w = [Math]::Max($r.w, 7) } else { $c = '#f2c14e'; $w = 11 }
    $pen = New-Object Drawing.Pen (Get-Color $c), ($w * $k); $pen.StartCap = $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'; $g.DrawLines($pen, (Get-Points $r.p)); $pen.Dispose()
  }
}
# the neighbourhoods of tools/hoods.py: a tint, their borders, and (only on city_map.png, the big map) their names
$h = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\data\hoods.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$tint = [Drawing.Image]::FromFile((Resolve-Path (Join-Path $PSScriptRoot '..\source-assets\hud\hood_tint.png')))
function Add-Tint($to, $size, $alpha) {
  $cm = New-Object Drawing.Imaging.ColorMatrix; $cm.Matrix33 = $alpha; $ia = New-Object Drawing.Imaging.ImageAttributes; $ia.SetColorMatrix($cm); $to.InterpolationMode = 'HighQualityBicubic'; $to.PixelOffsetMode = 'Half'
  $to.DrawImage($tint, (New-Object Drawing.Rectangle 0, 0, $size, $size), 0, 0, $tint.Width, $tint.Height, 'Pixel', $ia)
}
function Add-Borders($to, $scale, $hex, $metres) {
  $pen = New-Object Drawing.Pen (Get-Color $hex), ($metres * $scale); $pen.StartCap = $pen.EndCap = 'Round'
  foreach ($l in $h.lines) { $to.DrawLine($pen, [single](($l[0] - $CX + $HALF) * $scale), [single](($l[1] - $CZ + $HALF) * $scale), [single](($l[2] - $CX + $HALF) * $scale), [single](($l[3] - $CZ + $HALF) * $scale)) }
}
$BIG = 2048; $pic = New-Object Drawing.Bitmap $BIG, $BIG; $q = [Drawing.Graphics]::FromImage($pic); $q.SmoothingMode = 'AntiAlias'; $q.InterpolationMode = 'HighQualityBicubic'; $q.TextRenderingHint = 'AntiAlias'
$q.DrawImage($b, (New-Object Drawing.Rectangle 0, 0, $BIG, $BIG)); Add-Tint $q $BIG 0.42; $s = $BIG / (2 * $HALF); Add-Borders $q $s '#101208' 16; Add-Borders $q $s '#fff4d8' 7
$sf = New-Object Drawing.StringFormat; $sf.Alignment = $sf.LineAlignment = 'Center'; $sf.FormatFlags = [Drawing.StringFormatFlags]::DirectionRightToLeft -bor [Drawing.StringFormatFlags]::NoWrap
foreach ($o in $h.hoods) {
  if (-not $o.ha) { continue }
  $px = 40; if ($o.ha -lt 30) { $px = 33 }; $path = New-Object Drawing.Drawing2D.GraphicsPath
  $path.AddString($o.name, (New-Object Drawing.FontFamily 'Gisha'), [int][Drawing.FontStyle]::Bold, $px, (New-Object Drawing.PointF (($o.c[0] - $CX + $HALF) * $s), (($o.c[1] - $CZ + $HALF) * $s)), $sf)
  $pen = New-Object Drawing.Pen (Get-Color '#101208'), 9; $pen.LineJoin = 'Round'; $q.DrawPath($pen, $path); $q.FillPath([Drawing.Brushes]::White, $path)
}
$pic.Save((Join-Path $PSScriptRoot '..\source-assets\hud\city_map.png'))
Add-Tint $g $N 0.16; Add-Borders $g $k '#fff4d8' 3.5
$b.Save((Join-Path $PSScriptRoot '..\source-assets\hud\radar_map.png')); "$($m.r.Count) roads, $($m.b.Count) buildings, $k px per metre"

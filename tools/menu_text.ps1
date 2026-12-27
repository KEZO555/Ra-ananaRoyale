# Letters of the start menu, drawn by Windows: digits.png (sharp numbers for the whole screen) and two masks in unreal/package/art that menu_art.py turns into the logo and the icon.
Add-Type -AssemblyName System.Drawing
$out = Join-Path $PSScriptRoot '..\source-assets\hud'; $art = Join-Path $PSScriptRoot '..\unreal\package\art'; New-Item -ItemType Directory -Force $art | Out-Null
$sf = New-Object Drawing.StringFormat ([Drawing.StringFormat]::GenericTypographic); $sf.FormatFlags = $sf.FormatFlags -bor [Drawing.StringFormatFlags]::NoClip
# digits 0-9 and ':' in cells of 160 x 256, digits 180 high from y 43. A power of two, so Unreal keeps smaller copies and small numbers stay clean
$b = New-Object Drawing.Bitmap 2048, 256; $g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'; $ff = New-Object Drawing.FontFamily 'Bahnschrift SemiBold'; $i = 0
foreach ($c in '0123456789:'.ToCharArray()) {
  $p = New-Object Drawing.Drawing2D.GraphicsPath ([Drawing.Drawing2D.FillMode]::Winding); $p.AddString([string]$c, $ff, 1, 256, (New-Object Drawing.PointF 0, 0), $sf); $r = $p.GetBounds()
  if ($i -eq 0) { $k = 180 / $r.Height; $top = $r.Y }
  $m = New-Object Drawing.Drawing2D.Matrix; $m.Translate((160 * $i + 80), 43); $m.Scale($k, $k); $m.Translate(-($r.X + $r.Width / 2), -$top); $p.Transform($m); $g.FillPath([Drawing.Brushes]::White, $p); $i++
}
$b.Save((Join-Path $out 'digits.png'))
function Mask($text, $w, $h, $file) {   # the text stretched to fill w x h
  $b = New-Object Drawing.Bitmap $w, $h; $g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'; $g.Clear([Drawing.Color]::Black); $p = New-Object Drawing.Drawing2D.GraphicsPath ([Drawing.Drawing2D.FillMode]::Winding)
  $q = New-Object Drawing.StringFormat ([Drawing.StringFormat]::GenericTypographic); $q.FormatFlags = $q.FormatFlags -bor [Drawing.StringFormatFlags]::DirectionRightToLeft
  $p.AddString($text, (New-Object Drawing.FontFamily 'Aharoni'), 1, 300, (New-Object Drawing.PointF 0, 0), $q); $r = $p.GetBounds(); $m = New-Object Drawing.Drawing2D.Matrix; $m.Scale(($w / $r.Width), ($h / $r.Height)); $m.Translate(-$r.X, -$r.Y); $p.Transform($m)
  $g.FillPath([Drawing.Brushes]::White, $p); $b.Save((Join-Path $art $file))
}
Mask 'רעננה רויאל' 1980 370 'logo-mask.png'; Mask 'ר' 110 130 'icon-mask.png'

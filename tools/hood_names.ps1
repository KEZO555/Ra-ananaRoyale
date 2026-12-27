# Draws the names of data/hoods.json (tools/hoods.py) into source-assets/hud/hood_names.png: cells of 512 x 96, 4 per row, white with a dark edge, see-through background. Cell k = neighbourhood k + 1.
Add-Type -AssemblyName System.Drawing
$h = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\data\hoods.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$b = New-Object Drawing.Bitmap 2048, 768; $g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'; $i = 0; $ff = New-Object Drawing.FontFamily 'Gisha'
$sf = New-Object Drawing.StringFormat; $sf.Alignment = $sf.LineAlignment = 'Center'; $sf.FormatFlags = [Drawing.StringFormatFlags]::DirectionRightToLeft -bor [Drawing.StringFormatFlags]::NoWrap
foreach ($o in $h.hoods) {
  $p = New-Object Drawing.Drawing2D.GraphicsPath; $p.AddString($o.name, $ff, [int][Drawing.FontStyle]::Bold, 66, (New-Object Drawing.PointF (($i % 4) * 512 + 256), ([Math]::Floor($i / 4) * 96 + 50)), $sf)
  $pen = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(230, 12, 14, 8)), 11; $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p); $g.FillPath([Drawing.Brushes]::White, $p); "$i $([Math]::Round($p.GetBounds().Width))"; $i++
}
$b.Save((Join-Path $PSScriptRoot '..\source-assets\hud\hood_names.png'))

# Draws the names of data/street-names.json (made by street_names.py) into source-assets/hud/street_names.png: cells of 640 x 80, 6 per row, white on black.
Add-Type -AssemblyName System.Drawing
$n = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\data\street-names.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$rows = [Math]::Ceiling($n.Count / 6); $b = New-Object Drawing.Bitmap 3840, ($rows * 80); $g = [Drawing.Graphics]::FromImage($b); $g.Clear([Drawing.Color]::Black); $g.TextRenderingHint = 'AntiAliasGridFit'
$sf = New-Object Drawing.StringFormat; $sf.Alignment = $sf.LineAlignment = 'Center'; $sf.FormatFlags = [Drawing.StringFormatFlags]::DirectionRightToLeft -bor [Drawing.StringFormatFlags]::NoWrap
for ($i = 0; $i -lt $n.Count; $i++) {
  $size = 54; do { $f = New-Object Drawing.Font 'Gisha', $size, ([Drawing.FontStyle]::Bold), ([Drawing.GraphicsUnit]::Pixel); $w = $g.MeasureString($n[$i], $f, 4000, $sf).Width; $size -= 2 } while ($w -gt 620)
  $r = New-Object Drawing.RectangleF (($i % 6) * 640), ([Math]::Floor($i / 6) * 80), 640, 80; $g.DrawString($n[$i], $f, [Drawing.Brushes]::White, $r, $sf)
}
$b.Save((Join-Path $PSScriptRoot '..\source-assets\hud\street_names.png')); "$($n.Count) names, $rows rows"

param([string]$out,[int]$from=0,[int]$to=-1)
Add-Type -AssemblyName System.Drawing
$D="$PSScriptRoot\..\RaananaRoyale\Saved\Screenshots\WindowsEditor"; if($env:RR_PROJ){$D="$env:RR_PROJ\Saved\Screenshots\WindowsEditor"}; $f=@(Get-ChildItem $D -Filter MovieFrame*.png | Sort-Object Name); if($to -lt 0){$to=$f.Count-1}
$b=New-Object Drawing.Bitmap 1440,1080; $g=[Drawing.Graphics]::FromImage($b); $ft=New-Object Drawing.Font 'Arial',14
for($k=0;$k -lt 12;$k++){ $i=[int]($from+$k*($to-$from)/11); $im=[Drawing.Image]::FromFile($f[$i].FullName); $x=($k%3)*480; $y=[Math]::Floor($k/3)*270; $g.DrawImage($im,$x,$y,480,270); $g.DrawString("$i",$ft,[Drawing.Brushes]::Red,$x+4,$y+245); $im.Dispose() }
$b.Save($out,[Drawing.Imaging.ImageFormat]::Jpeg); "$($f.Count) frames"

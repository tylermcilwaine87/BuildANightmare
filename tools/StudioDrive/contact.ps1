# usage: contact.ps1 -Prefix burst -Out sheet.png [-Cols 4] : tiles burstNN.png frames into one contact sheet
param([string]$Prefix = "burst", [string]$Out = "sheet.png", [int]$Cols = 4)
Add-Type -AssemblyName System.Drawing
$files = @(Get-ChildItem "$Prefix*.png" | Where-Object { $_.Name -match '\d\d\.png$' } | Sort-Object { $_.Name.Length }, Name)
$first = [System.Drawing.Image]::FromFile($files[0].FullName); $fw = $first.Width; $fh = $first.Height; $first.Dispose()
$rows = [math]::Ceiling($files.Count / $Cols)
$sheet = New-Object System.Drawing.Bitmap ($fw * $Cols), ($fh * $rows)
$g = [System.Drawing.Graphics]::FromImage($sheet)
$font = New-Object System.Drawing.Font "Arial", 12
for ($i = 0; $i -lt $files.Count; $i++) {
  $img = [System.Drawing.Image]::FromFile($files[$i].FullName)
  $px = ($i % $Cols) * $fw; $py = [math]::Floor($i / $Cols) * $fh
  $g.DrawImage($img, $px, $py, $fw, $fh); $img.Dispose()
  $g.DrawString("$i", $font, [System.Drawing.Brushes]::Yellow, $px + 4, $py + 4)
}
$sheet.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
"sheet $Out ($($files.Count) frames)"

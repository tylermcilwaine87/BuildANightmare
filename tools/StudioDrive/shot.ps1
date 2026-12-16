# usage: shot.ps1 -Out file.png [-Title "Build A Nightmare"] [-Index 0] [-Scale 0.6] [-Region "x,y,w,h" (window-relative)]
param([string]$Out = "shot.png", [string]$Title = "Build A Nightmare", [int]$Index = 0, [double]$Scale = 0.6, [string]$Region = "")
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public struct RECT { public int L, T, R, B; }
public class U { [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
"@
[U]::SetProcessDPIAware() | Out-Null
$ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "$Title*" } | Sort-Object StartTime)
# (newer Studio plays in the main window, Client and Server as tabs: Place1/Server mean that window)
if ($ps.Count -eq 0 -and ($Title -eq "Place1" -or $Title -eq "Server")) { $ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "Build A Nightmare*" }) }
if ($ps.Count -eq 0) { "no window"; exit 1 }
$r = New-Object RECT; [U]::GetWindowRect($ps[$Index].MainWindowHandle, [ref]$r) | Out-Null
$x, $y, $w, $h = $r.L, $r.T, ($r.R - $r.L), ($r.B - $r.T)
if ($Region) { $p = $Region.Split(",") | ForEach-Object { [int]$_ }; $x += $p[0]; $y += $p[1]; $w = $p[2]; $h = $p[3] }
$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($x, $y, 0, 0, $bmp.Size)
$sw = [int]($w * $Scale); $sh = [int]($h * $Scale)
$small = New-Object System.Drawing.Bitmap $sw, $sh
$g2 = [System.Drawing.Graphics]::FromImage($small); $g2.InterpolationMode = "HighQualityBicubic"; $g2.DrawImage($bmp, 0, 0, $sw, $sh)
$small.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
"window $($r.L),$($r.T) $($r.R - $r.L)x$($r.B - $r.T); captured $x,$y ${w}x$h scale $Scale -> $Out"

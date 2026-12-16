# usage: burst.ps1 -Out prefix -Count 12 -EveryMs 80 [-Title Place1] [-Scale 0.4] [-Region "x,y,w,h"] [-DelayMs 0]
# grabs Count frames of a window, EveryMs apart, from one process (a frame every ~60-80 ms)
param([string]$Out = "burst", [int]$Count = 12, [int]$EveryMs = 80, [string]$Title = "Place1", [int]$Index = 0, [double]$Scale = 0.4, [string]$Region = "", [int]$DelayMs = 0)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public struct RECT3 { public int L, T, R, B; }
public class U3 { [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT3 r);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
"@
[U3]::SetProcessDPIAware() | Out-Null
$ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "$Title*" } | Sort-Object StartTime)
# (newer Studio plays in the main window, Client and Server as tabs: Place1/Server mean that window)
if ($ps.Count -eq 0 -and ($Title -eq "Place1" -or $Title -eq "Server")) { $ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "Build A Nightmare*" }) }
if ($ps.Count -eq 0) { "no window"; exit 1 }
$r = New-Object RECT3; [U3]::GetWindowRect($ps[$Index].MainWindowHandle, [ref]$r) | Out-Null
$x, $y, $w, $h = $r.L, $r.T, ($r.R - $r.L), ($r.B - $r.T)
if ($Region) { $p = $Region.Split(",") | ForEach-Object { [int]$_ }; $x += $p[0]; $y += $p[1]; $w = $p[2]; $h = $p[3] }
$frames = @()
if ($DelayMs -gt 0) { Start-Sleep -Milliseconds $DelayMs }
$sw = [Diagnostics.Stopwatch]::StartNew()
for ($i = 0; $i -lt $Count; $i++) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($x, $y, 0, 0, $bmp.Size); $g.Dispose()
  $frames += , @($bmp, $sw.ElapsedMilliseconds)
  $next = ($i + 1) * $EveryMs
  while ($sw.ElapsedMilliseconds -lt $next) { Start-Sleep -Milliseconds 5 }
}
$tw = [int]($w * $Scale); $th = [int]($h * $Scale)
$i = 0
foreach ($f in $frames) {
  $small = New-Object System.Drawing.Bitmap $tw, $th
  $g2 = [System.Drawing.Graphics]::FromImage($small); $g2.InterpolationMode = "HighQualityBicubic"; $g2.DrawImage($f[0], 0, 0, $tw, $th)
  $small.Save("$Out$('{0:D2}' -f $i).png", [System.Drawing.Imaging.ImageFormat]::Png)
  "$i t=$($f[1])ms"; $i++
}

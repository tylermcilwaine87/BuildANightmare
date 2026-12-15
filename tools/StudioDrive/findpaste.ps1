# finds Studio's blue "Paste" button (the paste-trust dialog) in a window and clicks it.
# prints "clicked x,y" or "none"
param([string]$Title = "Server", [int]$Index = 0)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public struct RECT2 { public int L, T, R, B; }
public class U2 { [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT2 r);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(int f, int x, int y, int d, int e); }
"@
[U2]::SetProcessDPIAware() | Out-Null
$ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "$Title*" } | Sort-Object StartTime)
if ($ps.Count -eq 0) { "no window"; exit 1 }
$hw = $ps[$Index].MainWindowHandle
[U2]::SetForegroundWindow($hw) | Out-Null; Start-Sleep -Milliseconds 300
$r = New-Object RECT2; [U2]::GetWindowRect($hw, [ref]$r) | Out-Null
$w = $r.R - $r.L; $h = $r.B - $r.T
$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($r.L, $r.T, 0, 0, $bmp.Size)
$sx = 0; $sy = 0; $n = 0
function IsBlue($c) { return ($c.B -gt 220 -and $c.R -lt 90 -and $c.G -gt 70 -and $c.G -lt 140) }
for ($y = [int]($h * 0.3); $y -lt [int]($h * 0.95) - 8; $y += 2) {
  for ($x = [int]($w * 0.3); $x -lt [int]($w * 0.75) - 8; $x += 2) {
    # (a solid patch: the button, not the text box's thin blue outline)
    if ((IsBlue $bmp.GetPixel($x, $y)) -and (IsBlue $bmp.GetPixel($x + 6, $y)) -and (IsBlue $bmp.GetPixel($x, $y + 6)) -and (IsBlue $bmp.GetPixel($x + 6, $y + 6))) { $sx += $x + 3; $sy += $y + 3; $n++ }
  }
}
if ($n -lt 20) { "none"; exit 0 }
$cx = $r.L + [int]($sx / $n); $cy = $r.T + [int]($sy / $n)
[U2]::SetCursorPos($cx, $cy) | Out-Null; Start-Sleep -Milliseconds 80
[U2]::mouse_event(2, 0, 0, 0, 0); Start-Sleep -Milliseconds 60; [U2]::mouse_event(4, 0, 0, 0, 0)
"clicked $cx,$cy ($n px)"

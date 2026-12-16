# usage: click.ps1 -X 100 -Y 200 [-Title ...] [-Index 0] [-Right] [-Double]   (X,Y window-relative, unscaled pixels)
param([int]$X, [int]$Y, [string]$Title = "Build A Nightmare", [int]$Index = 0, [switch]$Right, [switch]$Double)
Add-Type @"
using System; using System.Runtime.InteropServices;
public struct RECT { public int L, T, R, B; }
public class M { [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
[DllImport("user32.dll")] public static extern void keybd_event(byte b, byte s, uint f, UIntPtr e);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
"@
[M]::SetProcessDPIAware() | Out-Null
$ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "$Title*" } | Sort-Object StartTime)
# (newer Studio plays in the main window, Client and Server as tabs: Place1/Server mean that window)
if ($ps.Count -eq 0 -and ($Title -eq "Place1" -or $Title -eq "Server")) { $ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "Build A Nightmare*" }) }
if ($ps.Count -eq 0) { "no window"; exit 1 }
$h = $ps[$Index].MainWindowHandle
[M]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [M]::keybd_event(0x12,0,2,[UIntPtr]::Zero)
[M]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Milliseconds 150
$r = New-Object RECT; [M]::GetWindowRect($h, [ref]$r) | Out-Null
[M]::SetCursorPos($r.L + $X, $r.T + $Y) | Out-Null
Start-Sleep -Milliseconds 80
$down, $up = 0x2, 0x4; if ($Right) { $down, $up = 0x8, 0x10 }
$n = 1; if ($Double) { $n = 2 }
for ($i = 0; $i -lt $n; $i++) { [M]::mouse_event($down,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 40; [M]::mouse_event($up,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 60 }
"clicked $($r.L + $X),$($r.T + $Y)"

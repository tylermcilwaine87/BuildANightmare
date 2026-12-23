# cmd.sh's work in ONE process (seven took 6 s a command): the code file onto the clipboard, the
# Client / Server tab when Play runs in the main window, the command bar, paste, Ctrl+Enter.
param([string]$File, [string]$Title = "Build A Nightmare", [int]$Index = 0)
Add-Type -AssemblyName System.Windows.Forms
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
Get-Content -Raw $File | Set-Clipboard
function Find-Studio([string]$t) { @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "$t*" } | Sort-Object StartTime) }
$play = $Title -eq "Place1" -or $Title -eq "Server"
$ps = Find-Studio $Title
$inWindow = $play -and $ps.Count -eq 0
if ($inWindow) { $ps = Find-Studio "Build A Nightmare" }
if ($ps.Count -eq 0) { "no window"; exit 1 }
$h = $ps[$Index].MainWindowHandle
# (maximised: the tab positions below are for that)
[M]::ShowWindow($h, 3) | Out-Null; Start-Sleep -Milliseconds 200
function Set-Front { [M]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [M]::keybd_event(0x12,0,2,[UIntPtr]::Zero); [M]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Milliseconds 150 }
function Send-Click([int]$x, [int]$y) {
	Set-Front
	$r = New-Object RECT; [M]::GetWindowRect($h, [ref]$r) | Out-Null
	[M]::SetCursorPos($r.L + $x, $r.T + $y) | Out-Null; Start-Sleep -Milliseconds 80
	[M]::mouse_event(2,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 40; [M]::mouse_event(4,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 60
}
if ($inWindow) { if ($Title -eq "Server") { Send-Click 190 146 } else { Send-Click 104 146 }; Start-Sleep -Milliseconds 1500 } # (the tab takes a moment: at 0.4 s the paste landed on the other one)
$r = New-Object RECT; [M]::GetWindowRect($h, [ref]$r) | Out-Null
$bar = $r.B - $r.T - 60
Send-Click 600 $bar; Start-Sleep -Milliseconds 300
Set-Front; [System.Windows.Forms.SendKeys]::SendWait("^a^v"); Start-Sleep -Milliseconds 300
Set-Front; [System.Windows.Forms.SendKeys]::SendWait("^{ENTER}")
# (back on the Client tab: the client only draws (and animates) while it is shown)
if ($inWindow -and $Title -eq "Server") { Start-Sleep -Milliseconds 1200; # (at 0.3 s the tab changed first and the code ran on the client)
	 Send-Click 104 146 }
"ran in $Title #$Index (bar at y=$bar)"

param([string]$Which = "Build A Nightmare", [int]$Index = 0, [int]$Show = 3)
Add-Type @"
using System; using System.Runtime.InteropServices;
public class W { [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern void keybd_event(byte b, byte s, uint f, UIntPtr e); }
"@
$ps = Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "$Which*" } | Sort-Object StartTime
# (newer Studio plays in the main window: Place1/Server mean that window, and it is never minimised for them)
if (-not $ps -and ($Which -eq "Place1" -or $Which -eq "Server")) { if ($Show -eq 6) { exit 0 }; $ps = Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "Build A Nightmare*" } }
$ps | ForEach-Object { "{0} {1} {2}" -f $_.Id, $_.StartTime, $_.MainWindowTitle }
if ($ps) { $p = @($ps)[$Index]; [W]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [W]::keybd_event(0x12,0,2,[UIntPtr]::Zero); [W]::ShowWindow($p.MainWindowHandle, $Show) | Out-Null; [W]::SetForegroundWindow($p.MainWindowHandle) | Out-Null; "focused $($p.Id)" }

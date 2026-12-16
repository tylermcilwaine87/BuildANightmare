# usage: keys.ps1 -Keys "^v{ENTER}" [-Title ...] [-Index 0]   (System.Windows.Forms.SendKeys syntax)
param([string]$Keys, [string]$Title = "Build A Nightmare", [int]$Index = 0)
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public class K { [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern void keybd_event(byte b, byte s, uint f, UIntPtr e); }
"@
$ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "$Title*" } | Sort-Object StartTime)
# (newer Studio plays in the main window, Client and Server as tabs: Place1/Server mean that window)
if ($ps.Count -eq 0 -and ($Title -eq "Place1" -or $Title -eq "Server")) { $ps = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "Build A Nightmare*" }) }
if ($ps.Count -eq 0) { "no window"; exit 1 }
[K]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [K]::keybd_event(0x12,0,2,[UIntPtr]::Zero)
[K]::SetForegroundWindow($ps[$Index].MainWindowHandle) | Out-Null
Start-Sleep -Milliseconds 150
[System.Windows.Forms.SendKeys]::SendWait($Keys)
"sent $Keys"

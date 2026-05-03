# launch.ps1 - Reads config.ini, launches AITD4, and manages borderless window

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$configFile = Join-Path $scriptDir "config.ini"

# Default resolution
$Width = 1920
$Height = 1440

# Read config if it exists
if (Test-Path $configFile) {
    $content = Get-Content $configFile
    foreach ($line in $content) {
        if ($line -match "^\s*Width\s*=\s*(\d+)") { $Width = [int]$Matches[1] }
        if ($line -match "^\s*Height\s*=\s*(\d+)") { $Height = [int]$Matches[1] }
    }
}

# Launch the game with the parsed resolution
$exePath = Join-Path $scriptDir "alone4.exe"
Start-Process -FilePath $exePath -ArgumentList "STENCIL","x=$Width","y=$Height","window","force_icd" -WorkingDirectory $scriptDir

# --- Borderless Window Management ---
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class WH {
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hWnd, int nIndex);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndAfter, int X, int Y, int cx, int cy, uint uFlags);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern IntPtr FindWindow(string cls, string wnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClipCursor(IntPtr lpRect);
    [DllImport("user32.dll")] public static extern IntPtr SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr c, string cls, string wnd);
    public struct RECT { public int L, T, R, B; }

    public const int STRIP = 0x00C00000 | 0x00040000 | 0x00800000 | 0x00400000;
    public const int STRIP_EX = 0x00000100 | 0x00000200 | 0x00020000;
    public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    public static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);

    public static void MakeBorderless(IntPtr h, int x, int y, int w, int ht) {
        SetWindowLong(h, -16, GetWindowLong(h, -16) & ~STRIP);
        SetWindowLong(h, -20, GetWindowLong(h, -20) & ~STRIP_EX);
        SetWindowPos(h, IntPtr.Zero, x, y, w, ht, 0x0020 | 0x0040);
    }
    public static void SetTopMost(IntPtr h, bool top) {
        SetWindowPos(h, top ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0040);
    }
    public static bool NeedsFix(IntPtr h, int x, int y, int w, int ht) {
        if ((GetWindowLong(h, -16) & STRIP) != 0) return true;
        RECT r; GetWindowRect(h, out r);
        return r.L != x || r.T != y || (r.R - r.L) != w || (r.B - r.T) != ht;
    }
    public static void HideTaskbar() {
        IntPtr t = FindWindow("Shell_TrayWnd", null); if (t != IntPtr.Zero) ShowWindow(t, 0);
        t = FindWindow("Shell_SecondaryTrayWnd", null); if (t != IntPtr.Zero) ShowWindow(t, 0);
    }
    public static void ShowTaskbar() {
        IntPtr t = FindWindow("Shell_TrayWnd", null); if (t != IntPtr.Zero) ShowWindow(t, 5);
        t = FindWindow("Shell_SecondaryTrayWnd", null); if (t != IntPtr.Zero) ShowWindow(t, 5);
    }
    public static bool IsGameFg(uint pid) {
        IntPtr fg = GetForegroundWindow(); if (fg == IntPtr.Zero) return false;
        uint p; GetWindowThreadProcessId(fg, out p); return p == pid;
    }
}
"@

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$screen = [System.Windows.Forms.Screen]::PrimaryScreen
$sw = $screen.Bounds.Width; $sh = $screen.Bounds.Height
$gameW = $Width; $gameH = $Height
$gameX = [math]::Floor(($sw - $gameW) / 2)
$gameY = [math]::Floor(($sh - $gameH) / 2)

# --- Create black background form (click-through) ---
$bgForm = New-Object System.Windows.Forms.Form
$bgForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
$bgForm.BackColor = [System.Drawing.Color]::Black
$bgForm.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$bgForm.Location = New-Object System.Drawing.Point(0, 0)
$bgForm.Size = New-Object System.Drawing.Size($sw, $sh)
$bgForm.ShowInTaskbar = $false
$bgForm.TopMost = $false
$bgForm.Show()
$bgHwnd = $bgForm.Handle
# WS_EX_TRANSPARENT(0x20) | WS_EX_LAYERED(0x80000) | WS_EX_TOOLWINDOW(0x80)
$exStyle = [WH]::GetWindowLong($bgHwnd, -20)
[WH]::SetWindowLong($bgHwnd, -20, $exStyle -bor 0x00000020 -bor 0x00080000 -bor 0x00000080)

# --- Wait for game ---
$proc = $null
for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Seconds 1
    [System.Windows.Forms.Application]::DoEvents()
    $proc = Get-Process -Name "alone4" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($proc -and $proc.MainWindowHandle -ne [IntPtr]::Zero) { break }
}
if (-not $proc -or $proc.MainWindowHandle -eq [IntPtr]::Zero) {
    $bgForm.Close(); exit 1
}

$gamePid = [uint32]$proc.Id
Start-Sleep -Seconds 2

$hwnd = $proc.MainWindowHandle
[WH]::ShowWindow($hwnd, 9) | Out-Null # SW_RESTORE (9) explicitly restores if minimized
Start-Sleep -Milliseconds 200 # Give it a moment to restore

[WH]::MakeBorderless($hwnd, $gameX, $gameY, $gameW, $gameH)
[WH]::SetTopMost($hwnd, $true)
[WH]::SetWindowPos($bgHwnd, $hwnd, 0, 0, $sw, $sh, 0x0040)
[WH]::HideTaskbar()
[WH]::SetForegroundWindow($hwnd) | Out-Null
$tbHidden = $true
$bgVisible = $true

# --- Main loop ---
while ($true) {
    [System.Windows.Forms.Application]::DoEvents()
    $p = Get-Process -Name "alone4" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) { break }
    $hwnd = $p.MainWindowHandle
    if ($hwnd -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 200; continue }

    if ([WH]::IsGameFg($gamePid)) {
        if ([WH]::NeedsFix($hwnd, $gameX, $gameY, $gameW, $gameH)) {
            [WH]::MakeBorderless($hwnd, $gameX, $gameY, $gameW, $gameH)
        }
        if (-not $bgVisible) {
            $bgForm.Show()
            [WH]::SetTopMost($hwnd, $true)
            [WH]::SetWindowPos($bgHwnd, $hwnd, 0, 0, $sw, $sh, 0x0040)
            $bgVisible = $true
        }
        if (-not $tbHidden) { [WH]::HideTaskbar(); $tbHidden = $true }
    } else {
        if ($bgVisible) {
            [WH]::SetTopMost($hwnd, $false)
            $bgForm.Hide()
            $bgVisible = $false
        }
        if ($tbHidden) { [WH]::ShowTaskbar(); $tbHidden = $false }
    }
    [WH]::ClipCursor([IntPtr]::Zero) | Out-Null
    Start-Sleep -Milliseconds 150
}

# Cleanup
$bgForm.Close()
[WH]::ShowTaskbar()

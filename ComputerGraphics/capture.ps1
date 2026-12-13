# Run on an unlocked, interactive Windows desktop. Captures real visible windows.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
if (-not ('CGWindowCapture' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class CGWindowCapture {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
}
'@
}
[void][CGWindowCapture]::SetProcessDPIAware()
$dest = Join-Path $PSScriptRoot 'screenshots'
New-Item -ItemType Directory -Force $dest | Out-Null
$jobs = @(
    @{ Name='Tutorial01'; File='lab01.png'; Args='' },
    @{ Name='Tutorial02'; File='lab02.png'; Args='' },
    @{ Name='Tutorial04'; File='lab03_far.png'; Args='--frame 1.570796327' },
    @{ Name='Tutorial04'; File='lab03_near.png'; Args='--frame 4.71238898' },
    @{ Name='Tutorial06'; File='lab04.png'; Args='--frame 0.39' },
    @{ Name='Tutorial07'; File='lab05.png'; Args='--frame 0.55' }
)
foreach ($job in $jobs) {
    $dir = Join-Path $PSScriptRoot ('build\bin\Release\' + $job.Name)
    $exe = Join-Path $dir ($job.Name + '.exe')
    if (!(Test-Path $exe)) { throw "Run build.ps1 first: $exe" }
    $params = @{ FilePath=$exe; WorkingDirectory=$dir; PassThru=$true }
    if ($job.Args) { $params.ArgumentList = $job.Args }
    $proc = Start-Process @params
    try {
        $deadline = (Get-Date).AddSeconds(20)
        $h = [IntPtr]::Zero
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 250
            $proc.Refresh()
            if ($proc.HasExited) { throw "$($job.Name) exited: $($proc.ExitCode)" }
            $h = $proc.MainWindowHandle
            if ($h -ne [IntPtr]::Zero -and [CGWindowCapture]::IsWindowVisible($h)) { break }
        }
        if ($h -eq [IntPtr]::Zero) { throw "Window not found: $($job.Name)" }
        Start-Sleep -Seconds 2
        $proc.Refresh()
        if ($proc.HasExited -or $proc.MainWindowTitle -notlike '* | 0*') { throw 'Unexpected window or initialization error.' }
        [void][CGWindowCapture]::SetForegroundWindow($h)
        Start-Sleep -Milliseconds 400
        if ([CGWindowCapture]::GetForegroundWindow() -ne $h -or [CGWindowCapture]::IsIconic($h)) { throw 'Application is not in the foreground. Capture manually using Alt+PrintScreen.' }
        $r = New-Object CGWindowCapture+RECT
        if (![CGWindowCapture]::GetWindowRect($h, [ref]$r)) { throw 'GetWindowRect failed.' }
        $w = $r.Right - $r.Left
        $height = $r.Bottom - $r.Top
        $area = [System.Drawing.Rectangle]::new($r.Left,$r.Top,$w,$height)
        if ($w -le 0 -or $height -le 0 -or !([System.Windows.Forms.SystemInformation]::VirtualScreen.Contains($area))) { throw 'Window clipped. Use a larger screen or lower display scaling.' }
        $bitmap = [System.Drawing.Bitmap]::new($w,$height)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        try {
            $graphics.CopyFromScreen($r.Left,$r.Top,0,0,$bitmap.Size)
            if ([CGWindowCapture]::GetForegroundWindow() -ne $h) { throw 'Foreground changed during capture.' }
            $bitmap.Save((Join-Path $dest $job.File),[System.Drawing.Imaging.ImageFormat]::Png)
        } finally { $graphics.Dispose(); $bitmap.Dispose() }
        Write-Host "Saved $($job.File)"
    } finally {
        $proc.Refresh()
        if (!$proc.HasExited) {
            [void]$proc.CloseMainWindow()
            if (!$proc.WaitForExit(3000)) { Stop-Process -Id $proc.Id -Force }
        }
    }
}
Write-Host "Review all six images in $dest before submission."

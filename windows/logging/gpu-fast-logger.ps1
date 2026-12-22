# gpu-fast-logger.ps1
# Records the GPU 4 times per second (250 ms): P-state, clocks, PCIe gen, power.
# Started by crash-logger.ps1. One file per hour; files older than 24 hours are deleted.
param([string]$LogDir = "$env:USERPROFILE\CrashLogs\gpu-fast", [int]$Ms = 250, [int]$KeepHours = 24)

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$mutex = New-Object Threading.Mutex($false, 'Local\GpuFastLoggerMutex')
if (-not $mutex.WaitOne(0)) { exit }

$script:curHour = $null
$script:fs = $null
$script:sw = $null
function Open-HourLog {
    $script:curHour = Get-Date -Format 'yyyy-MM-dd_HH'
    if ($script:sw) { $script:sw.Dispose() }
    $path = Join-Path $LogDir "gpu_$($script:curHour).csv"
    $script:fs = New-Object IO.FileStream($path, [IO.FileMode]::Append, [IO.FileAccess]::Write,
                                          [IO.FileShare]::ReadWrite, 4096, [IO.FileOptions]::WriteThrough)
    $script:sw = New-Object IO.StreamWriter($script:fs)
    $script:sw.AutoFlush = $true
    Get-ChildItem $LogDir -Filter 'gpu_*.csv' | Where-Object LastWriteTime -lt (Get-Date).AddHours(-$KeepHours) |
        Remove-Item -Force -ErrorAction SilentlyContinue
}

while ($true) {
    $p = New-Object Diagnostics.Process
    $p.StartInfo.FileName = 'nvidia-smi.exe'
    $p.StartInfo.Arguments = "--query-gpu=timestamp,pstate,clocks.gr,clocks.mem,pcie.link.gen.current,power.draw,utilization.gpu,temperature.gpu,memory.used --format=csv,noheader,nounits -lms $Ms"
    $p.StartInfo.UseShellExecute = $false
    $p.StartInfo.RedirectStandardOutput = $true
    $p.StartInfo.CreateNoWindow = $true
    [void]$p.Start()
    while (-not $p.StandardOutput.EndOfStream) {
        $line = $p.StandardOutput.ReadLine()
        if ((Get-Date -Format 'yyyy-MM-dd_HH') -ne $script:curHour) { Open-HourLog }
        $script:sw.WriteLine($line)
        $script:fs.Flush($true)
    }
    Start-Sleep -Seconds 2   # restart nvidia-smi if it exited
}

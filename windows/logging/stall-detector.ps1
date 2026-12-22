# stall-detector.ps1
# Catches short stalls: wakes up every 100 ms and records when it wakes up late.
# Started by crash-logger.ps1. One file per day; files older than 14 days are deleted.
param([string]$LogDir = "$env:USERPROFILE\CrashLogs", [int]$TickMs = 100, [int]$ThresholdMs = 400, [int]$KeepDays = 14)

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$mutex = New-Object Threading.Mutex($false, 'Local\StallDetectorMutex')
if (-not $mutex.WaitOne(0)) { exit }

# Avoid false alarms under heavy CPU load
(Get-Process -Id $PID).PriorityClass = 'AboveNormal'

Get-ChildItem $LogDir -Filter 'stall_*.log' | Where-Object LastWriteTime -lt (Get-Date).AddDays(-$KeepDays) |
    Remove-Item -Force -ErrorAction SilentlyContinue

function Write-Stall([string]$s) {
    $path = Join-Path $LogDir "stall_$(Get-Date -Format 'yyyy-MM-dd').log"
    $fs = New-Object IO.FileStream($path, [IO.FileMode]::Append, [IO.FileAccess]::Write,
                                   [IO.FileShare]::ReadWrite, 4096, [IO.FileOptions]::WriteThrough)
    $sw = New-Object IO.StreamWriter($fs)
    $sw.WriteLine("$(Get-Date -Format 'HH:mm:ss.fff') $s")
    $sw.Flush(); $fs.Flush($true); $sw.Dispose()
}

Write-Stall "=== detector started (tick $TickMs ms, threshold $ThresholdMs ms) ==="
$clock = [Diagnostics.Stopwatch]::StartNew()
$prev = $clock.ElapsedMilliseconds
while ($true) {
    Start-Sleep -Milliseconds $TickMs
    $now = $clock.ElapsedMilliseconds
    $gap = $now - $prev - $TickMs
    $prev = $now
    if ($gap -ge $ThresholdMs) {
        # A very long gap may be sleep (Modern Standby)
        $note = if ($gap -ge 30000) { ' (may be sleep/standby)' } else { '' }
        Write-Stall ("STALL {0} ms{1}" -f $gap, $note)
    }
}

# gpu-transition-test.ps1
# Repeats the jump seen during real stalls:
#   P8 (210 MHz, VRAM 405 MHz, PCIe gen1)  ->  P0 (2370 MHz, VRAM 8001 MHz, PCIe gen4)
# This can freeze the laptop: save your work first.
# Run in an ADMINISTRATOR PowerShell. Ctrl+C stops it and releases the clocks.
param(
    [int]$Rounds = 30,    # number of jumps
    [int]$HighS  = 3,     # seconds at full speed
    [int]$LowS   = 8      # seconds released
)

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Write-Host "ERROR: run this script in an ADMINISTRATOR PowerShell." -ForegroundColor Red; return }

$log = Join-Path (Join-Path $env:USERPROFILE 'CrashLogs') "transition_test_$(Get-Date -Format 'yyyy-MM-dd_HH-mm').log"
New-Item -ItemType Directory -Force -Path (Split-Path $log) | Out-Null
$fs = New-Object IO.FileStream($log, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 4096, [IO.FileOptions]::WriteThrough)
$sw = New-Object IO.StreamWriter($fs); $sw.AutoFlush = $true
function L([string]$s) {
    $line = "$(Get-Date -Format 'HH:mm:ss.fff') $s"
    $sw.WriteLine($line); $fs.Flush($true)
    Write-Host $line
}
function Get-State {
    $v = (& nvidia-smi --query-gpu=pstate,clocks.gr,clocks.mem,pcie.link.gen.current,power.draw --format=csv,noheader,nounits) -split ',\s*'
    "{0} core{1} vram{2} gen{3} {4}W" -f $v
}
function Reset-Clocks {
    & nvidia-smi --reset-gpu-clocks | Out-Null
    & nvidia-smi --reset-memory-clocks | Out-Null
}

try {
    $r = & nvidia-smi --lock-memory-clocks=8001,8001 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { L "This driver or GPU does not support locking the memory clock: $r"; return }
    Reset-Clocks
    Start-Sleep -Seconds $LowS
    L "=== GPU TRANSITION TEST STARTED: $Rounds rounds, high=$HighS s, low=$LowS s ==="
    L "start: $(Get-State)"
    for ($i = 1; $i -le $Rounds; $i++) {
        L "[$i/$Rounds] >>> FORCE P0 (before: $(Get-State))"
        & nvidia-smi --lock-memory-clocks=8001,8001 | Out-Null
        & nvidia-smi --lock-gpu-clocks=2370,2370 | Out-Null
        Start-Sleep -Seconds $HighS
        L "[$i/$Rounds]     full speed: $(Get-State)"
        Reset-Clocks
        L "[$i/$Rounds] <<< released"
        Start-Sleep -Seconds $LowS
        L "[$i/$Rounds]     idle: $(Get-State)"
    }
    L "=== TEST FINISHED, NO FREEZE ==="
}
finally {
    Reset-Clocks
    L "clocks released. If you use gpu-clock-lock, run it again or reboot."
    $sw.Dispose()
}

# gpu-clock-lock.ps1
# Applies the NVIDIA clock lock at every startup and logon, so the GPU never drops to P8.
# Run once in an ADMINISTRATOR PowerShell. The clock values are for an RTX 4060 Laptop GPU.
# Remove:  .\gpu-clock-lock.ps1 -Remove
param([switch]$Remove)

$taskName = 'GpuClockLock'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Write-Host "ERROR: run this script in an ADMINISTRATOR PowerShell." -ForegroundColor Red; return }

if ($Remove) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    & nvidia-smi --reset-gpu-clocks | Out-Null
    & nvidia-smi --reset-memory-clocks | Out-Null
    Write-Host "Clock lock removed, the GPU is back to its normal behaviour."
    return
}

# Waits for the driver (90 s at most), then locks the clocks.
$cmd = 'for ($i=0; $i -lt 90; $i++) { nvidia-smi -L *> $null; if ($LASTEXITCODE -eq 0) { break }; Start-Sleep 1 }; nvidia-smi --lock-gpu-clocks=1000,2370; nvidia-smi --lock-memory-clocks=8001,8001'
$action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -Command `"$cmd`""
$trigger   = @((New-ScheduledTaskTrigger -AtStartup), (New-ScheduledTaskTrigger -AtLogOn))
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force -ErrorAction Stop | Out-Null
Start-ScheduledTask -TaskName $taskName
Write-Host "Installed: the clock lock is active now and at every startup."

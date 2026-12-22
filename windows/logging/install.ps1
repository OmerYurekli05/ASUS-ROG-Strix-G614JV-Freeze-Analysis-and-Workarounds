# install.ps1 - starts crash-logger.ps1 hidden at every logon
# The scripts run from this folder, so keep it in place after installing.
# Remove:  .\install.ps1 -Uninstall
param([switch]$Uninstall)

$taskName = 'CrashLogger'

if ($Uninstall) {
    Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object CommandLine -match '(crash-logger|gpu-fast-logger|stall-detector)\.ps1' | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
    Write-Host "Removed. The logs are still in: $env:USERPROFILE\CrashLogs"
    return
}

$script = Join-Path $PSScriptRoot 'crash-logger.ps1'

$action    = New-ScheduledTaskAction -Execute 'powershell.exe' `
             -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`""
$trigger   = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
             -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -StartWhenAvailable

# Stop a running older copy (for updates)
Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object CommandLine -match '(crash-logger|gpu-fast-logger|stall-detector)\.ps1' | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Start-Sleep -Seconds 1

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName $taskName
Write-Host "Installed and started. Logs: $env:USERPROFILE\CrashLogs"


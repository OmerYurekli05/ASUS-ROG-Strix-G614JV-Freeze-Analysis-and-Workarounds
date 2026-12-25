#Requires -RunAsAdministrator
# install.ps1 [-Remove] - installs the guard (SYSTEM) and the tray icon (user), or removes both and restores the normal settings.
param([switch]$Remove, [string]$User = "$env:USERDOMAIN\$env:USERNAME")
$target = 'C:\ProgramData\ProtectionMode'
foreach ($g in 'ProtectionModeTray','ProtectionModeGuard') { Stop-ScheduledTask $g -ErrorAction SilentlyContinue }
Start-Sleep 1
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'ProtectionMode\\(tray|guard)\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
if ($Remove) {
    foreach ($g in 'ProtectionModeTray','ProtectionModeGuard') { Unregister-ScheduledTask $g -Confirm:$false -ErrorAction SilentlyContinue }
    powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR IDLEDISABLE 0; powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2; powercfg /setactive SCHEME_CURRENT
    foreach ($p in 'On','Off') { Remove-Item (Join-Path ([Environment]::GetFolderPath('Desktop')) "Protection mode $p.lnk") -ErrorAction SilentlyContinue }
    'Removed, normal settings are back. The log stays in C:\ProgramData\ProtectionMode.'; return
}
New-Item -ItemType Directory -Force $target, "$target\request" | Out-Null
icacls $target /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
icacls "$target\request" /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null    # users can write the request only, not the scripts
foreach ($f in 'logic.ps1','guard.ps1','switch.ps1','tray.ps1') { Copy-Item "$PSScriptRoot\$f" $target -Force }
$options = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 99 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
Register-ScheduledTask ProtectionModeGuard -Force -Settings $options -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal (New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest) `
    -Action (New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File $target\guard.ps1") | Out-Null
Register-ScheduledTask ProtectionModeTray -Force -Settings $options -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $User) -Principal (New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited) `
    -Action (New-ScheduledTaskAction -Execute 'conhost.exe' -Argument "--headless powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File $target\tray.ps1") | Out-Null
$shell = New-Object -ComObject WScript.Shell
foreach ($p in 'On','Off') {
    $l = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) "Protection mode $p.lnk"))
    $l.TargetPath = 'conhost.exe'; $l.Arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File $target\switch.ps1 -Protection $p"; $l.Save()
}
Start-ScheduledTask ProtectionModeGuard; Start-Sleep 7; Start-ScheduledTask ProtectionModeTray; Start-Sleep 3
foreach ($g in 'ProtectionModeGuard','ProtectionModeTray') { "$g $((Get-ScheduledTask $g).State)" }
Get-Content "$target\status.json" -Raw

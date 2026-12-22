# intel-display-settings.ps1
# Turns off power saving on the Intel display side (hybrid graphics mode):
#   - PSR2 (Panel Self Refresh 2) and PSR2 + DRRS
#   - Intel Graphics Power Plan -> Maximum Performance
# The old values are saved to intel-display-backup.json. A REBOOT is needed.
# Run in an ADMINISTRATOR PowerShell.
# Undo:  .\intel-display-settings.ps1 -Undo
param([switch]$Undo)

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Write-Host "ERROR: run this script in an ADMINISTRATOR PowerShell." -ForegroundColor Red; return }

$cls = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
$key = Get-ChildItem $cls -ErrorAction SilentlyContinue |
    Where-Object { (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DriverDesc -match 'Intel' } |
    Select-Object -First 1
if (-not $key) { Write-Host "ERROR: Intel display driver not found." -ForegroundColor Red; return }
$path = $key.PSPath
$backup = Join-Path $PSScriptRoot 'intel-display-backup.json'

$gfxSub = '44f3beca-a7c0-460e-9df2-bb8b99e0cba6'
$gfxSet = '3619c3f2-afb2-4afc-b0e9-e7fef372de36'

function Restore-Value($name, $value) {
    # A value that did not exist before is removed again
    if ($null -eq $value) { Remove-ItemProperty $path -Name $name -ErrorAction SilentlyContinue }
    else { Set-ItemProperty $path -Name $name -Value ([int]$value) -Type DWord }
}

if ($Undo) {
    if (-not (Test-Path $backup)) { Write-Host "Backup file not found: $backup" -ForegroundColor Red; return }
    $y = Get-Content $backup -Raw | ConvertFrom-Json
    Restore-Value 'PSR2Disable' $y.PSR2Disable
    Restore-Value 'Psr2DrrsEnable' $y.Psr2DrrsEnable
    if ($null -ne $y.GfxAC) {
        powercfg /setacvalueindex SCHEME_CURRENT $gfxSub $gfxSet $y.GfxAC
        powercfg /setdcvalueindex SCHEME_CURRENT $gfxSub $gfxSet $y.GfxDC
        powercfg /setactive SCHEME_CURRENT
    }
    Write-Host "Old settings restored. Reboot now."
    return
}

$p = Get-ItemProperty $path
# The last two hex numbers are the AC and DC values, in every display language
$hex = @(powercfg /qh SCHEME_CURRENT $gfxSub $gfxSet | Select-String ':\s*(0x[0-9a-fA-F]{8})\s*$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
$hasPlan = $hex.Count -ge 2

# Back up only on the first run, so a second run cannot overwrite the original values
if (-not (Test-Path $backup)) {
    [pscustomobject]@{
        PSR2Disable = $p.PSR2Disable; Psr2DrrsEnable = $p.Psr2DrrsEnable
        GfxAC = $(if ($hasPlan) { [Convert]::ToInt32($hex[-2], 16) }); GfxDC = $(if ($hasPlan) { [Convert]::ToInt32($hex[-1], 16) })
    } | ConvertTo-Json | Set-Content $backup -Encoding UTF8
    Write-Host "Old values saved: $backup"
}

Set-ItemProperty $path -Name PSR2Disable -Value 1 -Type DWord
Set-ItemProperty $path -Name Psr2DrrsEnable -Value 0 -Type DWord
if ($hasPlan) {
    powercfg /setacvalueindex SCHEME_CURRENT $gfxSub $gfxSet 2
    powercfg /setdcvalueindex SCHEME_CURRENT $gfxSub $gfxSet 2
    powercfg /setactive SCHEME_CURRENT
} else { Write-Host "Intel Graphics Power Plan setting not found, skipped." }

$p = Get-ItemProperty $path
Write-Host "PSR2Disable    = $($p.PSR2Disable)   (1 = PSR2 off)"
Write-Host "Psr2DrrsEnable = $($p.Psr2DrrsEnable)   (0 = off)"
Write-Host "Done. REBOOT to make it active." -ForegroundColor Green

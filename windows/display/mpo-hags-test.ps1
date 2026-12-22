# mpo-hags-test.ps1
# Second stage of the display tests for hybrid graphics mode:
#   -Stage MPO    turns off Multiplane Overlay
#   -Stage HAGS   turns off hardware-accelerated GPU scheduling
# Apply one stage at a time to see which one matters.
# The old values are saved to mpo-hags-backup.json. A REBOOT is needed.
# Run in an ADMINISTRATOR PowerShell.
#   .\mpo-hags-test.ps1 -Stage MPO
#   .\mpo-hags-test.ps1 -Stage HAGS
#   .\mpo-hags-test.ps1 -Status
#   .\mpo-hags-test.ps1 -Undo       (restores both)
param([ValidateSet('MPO', 'HAGS')][string]$Stage, [switch]$Undo, [switch]$Status)

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin -and -not $Status) { Write-Host "ERROR: run this script in an ADMINISTRATOR PowerShell." -ForegroundColor Red; return }

$dwm = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'
$gfx = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
$backup = Join-Path $PSScriptRoot 'mpo-hags-backup.json'

function Read-Value($path, $name) { (Get-ItemProperty $path -Name $name -ErrorAction SilentlyContinue).$name }
function Show-Status {
    $otm = Read-Value $dwm 'OverlayTestMode'; $ofp = Read-Value $dwm 'OverlayMinFPS'; $hws = Read-Value $gfx 'HwSchMode'
    $mpo  = if ($otm -eq 5) { 'OFF' } else { 'on (default)' }
    $hags = switch ($hws) { 1 { 'OFF' } 2 { 'on' } default { 'default' } }
    Write-Host "MPO  : $mpo   (OverlayTestMode=$otm, OverlayMinFPS=$ofp)"
    Write-Host "HAGS : $hags   (HwSchMode=$hws)"
}
function Restore-Value($path, $name, $value) {
    if ($null -eq $value) { Remove-ItemProperty $path -Name $name -ErrorAction SilentlyContinue }
    else { Set-ItemProperty $path -Name $name -Value ([int]$value) -Type DWord }
}

if ($Status) { Show-Status; return }

if ($Undo) {
    if (-not (Test-Path $backup)) { Write-Host "Backup file not found: $backup" -ForegroundColor Red; return }
    $y = Get-Content $backup -Raw | ConvertFrom-Json
    Restore-Value $dwm 'OverlayTestMode' $y.OverlayTestMode
    Restore-Value $dwm 'OverlayMinFPS'   $y.OverlayMinFPS
    Restore-Value $gfx 'HwSchMode'       $y.HwSchMode
    Write-Host "Old settings restored. Reboot now."; Show-Status
    return
}

if (-not $Stage) { Write-Host "Usage: -Stage MPO | -Stage HAGS | -Status | -Undo"; return }

# Back up only on the first run
if (-not (Test-Path $backup)) {
    [pscustomobject]@{
        OverlayTestMode = Read-Value $dwm 'OverlayTestMode'
        OverlayMinFPS   = Read-Value $dwm 'OverlayMinFPS'
        HwSchMode       = Read-Value $gfx 'HwSchMode'
    } | ConvertTo-Json | Set-Content $backup -Encoding UTF8
    Write-Host "Old values saved: $backup"
}

switch ($Stage) {
    'MPO' {
        # OverlayTestMode alone may not be enough on Windows 11 24H2 and later
        Set-ItemProperty $dwm -Name OverlayTestMode -Value 5 -Type DWord
        Set-ItemProperty $dwm -Name OverlayMinFPS -Value 0 -Type DWord
    }
    'HAGS' { Set-ItemProperty $gfx -Name HwSchMode -Value 1 -Type DWord }
}

Show-Status
Write-Host "Done. REBOOT to make it active." -ForegroundColor Green

# limit-cstates.ps1
# Windows counterpart of intel_idle.max_cstate=1 on Linux: sets the hidden power setting
# "Processor idle state maximum" (IDLESTATEMAX) to 1 in every power plan.
# NOTE: on the tested laptop this had NO effect, C3 residency stayed above 80%.
# The old values are saved to cstate-backup.json. No reboot needed.
#
#   .\limit-cstates.ps1           (ADMIN) apply
#   .\limit-cstates.ps1 -Status   show the setting and the C1/C2/C3 times
#   .\limit-cstates.ps1 -Undo     (ADMIN) restore the old values
param([switch]$Undo, [switch]$Status)

$sub = '54533251-82be-4824-96c1-47b60b740d00'   # SUB_PROCESSOR
$set = '9943e905-9a30-4ec1-9b99-44dd3b76f7a2'   # IDLESTATEMAX (0 = no limit)
$backup = Join-Path $PSScriptRoot 'cstate-backup.json'
$guid = '([0-9a-fA-F]{8}-[0-9a-fA-F-]{27})'

function Get-Plans { powercfg /list | Select-String $guid | ForEach-Object { $_.Matches[0].Value } }
function Get-Value($plan) {
    # The last two hex numbers are the AC and DC values, in every display language
    $hex = @(powercfg /qh $plan $sub $set | Select-String ':\s*(0x[0-9a-fA-F]{8})\s*$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
    if ($hex.Count -lt 2) { throw "Could not read the setting for plan $plan" }
    [pscustomobject]@{ Plan = $plan; AC = [Convert]::ToInt32($hex[-2], 16); DC = [Convert]::ToInt32($hex[-1], 16) }
}
function Show-Status {
    $active = (powercfg /getactivescheme | Select-String $guid).Matches[0].Value
    foreach ($p in Get-Plans) {
        $d = Get-Value $p
        $mark = if ($p -eq $active) { ' (active)' } else { '' }
        Write-Host ("IDLESTATEMAX  AC={0}  DC={1}  plan {2}{3}" -f $d.AC, $d.DC, $p, $mark)
    }
    Write-Host "(0 = no limit, 1 = C1 only)"
    Write-Host "Measuring for 10 s..."
    try {
        $c = Get-Counter '\Processor Information(_Total)\% C1 Time', '\Processor Information(_Total)\% C2 Time', '\Processor Information(_Total)\% C3 Time' -SampleInterval 2 -MaxSamples 5 -ErrorAction Stop
    } catch { Write-Host "Could not read the counters (their names differ on a non-English Windows)."; return }
    $c.CounterSamples | Group-Object { ($_.Path -split '\\')[-1] } | ForEach-Object {
        Write-Host ("  {0,-10} {1,5:N1}" -f $_.Name, ($_.Group | Measure-Object CookedValue -Average).Average)
    }
    Write-Host "If the limit works, C2 and C3 are close to 0."
}

if ($Status) { Show-Status; return }

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Write-Host "ERROR: run this script in an ADMINISTRATOR PowerShell." -ForegroundColor Red; return }

if ($Undo) {
    if (-not (Test-Path $backup)) { Write-Host "Backup file not found: $backup" -ForegroundColor Red; return }
    foreach ($y in (Get-Content $backup -Raw | ConvertFrom-Json)) {
        powercfg /setacvalueindex $y.Plan $sub $set $y.AC
        powercfg /setdcvalueindex $y.Plan $sub $set $y.DC
    }
    powercfg /setactive SCHEME_CURRENT
    powercfg -attributes $sub $set +ATTRIB_HIDE
    Write-Host "Old values restored." -ForegroundColor Green
    Show-Status
    return
}

# Back up only on the first run, so a second run cannot overwrite the original values
if (-not (Test-Path $backup)) {
    ConvertTo-Json @(Get-Plans | ForEach-Object { Get-Value $_ }) | Set-Content $backup -Encoding UTF8
    Write-Host "Old values saved: $backup"
}

powercfg -attributes $sub $set -ATTRIB_HIDE
foreach ($p in Get-Plans) {
    powercfg /setacvalueindex $p $sub $set 1
    powercfg /setdcvalueindex $p $sub $set 1
}
powercfg /setactive SCHEME_CURRENT
Write-Host "IDLESTATEMAX=1 written to all power plans. Check below whether it has an effect."
Show-Status

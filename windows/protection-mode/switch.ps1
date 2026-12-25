# switch.ps1 -Protection On|Off : used by the desktop shortcuts and the tray icon. Only writes the request; the guard applies it.
param([Parameter(Mandatory)][ValidateSet('On','Off')][string]$Protection, [string]$Folder)
if (-not $Folder) { $Folder = $PSScriptRoot }   # empty as a param default in PowerShell 5.1 with Mandatory and -File
function Show-Problem($m) { Add-Type -AssemblyName System.Windows.Forms; [void][Windows.Forms.MessageBox]::Show($m, 'Protection mode', 'OK', 'Warning') }
$alive = $false
try { $alive = ((Get-Date) - [datetime](Get-Content "$Folder\status.json" -Raw | ConvertFrom-Json).Time).TotalSeconds -lt 20 } catch { }
if (-not $alive) {
    if ($Protection -eq 'Off') {   # the normal settings must be reachable without the guard
        powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR IDLEDISABLE 0
        powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2
        powercfg /setactive SCHEME_CURRENT
        [IO.File]::WriteAllText("$Folder\request\state.txt", "off $([guid]::NewGuid())")
        Show-Problem 'Normal settings requested, but the temperature guard is not running.'
    } else { Show-Problem 'The temperature guard is not running, so protection was not switched on. Restart the laptop.' }
    exit 1
}
[IO.File]::WriteAllText("$Folder\request\state.txt", "$($Protection.ToLower()) $([guid]::NewGuid())")
$g = Get-ScheduledTask ProtectionModeTray -ErrorAction SilentlyContinue
if ($g -and $g.State -ne 'Running') { Start-ScheduledTask ProtectionModeTray -ErrorAction SilentlyContinue }

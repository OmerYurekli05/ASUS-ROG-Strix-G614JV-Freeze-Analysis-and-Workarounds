# crash-logger.ps1
# Continuous log for diagnosing freezes and sudden shutdowns.
# - Every $Interval seconds: GPU (nvidia-smi), CPU, RAM and power state
# - Adds new Event Viewer warnings and errors (nvlddmkm, WHEA, Display, Kernel-Power...)
# - Writes every line through to disk, so holding the power button does not lose the last seconds
# - After an unclean shutdown (Kernel-Power 41) it writes a CRASH_*.txt report
param(
    [int]$Interval    = 3,
    [string]$LogDir   = "$env:USERPROFILE\CrashLogs",
    [int]$KeepDays    = 14,
    [int]$DurationSec = 0      # for testing; 0 = endless
)

$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

# Run only one copy
$mutex = New-Object Threading.Mutex($false, 'Local\CrashLoggerMutex')
if (-not $mutex.WaitOne(0)) { exit }

# ---------- log writer (bypasses the disk cache) ----------
$script:curDay = $null
$script:sw = $null
function Open-DayLog {
    $script:curDay = Get-Date -Format 'yyyy-MM-dd'
    if ($script:sw) { $script:sw.Dispose() }
    $path = Join-Path $LogDir "log_$($script:curDay).log"
    $fs = New-Object IO.FileStream($path, [IO.FileMode]::Append, [IO.FileAccess]::Write,
                                   [IO.FileShare]::ReadWrite, 4096, [IO.FileOptions]::WriteThrough)
    $script:sw = New-Object IO.StreamWriter($fs, (New-Object Text.UTF8Encoding($false)))
    $script:sw.AutoFlush = $true
}
function W([string]$line) {
    if ((Get-Date -Format 'yyyy-MM-dd') -ne $script:curDay) { Open-DayLog }
    $script:sw.WriteLine("$(Get-Date -Format 'HH:mm:ss.fff') $line")
    $script:sw.BaseStream.Flush($true)
}

# ---------- helpers ----------
function Invoke-Exe([string]$exe, [string]$arguments, [int]$timeoutMs = 5000) {
    $p = New-Object Diagnostics.Process
    $p.StartInfo.FileName = $exe
    $p.StartInfo.Arguments = $arguments
    $p.StartInfo.UseShellExecute = $false
    $p.StartInfo.RedirectStandardOutput = $true
    $p.StartInfo.RedirectStandardError = $true
    $p.StartInfo.CreateNoWindow = $true
    try { [void]$p.Start() } catch { return "ERR: $exe did not run" }
    $out = $p.StandardOutput.ReadToEndAsync()
    if (-not $p.WaitForExit($timeoutMs)) {
        try { $p.Kill() } catch {}
        return 'TIMEOUT'
    }
    return $out.Result.Trim()
}

function Short([string]$s, [int]$n = 220) {
    $s = ($s -replace '\s+', ' ').Trim()
    if ($s.Length -gt $n) { $s.Substring(0, $n) + '...' } else { $s }
}

$smiFields = 'temperature.gpu,power.draw,clocks.gr,clocks.mem,utilization.gpu,memory.used,pstate,clocks_event_reasons.active,pcie.link.gen.current'
function Get-GpuLine {
    $r = Invoke-Exe 'nvidia-smi.exe' "--query-gpu=$smiFields --format=csv,noheader,nounits" 5000
    if ($r -eq 'TIMEOUT') { return '!!! NVIDIA-SMI DID NOT ANSWER FOR 5 s (GPU or driver may be stuck)' }
    $v = $r -split ',\s*'
    if ($v.Count -lt 9) { return "GPU ? ($r)" }
    "GPU {0}C {1}W core{2} mem{3}MHz util{4}% vram{5}MiB {6} thr={7} pcie{8}" -f $v
}

$script:lastAc = $null
$script:fullCap = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1).FullChargedCapacity

$counters = @(
    '\Processor Information(_Total)\% Processor Utility',
    '\Processor Information(_Total)\% Processor Performance',
    '\Memory\Available MBytes',
    '\Thermal Zone Information(*)\Temperature'
)
function Get-SysLine {
    $s = (Get-Counter -Counter $counters -ErrorAction SilentlyContinue).CounterSamples
    $util = ($s | Where-Object Path -like '*processor utility').CookedValue
    $perf = ($s | Where-Object Path -like '*processor performance').CookedValue
    $ram  = ($s | Where-Object Path -like '*available mbytes').CookedValue
    $tz   = ($s | Where-Object Path -like '*temperature' | ForEach-Object { [int]($_.CookedValue - 273) }) -join '/'
    $bs   = Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($bs) {
        $pct = if ($script:fullCap) { [int](100 * $bs.RemainingCapacity / $script:fullCap) } else { '?' }
        $pwr = "{0} {1}% charge{2}mW discharge{3}mW {4:N2}V" -f ($(if ($bs.PowerOnline) { 'AC' } else { 'BATTERY' })), $pct, $bs.ChargeRate, $bs.DischargeRate, ($bs.Voltage / 1000)
        # Extra line when the adapter state changes or the battery drains while plugged in
        if ($null -ne $script:lastAc -and $script:lastAc -ne $bs.PowerOnline) {
            W ("!!! ADAPTER STATE CHANGED: {0}" -f $(if ($bs.PowerOnline) { 'connected' } else { 'LOST' }))
        }
        if ($bs.PowerOnline -and $bs.DischargeRate -gt 0) { W ("!!! PLUGGED IN BUT DRAINING THE BATTERY: {0} mW (adapter may be too weak)" -f $bs.DischargeRate) }
        $script:lastAc = $bs.PowerOnline
    } else { $pwr = '?' }
    "CPU {0:N0}% perf{1:N0}% | free RAM {2}MB | {3} | TZ {4}C" -f $util, $perf, $ram, $pwr, $tz
}

# Processes that used the most CPU in the last 30 s
$script:lastCpu = @{}
function Get-TopLine {
    $now = @{}
    $deltas = foreach ($p in Get-Process -ErrorAction SilentlyContinue) {
        $t = $p.TotalProcessorTime.TotalSeconds
        $now[$p.Id] = $t
        if ($script:lastCpu.ContainsKey($p.Id)) { [pscustomobject]@{ N = $p.ProcessName; D = $t - $script:lastCpu[$p.Id] } }
    }
    $script:lastCpu = $now
    $cpuTop = ($deltas | Sort-Object D -Descending | Select-Object -First 5 | ForEach-Object { "{0}({1:N1}s)" -f $_.N, $_.D }) -join ' '
    "TOP cpu: $cpuTop"
}

# Event Viewer: levels 1-3 (critical/error/warning) plus important providers
$watchProviders = 'nvlddmkm|igfx|WHEA|Display|Kernel-Power|Kernel-Boot|BugCheck|volmgr|disk|stornvme|Ntfs|LiveKernel|Kernel-Processor-Power|ACPI|Dwm'
$script:lastRec = @{ System = 0L; Application = 0L }
function Init-EventCursor {
    foreach ($log in 'System', 'Application') {
        $e = Get-WinEvent -LogName $log -MaxEvents 1 -ErrorAction SilentlyContinue
        if ($e) { $script:lastRec[$log] = $e.RecordId }
    }
}
function Poll-Events {
    foreach ($log in 'System', 'Application') {
        $evs = Get-WinEvent -LogName $log -MaxEvents 50 -ErrorAction SilentlyContinue |
               Where-Object RecordId -gt $script:lastRec[$log]
        if (-not $evs) { continue }
        $script:lastRec[$log] = ($evs | Measure-Object RecordId -Maximum).Maximum
        foreach ($e in ($evs | Sort-Object RecordId)) {
            if ($e.Level -in 1, 2, 3 -or $e.ProviderName -match $watchProviders) {
                $msg = if ($e.Message) { ($e.Message -split "`n")[0] } else { '' }
                W ("EVENT [{0}] {1} {2} id={3}: {4}" -f $e.LevelDisplayName, $log, $e.ProviderName, $e.Id, (Short $msg 200))
            }
        }
    }
}

# ---------- startup: was the previous shutdown clean? ----------
function Write-CrashReport {
    $boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    $kp = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41; StartTime = $boot.AddMinutes(-2) } -MaxEvents 1 -ErrorAction SilentlyContinue
    if (-not $kp) { return }

    $report = Join-Path $LogDir ("CRASH_{0:yyyy-MM-dd_HH-mm}.txt" -f $boot)
    if (Test-Path $report) { return }

    $x = [xml]$kp.ToXml(); $d = @{}
    $x.Event.EventData.Data | ForEach-Object { $d[$_.Name] = $_.'#text' }

    # Last lines of the previous logs = state right before the freeze
    $prevLines = Get-ChildItem $LogDir -Filter 'log_*.log' | Sort-Object Name -Descending | Select-Object -First 2 |
                 Sort-Object Name | ForEach-Object { $f = $_; Get-Content $_.FullName -Tail 400 | ForEach-Object { "$($f.BaseName.Substring(4)) $_" } }
    $prevLines = @($prevLines)
    $cut = $prevLines.Count
    for ($i = $prevLines.Count - 1; $i -ge 0; $i--) { if ($prevLines[$i] -match 'LOGGER STARTED') { $cut = $i; break } }
    $beforeBoot = $prevLines[0..([Math]::Max(0, $cut - 1))] | Select-Object -Last 80
    if ($cut -eq 0) { $beforeBoot = @() }

    $lastTs = $null
    $lastLine = $beforeBoot | Where-Object { $_ -match '^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d' } | Select-Object -Last 1
    if ($lastLine) { $lastTs = [datetime]::ParseExact($lastLine.Substring(0, 19), 'yyyy-MM-dd HH:mm:ss', $null) }

    $out = New-Object Collections.Generic.List[string]
    $out.Add("=== UNCLEAN SHUTDOWN ===")
    $out.Add("Next boot         : $boot")
    $out.Add("Last log line     : $lastTs   (the system was still running)")
    $out.Add("Kernel-Power 41   : BugcheckCode=$($d.BugcheckCode) PowerButtonTimestamp=$($d.PowerButtonTimestamp) SleepInProgress=$($d.SleepInProgress)")
    $out.Add("  BugcheckCode=0 -> no blue screen, the system hung or lost power")
    $out.Add("")
    if ($lastTs) {
        $out.Add("--- Event Viewer warnings and errors, last 20 min before the last log line ---")
        Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; StartTime = $lastTs.AddMinutes(-20); EndTime = $lastTs.AddMinutes(1); Level = 1, 2, 3 } -ErrorAction SilentlyContinue |
            Sort-Object TimeCreated | ForEach-Object {
                $out.Add(("{0:HH:mm:ss} [{1}] {2} id={3}: {4}" -f $_.TimeCreated, $_.LevelDisplayName, $_.ProviderName, $_.Id, (Short (($_.Message -split "`n")[0]) 200)))
            }
        $out.Add("")
    }
    $out.Add("--- Last 80 log lines before the freeze ---")
    $beforeBoot | ForEach-Object { $out.Add($_) }
    [IO.File]::WriteAllLines($report, $out)
    W "!!! PREVIOUS SHUTDOWN WAS NOT CLEAN (Kernel-Power 41). Report: $report"
}

# ---------- start ----------
Get-ChildItem $LogDir -Filter 'log_*.log' -ErrorAction SilentlyContinue |
    Where-Object LastWriteTime -lt (Get-Date).AddDays(-$KeepDays) | Remove-Item -Force -ErrorAction SilentlyContinue

Open-DayLog
$os = Get-CimInstance Win32_OperatingSystem
W "================ LOGGER STARTED ================"
W ("Boot: {0} | Windows {1} build {2}" -f $os.LastBootUpTime, $os.Caption, $os.BuildNumber)
W ("GPU driver: " + (Invoke-Exe 'nvidia-smi.exe' '--query-gpu=name,driver_version,vbios_version --format=csv,noheader'))
W ("Power plan: " + (powercfg /getactivescheme))
try { Write-CrashReport } catch { W "Crash report error: $_" }

# Display mode: Standard (hybrid) when Intel drives the screen, otherwise Ultimate (NVIDIA only)
$intelDisplay = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'Intel' -and $_.CurrentHorizontalResolution }
$mode = if ($intelDisplay) { 'STANDARD (Intel drives the screen)' } else { 'ULTIMATE (NVIDIA drives the screen)' }
W "Display mode: $mode"

# Start the fast GPU logger as a separate hidden process.
# In Standard mode the nvidia-smi loop returned broken values in 86% of the samples, so it runs only in Ultimate mode.
$fast = Join-Path $PSScriptRoot 'gpu-fast-logger.ps1'
if ($intelDisplay) { W "Fast GPU logger is off in Standard mode" }
elseif ($DurationSec -eq 0 -and (Test-Path $fast)) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$fast`" -Ms 250"
    W "Fast GPU logger started (250 ms): $env:USERPROFILE\CrashLogs\gpu-fast"
}

# Stall detector (both modes): writes stalls of 400 ms and longer to stall_*.log
$stall = Join-Path $PSScriptRoot 'stall-detector.ps1'
if ($DurationSec -eq 0 -and (Test-Path $stall)) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$stall`""
    W "Stall detector started: $env:USERPROFILE\CrashLogs\stall_*.log"
}
Init-EventCursor

$tick = 0
$start = Get-Date
$lastT0 = $null
while ($true) {
    $t0 = Get-Date
    if ($lastT0) {
        $gap = ($t0 - $lastT0).TotalSeconds
        if ($gap -gt $Interval + 3) { W ("!!! STALL: the loop was {0:N1} s late ({1:HH:mm:ss} -> {2:HH:mm:ss})" -f $gap, $lastT0, $t0) }
    }
    $lastT0 = $t0
    try { W ("{0} | {1}" -f (Get-GpuLine), (Get-SysLine)) } catch { W "sample error: $_" }
    try { Poll-Events } catch { W "event error: $_" }
    if ($tick % 10 -eq 0) { try { W (Get-TopLine) } catch {} }
    $tick++
    if ($DurationSec -gt 0 -and ((Get-Date) - $start).TotalSeconds -ge $DurationSec) { break }
    $wait = $Interval - ((Get-Date) - $t0).TotalSeconds
    if ($wait -gt 0) { Start-Sleep -Milliseconds ([int]($wait * 1000)) }
}
W "logger stopped (test time is over)"
$script:sw.Dispose()
